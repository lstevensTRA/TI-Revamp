# Testing Guide - Normalized Schema V2

**Status**: ✅ **READY FOR TESTING**

---

## 🎯 Pre-Testing Checklist

Before running tests, ensure:

- [ ] Supabase project is set up and accessible
- [ ] Database connection configured
- [ ] Existing migrations have been run (if any)
- [ ] Test case data available (or use sample data generator)

---

## 📋 Migration Order

Run migrations in this order:

1. **20250127000014_normalized_schema_v2.sql** (Phase 1 - Core normalized tables)
2. **20250127000015_phase2_improvements.sql** (Phase 2 - Audit, Views, RLS, Migration helpers)

**Note**: Phase 2 depends on Phase 1 tables existing.

---

## 🧪 Test Plan

### Step 1: Run Migrations

```bash
# Option 1: Using Supabase CLI
supabase db reset  # Resets database and runs all migrations
# OR
supabase migration up  # Runs pending migrations

# Option 2: Manual SQL execution
# Run migrations in order via Supabase dashboard SQL editor
```

**Expected Result**: 
- ✅ All tables created successfully
- ✅ All functions created successfully
- ✅ All views created successfully
- ✅ No errors in migration logs

---

### Step 2: Verify Schema Creation

```sql
-- Check tables exist
SELECT table_name 
FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN (
    'employment_information',
    'household_information',
    'monthly_expenses',
    'income_sources',
    'irs_standards',
    'financial_accounts',
    'real_property_v2',
    'vehicles_v2'
)
ORDER BY table_name;

-- Check functions exist
SELECT routine_name 
FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name IN (
    'calculate_total_monthly_income',
    'calculate_disposable_income',
    'migrate_logiqs_raw_data_to_v2',
    'validate_migration'
)
ORDER BY routine_name;

-- Check views exist
SELECT table_name 
FROM information_schema.views 
WHERE table_schema = 'public' 
AND table_name LIKE 'v_%'
ORDER BY table_name;
```

**Expected Result**: All tables, functions, and views should exist.

---

### Step 3: Test with Sample Data

#### 3.1 Create Test Case

```sql
-- Insert test case
INSERT INTO cases (case_id, client_name, status)
VALUES ('TEST-001', 'Test Client', 'NEW')
RETURNING id, case_id;

-- Save the returned UUID for next steps
-- Example: '123e4567-e89b-12d3-a456-426614174000'
```

#### 3.2 Insert Test Employment Data

```sql
-- Insert taxpayer employment
INSERT INTO employment_information (
    case_id, 
    person_type, 
    employer_name, 
    employment_start_date,
    gross_annual_income,
    net_annual_income,
    pay_frequency,
    gross_monthly_income
)
VALUES (
    'YOUR_CASE_UUID_HERE',  -- Replace with actual UUID
    'taxpayer',
    'ABC Corporation',
    '2020-01-15',
    60000.00,
    48000.00,
    'monthly',
    5000.00
);

-- Insert spouse employment
INSERT INTO employment_information (
    case_id, 
    person_type, 
    employer_name, 
    employment_start_date,
    gross_annual_income,
    net_annual_income,
    pay_frequency,
    gross_monthly_income
)
VALUES (
    'YOUR_CASE_UUID_HERE',  -- Replace with actual UUID
    'spouse',
    'XYZ Company',
    '2019-06-01',
    45000.00,
    36000.00,
    'monthly',
    3750.00
);
```

#### 3.3 Insert Test Expenses

```sql
-- Insert monthly expenses
INSERT INTO monthly_expenses (
    case_id,
    expense_category,
    expense_subcategory,
    amount,
    frequency
)
VALUES 
    ('YOUR_CASE_UUID_HERE', 'food', NULL, 800.00, 'monthly'),
    ('YOUR_CASE_UUID_HERE', 'housing', 'rent', 1500.00, 'monthly'),
    ('YOUR_CASE_UUID_HERE', 'transportation', 'payment_1', 350.00, 'monthly'),
    ('YOUR_CASE_UUID_HERE', 'transportation', 'payment_2', 250.00, 'monthly'),
    ('YOUR_CASE_UUID_HERE', 'healthcare', 'insurance', 450.00, 'monthly');
```

#### 3.4 Test Business Logic Functions

```sql
-- Test calculate_total_monthly_income
SELECT * FROM calculate_total_monthly_income('YOUR_CASE_UUID_HERE');

-- Expected Output:
-- taxpayer_income | spouse_income | other_income | total_income
-- 5000.00         | 3750.00       | 0.00         | 8750.00

-- Test calculate_disposable_income
SELECT * FROM calculate_disposable_income('YOUR_CASE_UUID_HERE');

-- Expected Output:
-- gross_income | total_expenses | disposable_income
-- 8750.00      | 3350.00       | 5400.00
```

**Expected Result**: Functions return correct calculations.

---

### Step 4: Test Views

```sql
-- Test v_tax_investigation view
SELECT * FROM v_tax_investigation 
WHERE case_id = 'YOUR_CASE_UUID_HERE';

-- Test v_employment_data view
SELECT * FROM v_employment_data 
WHERE case_id = 'YOUR_CASE_UUID_HERE';

-- Test v_monthly_expenses_summary view
SELECT * FROM v_monthly_expenses_summary 
WHERE case_id = 'YOUR_CASE_UUID_HERE';

-- Test v_resolution_options view
SELECT * FROM v_resolution_options 
WHERE case_id = 'YOUR_CASE_UUID_HERE';
```

**Expected Result**: Views return data in Excel-like structure.

---

### Step 5: Test Audit Columns

```sql
-- Check audit columns are populated
SELECT 
    employer_name,
    created_by,
    updated_by,
    deleted_at,
    created_at,
    updated_at
FROM employment_information
WHERE case_id = 'YOUR_CASE_UUID_HERE';

-- Test soft delete
UPDATE employment_information 
SET deleted_at = NOW()
WHERE case_id = 'YOUR_CASE_UUID_HERE' 
AND person_type = 'taxpayer';

-- Verify soft delete works
SELECT COUNT(*) FROM employment_information 
WHERE case_id = 'YOUR_CASE_UUID_HERE' 
AND deleted_at IS NULL;  -- Should exclude deleted record
```

**Expected Result**: 
- ✅ `created_by` and `updated_by` are populated
- ✅ Soft delete works (record hidden but not deleted)

---

### Step 6: Test Migration Function (If You Have Old Data)

**Prerequisites**: You need existing `logiqs_raw_data` table with data.

```sql
-- Run migration for a test case
SELECT * FROM migrate_logiqs_raw_data_to_v2('YOUR_CASE_UUID_HERE');

-- Expected Output:
-- table_name                    | rows_inserted | status
-- employment_information (taxpayer) | 1 | SUCCESS
-- employment_information (spouse)   | 1 | SUCCESS
-- household_information             | 1 | SUCCESS
-- ...

-- Validate migration
SELECT * FROM validate_migration('YOUR_CASE_UUID_HERE');

-- Expected Output:
-- check_name              | old_value | new_value | match_status
-- Taxpayer Employer       | ABC Corp  | ABC Corp  | MATCH
-- Monthly Income Total    | 8750.00   | 8750.00   | MATCH
```

**Expected Result**: 
- ✅ Migration completes successfully
- ✅ Validation shows MATCH for all fields

---

### Step 7: Test RLS (Row Level Security)

**Prerequisites**: You need Supabase Auth set up with test users.

```sql
-- Create test user assignment (if case_assignments table exists)
-- OR set created_by to test user

-- Test as user 1
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = 'user-1-uuid';

-- Should only see assigned cases
SELECT * FROM employment_information;

-- Test as user 2
SET LOCAL request.jwt.claim.sub = 'user-2-uuid';

-- Should only see different cases
SELECT * FROM employment_information;
```

**Expected Result**: 
- ✅ Users only see their assigned cases
- ✅ RLS policies enforce access control

---

## 🐛 Common Issues & Solutions

### Issue 1: Foreign Key Constraint Errors

**Error**: `violates foreign key constraint "employment_information_case_id_fkey"`

**Solution**: Ensure `cases` table has the case_id you're referencing.

```sql
-- Check case exists
SELECT id, case_id FROM cases WHERE id = 'YOUR_CASE_UUID_HERE';
```

---

### Issue 2: Function Returns NULL

**Error**: `calculate_total_monthly_income` returns all NULLs

**Solution**: Ensure employment data is inserted with correct case_id.

```sql
-- Verify data exists
SELECT * FROM employment_information WHERE case_id = 'YOUR_CASE_UUID_HERE';
```

---

### Issue 3: View Returns Empty

**Error**: Views return no rows

**Solution**: Check underlying tables have data and case_id matches.

```sql
-- Check underlying data
SELECT * FROM employment_information WHERE case_id = 'YOUR_CASE_UUID_HERE';
SELECT * FROM monthly_expenses WHERE case_id = 'YOUR_CASE_UUID_HERE';
```

---

### Issue 4: Migration Function Fails

**Error**: `migrate_logiqs_raw_data_to_v2` returns ERROR status

**Solution**: 
1. Check `logiqs_raw_data` table exists and has data
2. Verify case_id exists in `cases` table
3. Check migration logs for specific error

```sql
-- Check old data exists
SELECT * FROM logiqs_raw_data WHERE case_id = 'YOUR_CASE_UUID_HERE';
```

---

## ✅ Success Criteria

All tests pass if:

- [x] All migrations run without errors
- [x] All tables, functions, and views exist
- [x] Sample data inserts successfully
- [x] Business logic functions return correct calculations
- [x] Views return data in expected format
- [x] Audit columns are populated automatically
- [x] Soft delete works correctly
- [x] Migration function migrates data successfully
- [x] Validation function shows MATCH for all fields
- [x] RLS policies enforce access control

---

## 📊 Test Data Generator

Quick test data generator script:

```sql
-- Generate complete test case with all data
DO $$
DECLARE
    v_case_id UUID;
BEGIN
    -- Create case
    INSERT INTO cases (case_id, client_name, status)
    VALUES ('TEST-' || TO_CHAR(NOW(), 'YYYYMMDD-HH24MISS'), 'Test Client', 'NEW')
    RETURNING id INTO v_case_id;
    
    -- Insert employment
    INSERT INTO employment_information (case_id, person_type, employer_name, gross_monthly_income)
    VALUES 
        (v_case_id, 'taxpayer', 'Test Employer 1', 5000.00),
        (v_case_id, 'spouse', 'Test Employer 2', 3750.00);
    
    -- Insert expenses
    INSERT INTO monthly_expenses (case_id, expense_category, amount, frequency)
    VALUES 
        (v_case_id, 'food', 800.00, 'monthly'),
        (v_case_id, 'housing', 'rent', 1500.00, 'monthly');
    
    RAISE NOTICE 'Test case created: %', v_case_id;
END $$;
```

---

## 🚀 Next Steps After Testing

Once all tests pass:

1. **Run on staging environment** with real data
2. **Performance test** with large datasets
3. **User acceptance testing** with frontend integration
4. **Documentation** for team members
5. **Production deployment** plan

---

## 📝 Test Report Template

After testing, document results:

```
Test Date: [DATE]
Tester: [NAME]
Environment: [DEV/STAGING/PROD]

Results:
- [ ] Migrations: PASS/FAIL
- [ ] Schema Creation: PASS/FAIL
- [ ] Sample Data: PASS/FAIL
- [ ] Business Logic: PASS/FAIL
- [ ] Views: PASS/FAIL
- [ ] Audit Columns: PASS/FAIL
- [ ] Migration Function: PASS/FAIL
- [ ] RLS: PASS/FAIL

Issues Found:
1. [ISSUE]
2. [ISSUE]

Notes:
[ADDITIONAL NOTES]
```

---

**Status**: ✅ **READY FOR TESTING**

**Last Updated**: 2025-01-27

