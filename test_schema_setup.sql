-- ============================================================================
-- QUICK SCHEMA VERIFICATION SCRIPT
-- Run this to verify all migrations are ready
-- ============================================================================

-- Check 1: Verify core tables exist
SELECT 
    'Core Tables' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 9 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN (
    'employment_information',
    'household_information',
    'household_members',
    'financial_accounts',
    'real_property_v2',
    'vehicles_v2',
    'monthly_expenses',
    'income_sources',
    'irs_standards'
);

-- Check 2: Verify business logic functions exist
SELECT 
    'Business Logic Functions' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 2 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name IN (
    'calculate_total_monthly_income',
    'calculate_disposable_income'
);

-- Check 3: Verify views exist
SELECT 
    'Views' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 4 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM information_schema.views 
WHERE table_schema = 'public' 
AND table_name LIKE 'v_%';

-- Check 4: Verify migration functions exist
SELECT 
    'Migration Functions' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 2 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name IN (
    'migrate_logiqs_raw_data_to_v2',
    'validate_migration'
);

-- Check 5: Verify audit columns exist on key tables
SELECT 
    'Audit Columns' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 3 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM information_schema.columns
WHERE table_schema = 'public'
AND table_name = 'employment_information'
AND column_name IN ('created_by', 'updated_by', 'deleted_at');

-- Check 6: Verify RLS is enabled
SELECT 
    'RLS Enabled' as check_type,
    COUNT(*) as count,
    CASE WHEN COUNT(*) >= 1 THEN '✅ PASS' ELSE '❌ FAIL' END as status
FROM pg_tables t
JOIN pg_class c ON c.relname = t.tablename
WHERE t.schemaname = 'public'
AND c.relrowsecurity = true
AND t.tablename IN ('cases', 'employment_information', 'tax_years');

-- Summary
SELECT 
    '=== SCHEMA VERIFICATION SUMMARY ===' as summary,
    'Run all checks above. All should show ✅ PASS' as instruction;

