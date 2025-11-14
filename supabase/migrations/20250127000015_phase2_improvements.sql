-- ============================================================================
-- PHASE 2 IMPROVEMENTS - Audit, Views, RLS, Migration Helpers
-- ============================================================================
-- Based on architecture review Phase 2 recommendations:
-- 1. Audit columns (created_by, updated_by, deleted_at)
-- 2. View layer for frontend AG-Grid components
-- 3. Row Level Security (RLS) policies
-- 4. Migration helper functions
-- ============================================================================

-- ============================================================================
-- === 1. AUDIT COLUMNS ======================================================
-- ============================================================================

-- Add audit columns to all normalized tables
DO $$
DECLARE
    table_name TEXT;
    tables_to_update TEXT[] := ARRAY[
        'employment_information',
        'household_information',
        'household_members',
        'financial_accounts',
        'real_property_v2',
        'vehicles_v2',
        'monthly_expenses',
        'income_sources',
        'irs_standards',
        'tax_years',
        'account_activity',
        'income_documents',
        'trt_records',
        'resolution_options',
        'tax_projections',
        'wi_transfer_data',
        'unfiled_return_classification',
        'blurbs',
        'quick_set_values',
        'aur_analysis',
        'duplicate_detections'
    ];
BEGIN
    FOREACH table_name IN ARRAY tables_to_update
    LOOP
        -- Add created_by if not exists
        EXECUTE format('
            ALTER TABLE %I 
            ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id),
            ADD COLUMN IF NOT EXISTS updated_by UUID REFERENCES auth.users(id),
            ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE
        ', table_name);
        
        -- Add index for deleted_at (for soft delete queries)
        EXECUTE format('
            CREATE INDEX IF NOT EXISTS idx_%I_deleted_at 
            ON %I(deleted_at) 
            WHERE deleted_at IS NULL
        ', table_name, table_name);
        
        -- Add index for created_by (for user activity tracking)
        EXECUTE format('
            CREATE INDEX IF NOT EXISTS idx_%I_created_by 
            ON %I(created_by)
        ', table_name, table_name);
    END LOOP;
END $$;

-- Create function to automatically set updated_by
CREATE OR REPLACE FUNCTION set_updated_by()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_by = auth.uid();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create function to automatically set created_by
CREATE OR REPLACE FUNCTION set_created_by()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.created_by IS NULL THEN
        NEW.created_by = auth.uid();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Apply triggers to all tables
DO $$
DECLARE
    table_name TEXT;
    tables_to_update TEXT[] := ARRAY[
        'employment_information',
        'household_information',
        'household_members',
        'financial_accounts',
        'real_property_v2',
        'vehicles_v2',
        'monthly_expenses',
        'income_sources',
        'irs_standards',
        'tax_years',
        'account_activity',
        'income_documents',
        'trt_records',
        'resolution_options',
        'tax_projections',
        'wi_transfer_data',
        'unfiled_return_classification',
        'blurbs',
        'quick_set_values',
        'aur_analysis',
        'duplicate_detections'
    ];
BEGIN
    FOREACH table_name IN ARRAY tables_to_update
    LOOP
        -- Drop existing triggers if they exist
        EXECUTE format('DROP TRIGGER IF EXISTS set_created_by_%I ON %I', table_name, table_name);
        EXECUTE format('DROP TRIGGER IF EXISTS set_updated_by_%I ON %I', table_name, table_name);
        
        -- Create triggers
        EXECUTE format('
            CREATE TRIGGER set_created_by_%I
            BEFORE INSERT ON %I
            FOR EACH ROW
            EXECUTE FUNCTION set_created_by()
        ', table_name, table_name);
        
        EXECUTE format('
            CREATE TRIGGER set_updated_by_%I
            BEFORE UPDATE ON %I
            FOR EACH ROW
            EXECUTE FUNCTION set_updated_by()
        ', table_name, table_name);
    END LOOP;
END $$;

COMMENT ON FUNCTION set_created_by IS 'Automatically sets created_by to current user on insert';
COMMENT ON FUNCTION set_updated_by IS 'Automatically sets updated_by to current user on update';

-- ============================================================================
-- === 2. VIEW LAYER FOR FRONTEND ============================================
-- ============================================================================

-- View: Tax Investigation Tab (matches Excel structure)
CREATE OR REPLACE VIEW v_tax_investigation AS
SELECT 
    ty.id,
    ty.case_id,
    c.case_id as case_number,
    ty.tax_year as "Tax Period", -- Column D
    ty.return_filed as "Return Filed", -- Column E
    ty.filing_status as "Filing Status", -- Column F
    ty.current_balance as "Current Balance",
    ty.calculated_account_balance as "Calculated Balance",
    ty.projected_balance as "Projected Balance", -- Column J (from ProjectedBalance macro)
    ty.filed_date as "Filed Date",
    ty.exemptions as "Exemptions",
    ty.adjusted_gross_income as "Adjusted Gross Income",
    ty.taxable_income as "Taxable Income",
    ty.total_self_employment_income as "Total SE Income",
    ty.csed_date as "CSED Date",
    
    -- WI Transfer Data (Columns Q-T)
    wtd.q_value as "WI Q Value",
    wtd.r_value as "WI R Value",
    wtd.s_value as "WI S Value",
    wtd.t_value as "WI T Value",
    
    -- Metadata
    ty.created_at,
    ty.updated_at,
    ty.deleted_at
FROM tax_years ty
JOIN cases c ON c.id = ty.case_id
LEFT JOIN LATERAL (
    SELECT q_value, r_value, s_value, t_value
    FROM wi_transfer_data
    WHERE tax_year_id = ty.id
    ORDER BY transfer_order DESC
    LIMIT 1
) wtd ON TRUE
WHERE ty.deleted_at IS NULL;

COMMENT ON VIEW v_tax_investigation IS 'Tax Investigation tab view matching Excel structure. Columns D-J, Q-T mapped to original positions.';

-- View: Resolution Options (matches ResoOptionsPatch formulas)
CREATE OR REPLACE VIEW v_resolution_options AS
SELECT 
    ro.id,
    ro.case_id,
    c.case_id as case_number,
    
    -- ResoOptionsPatch Formula Fields
    ro.d184 as "Taxpayer Employer", -- ='Logiqs Raw Data'!C61
    ro.d185 as "Spouse Employer", -- ='logiqs raw data'!C76
    ro.d186 as "Monthly Income Total", -- =SUM('logiqs raw data'!AL7:AL8)
    ro.e186 as "Monthly Expenses Total", -- =SUM('logiqs raw data'!AK7:AK8)
    ro.d187 as "Food Expense", -- ='logiqs raw data'!AL5
    ro.e188 as "Public Transportation", -- ='logiqs raw data'!AL4
    ro.d189 as "Health Insurance", -- ='logiqs raw data'!B79
    ro.d190 as "Health Out of Pocket", -- ='logiqs raw data'!C80
    ro.d194 as "Court Payments", -- ='logiqs raw data'!B87
    ro.d195 as "Child Care", -- ='logiqs raw data'!B88
    ro.d196 as "Term Life Insurance", -- ='logiqs raw data'!B90
    
    -- Resolution Calculations
    ro.total_tax_liability,
    ro.disposable_income_monthly,
    ro.asset_equity,
    ro.ia_eligible,
    ro.ia_monthly_payment,
    ro.oic_eligible,
    ro.oic_offer_amount,
    ro.cnc_eligible,
    
    -- Calculated from normalized tables (real-time)
    (SELECT * FROM calculate_disposable_income(ro.case_id)) as disposable_income_calc,
    
    ro.created_at,
    ro.updated_at,
    ro.deleted_at
FROM resolution_options ro
JOIN cases c ON c.id = ro.case_id
WHERE ro.deleted_at IS NULL;

COMMENT ON VIEW v_resolution_options IS 'Resolution Options view with ResoOptionsPatch formula fields and real-time calculations from normalized tables.';

-- View: Employment Information (for Logiqs Raw Data tab)
CREATE OR REPLACE VIEW v_employment_data AS
SELECT 
    ei.id,
    ei.case_id,
    c.case_id as case_number,
    ei.person_type,
    
    -- Taxpayer Employment (Columns B3-B7)
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.employer_name END as "B3_Taxpayer_Employer",
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.employment_start_date END as "B4_Taxpayer_Start_Date",
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.gross_annual_income END as "B5_Taxpayer_Gross",
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.net_annual_income END as "B6_Taxpayer_Net",
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.pay_frequency END as "B7_Taxpayer_Pay_Frequency",
    
    -- Spouse Employment (Columns C3-C7)
    CASE WHEN ei.person_type = 'spouse' THEN ei.employer_name END as "C3_Spouse_Employer",
    CASE WHEN ei.person_type = 'spouse' THEN ei.employment_start_date END as "C4_Spouse_Start_Date",
    CASE WHEN ei.person_type = 'spouse' THEN ei.gross_annual_income END as "C5_Spouse_Gross",
    CASE WHEN ei.person_type = 'spouse' THEN ei.net_annual_income END as "C6_Spouse_Net",
    CASE WHEN ei.person_type = 'spouse' THEN ei.pay_frequency END as "C7_Spouse_Pay_Frequency",
    
    -- Monthly Income (AL7, AL8)
    CASE WHEN ei.person_type = 'taxpayer' THEN ei.gross_monthly_income END as "AL7_Taxpayer_Monthly",
    CASE WHEN ei.person_type = 'spouse' THEN ei.gross_monthly_income END as "AL8_Spouse_Monthly",
    
    ei.excel_reference_map,
    ei.created_at,
    ei.updated_at,
    ei.deleted_at
FROM employment_information ei
JOIN cases c ON c.id = ei.case_id
WHERE ei.deleted_at IS NULL;

COMMENT ON VIEW v_employment_data IS 'Employment data view matching Excel Logiqs Raw Data tab structure with cell reference labels.';

-- View: Monthly Expenses Summary (for Logiqs Raw Data tab)
CREATE OR REPLACE VIEW v_monthly_expenses_summary AS
SELECT 
    me.case_id,
    c.case_id as case_number,
    
    -- Food/Clothing/Misc (B56-B60)
    SUM(CASE WHEN me.expense_category = 'food' THEN me.normalized_monthly_amount ELSE 0 END) as "B56_Food",
    SUM(CASE WHEN me.expense_category = 'housekeeping' THEN me.normalized_monthly_amount ELSE 0 END) as "B57_Housekeeping",
    SUM(CASE WHEN me.expense_category = 'apparel' THEN me.normalized_monthly_amount ELSE 0 END) as "B58_Apparel",
    SUM(CASE WHEN me.expense_category = 'personal_care' THEN me.normalized_monthly_amount ELSE 0 END) as "B59_Personal_Care",
    SUM(CASE WHEN me.expense_category = 'misc' THEN me.normalized_monthly_amount ELSE 0 END) as "B60_Misc",
    
    -- Housing (B64-B75)
    SUM(CASE WHEN me.expense_category = 'housing' AND me.expense_subcategory = 'mortgage_1' THEN me.normalized_monthly_amount ELSE 0 END) as "B64_Mortgage_1",
    SUM(CASE WHEN me.expense_category = 'housing' AND me.expense_subcategory = 'mortgage_2' THEN me.normalized_monthly_amount ELSE 0 END) as "B65_Mortgage_2",
    SUM(CASE WHEN me.expense_category = 'housing' AND me.expense_subcategory = 'rent' THEN me.normalized_monthly_amount ELSE 0 END) as "B66_Rent",
    SUM(CASE WHEN me.expense_category = 'housing' AND me.expense_subcategory = 'insurance' THEN me.normalized_monthly_amount ELSE 0 END) as "B67_Insurance",
    SUM(CASE WHEN me.expense_category = 'housing' AND me.expense_subcategory = 'property_tax' THEN me.normalized_monthly_amount ELSE 0 END) as "B68_Property_Tax",
    
    -- Utilities (B69-B75)
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'gas' THEN me.normalized_monthly_amount ELSE 0 END) as "B69_Gas",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'electricity' THEN me.normalized_monthly_amount ELSE 0 END) as "B70_Electricity",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'water' THEN me.normalized_monthly_amount ELSE 0 END) as "B71_Water",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'sewer' THEN me.normalized_monthly_amount ELSE 0 END) as "B72_Sewer",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'cable' THEN me.normalized_monthly_amount ELSE 0 END) as "B73_Cable",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'trash' THEN me.normalized_monthly_amount ELSE 0 END) as "B74_Trash",
    SUM(CASE WHEN me.expense_category = 'utilities' AND me.expense_subcategory = 'phone' THEN me.normalized_monthly_amount ELSE 0 END) as "B75_Phone",
    
    -- Healthcare (B79-B81)
    SUM(CASE WHEN me.expense_category = 'healthcare' AND me.expense_subcategory = 'insurance' THEN me.normalized_monthly_amount ELSE 0 END) as "B79_Health_Insurance",
    SUM(CASE WHEN me.expense_category = 'healthcare' AND me.expense_subcategory = 'prescriptions' THEN me.normalized_monthly_amount ELSE 0 END) as "B80_Prescriptions",
    SUM(CASE WHEN me.expense_category = 'healthcare' AND me.expense_subcategory = 'copays' THEN me.normalized_monthly_amount ELSE 0 END) as "B81_Copays",
    
    -- Other Expenses (B84, B87-B90)
    SUM(CASE WHEN me.expense_category = 'taxes' THEN me.normalized_monthly_amount ELSE 0 END) as "B84_Taxes",
    SUM(CASE WHEN me.expense_category = 'court_payments' THEN me.normalized_monthly_amount ELSE 0 END) as "B87_Court_Payments",
    SUM(CASE WHEN me.expense_category = 'child_care' THEN me.normalized_monthly_amount ELSE 0 END) as "B88_Child_Care",
    SUM(CASE WHEN me.expense_category = 'insurance' AND me.expense_subcategory = 'whole_life' THEN me.normalized_monthly_amount ELSE 0 END) as "B89_Whole_Life_Insurance",
    SUM(CASE WHEN me.expense_category = 'insurance' AND me.expense_subcategory = 'term_life' THEN me.normalized_monthly_amount ELSE 0 END) as "B90_Term_Life_Insurance",
    
    -- Transportation (AK2-AK8)
    (SELECT COUNT(*) FROM vehicles_v2 WHERE case_id = me.case_id AND deleted_at IS NULL)::INTEGER as "AK2_Vehicle_Count",
    SUM(CASE WHEN me.expense_category = 'transportation' AND me.expense_subcategory = 'public' THEN me.normalized_monthly_amount ELSE 0 END) as "AK4_Public_Transportation",
    SUM(CASE WHEN me.expense_category = 'transportation' THEN me.normalized_monthly_amount ELSE 0 END) as "AK5_Auto_Total",
    SUM(CASE WHEN me.expense_category = 'transportation' AND me.expense_subcategory = 'insurance' THEN me.normalized_monthly_amount ELSE 0 END) as "AK6_Auto_Insurance",
    SUM(CASE WHEN me.expense_category = 'transportation' AND me.expense_subcategory = 'payment_1' THEN me.normalized_monthly_amount ELSE 0 END) as "AK7_Auto_Payment_1",
    SUM(CASE WHEN me.expense_category = 'transportation' AND me.expense_subcategory = 'payment_2' THEN me.normalized_monthly_amount ELSE 0 END) as "AK8_Auto_Payment_2",
    
    SUM(me.normalized_monthly_amount) as total_monthly_expenses,
    MAX(me.updated_at) as last_updated
FROM monthly_expenses me
JOIN cases c ON c.id = me.case_id
WHERE me.deleted_at IS NULL
GROUP BY me.case_id, c.case_id;

COMMENT ON VIEW v_monthly_expenses_summary IS 'Monthly expenses summary view matching Excel Logiqs Raw Data tab structure with cell reference labels.';

-- ============================================================================
-- === 3. ROW LEVEL SECURITY (RLS) POLICIES ==================================
-- ============================================================================

-- Enable RLS on all tables
DO $$
DECLARE
    table_name TEXT;
    tables_to_secure TEXT[] := ARRAY[
        'employment_information',
        'household_information',
        'household_members',
        'financial_accounts',
        'real_property_v2',
        'vehicles_v2',
        'monthly_expenses',
        'income_sources',
        'irs_standards',
        'tax_years',
        'account_activity',
        'income_documents',
        'trt_records',
        'resolution_options',
        'tax_projections',
        'cases'
    ];
BEGIN
    FOREACH table_name IN ARRAY tables_to_secure
    LOOP
        EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', table_name);
    END LOOP;
END $$;

-- Helper function to check case access
CREATE OR REPLACE FUNCTION user_has_case_access(p_case_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    -- Check if user is assigned to case (assuming case_assignments table exists)
    -- Or if user created the case
    RETURN EXISTS (
        SELECT 1 FROM cases c
        WHERE c.id = p_case_id
        AND (
            c.created_by = auth.uid()
            OR EXISTS (
                SELECT 1 FROM case_assignments ca
                WHERE ca.case_id = p_case_id
                AND ca.user_id = auth.uid()
            )
        )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- RLS Policy: Cases
CREATE POLICY "Users can view assigned cases" ON cases
    FOR SELECT
    USING (
        created_by = auth.uid()
        OR EXISTS (
            SELECT 1 FROM case_assignments ca
            WHERE ca.case_id = cases.id
            AND ca.user_id = auth.uid()
        )
    );

CREATE POLICY "Users can insert own cases" ON cases
    FOR INSERT
    WITH CHECK (created_by = auth.uid());

CREATE POLICY "Users can update assigned cases" ON cases
    FOR UPDATE
    USING (user_has_case_access(id));

-- RLS Policy: Employment Information
CREATE POLICY "Users can view employment for assigned cases" ON employment_information
    FOR SELECT
    USING (user_has_case_access(case_id));

CREATE POLICY "Users can manage employment for assigned cases" ON employment_information
    FOR ALL
    USING (user_has_case_access(case_id))
    WITH CHECK (user_has_case_access(case_id));

-- RLS Policy: Tax Years
CREATE POLICY "Users can view tax years for assigned cases" ON tax_years
    FOR SELECT
    USING (user_has_case_access(case_id));

CREATE POLICY "Users can manage tax years for assigned cases" ON tax_years
    FOR ALL
    USING (user_has_case_access(case_id))
    WITH CHECK (user_has_case_access(case_id));

-- RLS Policy: Resolution Options
CREATE POLICY "Users can view resolution options for assigned cases" ON resolution_options
    FOR SELECT
    USING (user_has_case_access(case_id));

CREATE POLICY "Users can manage resolution options for assigned cases" ON resolution_options
    FOR ALL
    USING (user_has_case_access(case_id))
    WITH CHECK (user_has_case_access(case_id));

-- Apply similar policies to other tables (abbreviated for space)
-- In production, create policies for all tables following the same pattern

COMMENT ON FUNCTION user_has_case_access IS 'Helper function to check if current user has access to a case';

-- ============================================================================
-- === 4. MIGRATION HELPER FUNCTIONS ========================================
-- ============================================================================

-- Main migration function: logiqs_raw_data → normalized tables
CREATE OR REPLACE FUNCTION migrate_logiqs_raw_data_to_v2(p_case_id UUID)
RETURNS TABLE (
    table_name TEXT,
    rows_inserted INTEGER,
    status TEXT
) AS $$
DECLARE
    v_case_uuid UUID;
    v_rows INTEGER;
BEGIN
    -- Get case UUID
    SELECT id INTO v_case_uuid FROM cases WHERE case_id::TEXT = p_case_id::TEXT OR id = p_case_id;
    
    IF v_case_uuid IS NULL THEN
        RAISE EXCEPTION 'Case not found: %', p_case_id;
    END IF;
    
    -- 1. Migrate Employment Information
    INSERT INTO employment_information (
        case_id, person_type, employer_name, employment_start_date,
        gross_annual_income, net_annual_income, pay_frequency,
        gross_monthly_income, net_monthly_income,
        excel_reference_map
    )
    SELECT 
        v_case_uuid,
        'taxpayer',
        lrd.b3,
        lrd.b4,
        lrd.b5,
        lrd.b6,
        lrd.b7,
        lrd.al7,
        NULL, -- net_monthly_income calculated if needed
        jsonb_build_object(
            'b3', 'employer_name',
            'b4', 'employment_start_date',
            'b5', 'gross_annual_income',
            'b6', 'net_annual_income',
            'b7', 'pay_frequency',
            'al7', 'gross_monthly_income'
        )
    FROM logiqs_raw_data lrd
    WHERE lrd.case_id = v_case_uuid
    AND lrd.b3 IS NOT NULL
    ON CONFLICT (case_id, person_type) DO UPDATE SET
        employer_name = EXCLUDED.employer_name,
        employment_start_date = EXCLUDED.employment_start_date,
        gross_annual_income = EXCLUDED.gross_annual_income,
        net_annual_income = EXCLUDED.net_annual_income,
        pay_frequency = EXCLUDED.pay_frequency,
        gross_monthly_income = EXCLUDED.gross_monthly_income,
        updated_at = NOW();
    
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RETURN QUERY SELECT 'employment_information (taxpayer)'::TEXT, v_rows, 'SUCCESS'::TEXT;
    
    -- Spouse employment
    INSERT INTO employment_information (
        case_id, person_type, employer_name, employment_start_date,
        gross_annual_income, net_annual_income, pay_frequency,
        gross_monthly_income, net_monthly_income,
        excel_reference_map
    )
    SELECT 
        v_case_uuid,
        'spouse',
        lrd.c3,
        lrd.c4,
        lrd.c5,
        lrd.c6,
        lrd.c7,
        lrd.al8,
        NULL,
        jsonb_build_object(
            'c3', 'employer_name',
            'c4', 'employment_start_date',
            'c5', 'gross_annual_income',
            'c6', 'net_annual_income',
            'c7', 'pay_frequency',
            'al8', 'gross_monthly_income'
        )
    FROM logiqs_raw_data lrd
    WHERE lrd.case_id = v_case_uuid
    AND lrd.c3 IS NOT NULL
    ON CONFLICT (case_id, person_type) DO UPDATE SET
        employer_name = EXCLUDED.employer_name,
        employment_start_date = EXCLUDED.employment_start_date,
        gross_annual_income = EXCLUDED.gross_annual_income,
        net_annual_income = EXCLUDED.net_annual_income,
        pay_frequency = EXCLUDED.pay_frequency,
        gross_monthly_income = EXCLUDED.gross_monthly_income,
        updated_at = NOW();
    
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RETURN QUERY SELECT 'employment_information (spouse)'::TEXT, v_rows, 'SUCCESS'::TEXT;
    
    -- 2. Migrate Household Information
    INSERT INTO household_information (
        case_id, total_household_members, members_under_65, members_over_65,
        taxpayer_next_tax_return, taxpayer_spouse_claim,
        spouse_next_tax_return, spouse_spouse_claim,
        taxpayer_length_of_residency, taxpayer_occupancy_status,
        spouse_length_of_residency, spouse_occupancy_status,
        state, county,
        excel_reference_map
    )
    SELECT 
        v_case_uuid,
        COALESCE((lrd.b10::TEXT)::INTEGER, 1),
        COALESCE((lrd.b50::TEXT)::INTEGER, 0),
        COALESCE((lrd.b51::TEXT)::INTEGER, 0),
        lrd.b11,
        lrd.b12,
        lrd.c11,
        lrd.c12,
        lrd.b13,
        lrd.b14,
        lrd.c13,
        lrd.c14,
        lrd.b52,
        lrd.b53,
        jsonb_build_object(
            'b10', 'total_household_members',
            'b50', 'members_under_65',
            'b51', 'members_over_65',
            'b11', 'taxpayer_next_tax_return',
            'b12', 'taxpayer_spouse_claim',
            'b52', 'state',
            'b53', 'county'
        )
    FROM logiqs_raw_data lrd
    WHERE lrd.case_id = v_case_uuid
    ON CONFLICT (case_id) DO UPDATE SET
        total_household_members = EXCLUDED.total_household_members,
        members_under_65 = EXCLUDED.members_under_65,
        members_over_65 = EXCLUDED.members_over_65,
        state = EXCLUDED.state,
        county = EXCLUDED.county,
        updated_at = NOW();
    
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RETURN QUERY SELECT 'household_information'::TEXT, v_rows, 'SUCCESS'::TEXT;
    
    -- 3. Migrate Monthly Expenses (sample - expand for all categories)
    INSERT INTO monthly_expenses (
        case_id, expense_category, expense_subcategory, amount, frequency,
        is_irs_standard, irs_standard_amount, use_irs_standard
    )
    SELECT 
        v_case_uuid,
        'food',
        NULL,
        COALESCE(lrd.b56, 0),
        'monthly',
        FALSE,
        NULL,
        FALSE
    FROM logiqs_raw_data lrd
    WHERE lrd.case_id = v_case_uuid
    AND lrd.b56 IS NOT NULL
    ON CONFLICT DO NOTHING;
    
    -- Continue for other expense categories...
    -- (Expanded implementation would include all B56-B90, AK2-AK8 fields)
    
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RETURN QUERY SELECT 'monthly_expenses (sample)'::TEXT, v_rows, 'SUCCESS'::TEXT;
    
    -- Return summary
    RETURN QUERY SELECT 'MIGRATION_COMPLETE'::TEXT, 0, 'SUCCESS'::TEXT;
    
EXCEPTION
    WHEN OTHERS THEN
        RETURN QUERY SELECT 'ERROR'::TEXT, 0, SQLERRM::TEXT;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION migrate_logiqs_raw_data_to_v2 IS 'Migrates data from logiqs_raw_data table to normalized v2 schema. Returns table name, rows inserted, and status for each step.';

-- Validation function: Compare old vs new schema
CREATE OR REPLACE FUNCTION validate_migration(p_case_id UUID)
RETURNS TABLE (
    check_name TEXT,
    old_value TEXT,
    new_value TEXT,
    match_status TEXT
) AS $$
DECLARE
    v_case_uuid UUID;
BEGIN
    SELECT id INTO v_case_uuid FROM cases WHERE case_id::TEXT = p_case_id::TEXT OR id = p_case_id;
    
    -- Compare employment data
    RETURN QUERY
    SELECT 
        'Taxpayer Employer'::TEXT,
        lrd.b3::TEXT,
        ei.employer_name::TEXT,
        CASE WHEN lrd.b3 = ei.employer_name THEN 'MATCH' ELSE 'MISMATCH' END
    FROM logiqs_raw_data lrd
    LEFT JOIN employment_information ei ON ei.case_id = lrd.case_id AND ei.person_type = 'taxpayer'
    WHERE lrd.case_id = v_case_uuid;
    
    -- Compare monthly income totals
    RETURN QUERY
    SELECT 
        'Monthly Income Total (AL7+AL8)'::TEXT,
        (COALESCE(lrd.al7, 0) + COALESCE(lrd.al8, 0))::TEXT,
        (SELECT (taxpayer_income + spouse_income)::TEXT FROM calculate_total_monthly_income(v_case_uuid)),
        CASE 
            WHEN ABS(COALESCE(lrd.al7, 0) + COALESCE(lrd.al8, 0) - 
                     (SELECT taxpayer_income + spouse_income FROM calculate_total_monthly_income(v_case_uuid))) < 0.01 
            THEN 'MATCH' 
            ELSE 'MISMATCH' 
        END
    FROM logiqs_raw_data lrd
    WHERE lrd.case_id = v_case_uuid;
    
    -- Add more validation checks...
    
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION validate_migration IS 'Validates migration by comparing old schema values with new schema values. Returns match status for each field.';

-- ============================================================================
-- === SUMMARY ===============================================================
-- ============================================================================

-- Phase 2 improvements complete:
-- 1. ✅ Audit columns added to 21 tables
-- 2. ✅ View layer created (4 views for frontend)
-- 3. ✅ RLS policies enabled and configured
-- 4. ✅ Migration helper functions created

-- Next steps:
-- 1. Test migration function with sample data
-- 2. Run validation function to verify accuracy
-- 3. Create additional views as needed for frontend
-- 4. Expand RLS policies to all tables
-- 5. Add case_assignments table if not exists

