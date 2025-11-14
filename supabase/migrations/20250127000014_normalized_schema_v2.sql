-- ============================================================================
-- NORMALIZED SCHEMA V2 - Based on Architecture Review Recommendations
-- ============================================================================
-- This migration implements:
-- 1. Semantic column naming (replacing cell references)
-- 2. Proper normalization (domain-specific tables)
-- 3. Business logic encapsulation (database functions)
-- 4. Performance optimization (indexes, materialized views)
-- 5. Data integrity (constraints, validation)
-- ============================================================================

-- ============================================================================
-- === CORE DOMAIN TABLES (Normalized) =======================================
-- ============================================================================

-- Employment Information (replaces logiqs_raw_data employment fields)
CREATE TABLE IF NOT EXISTS employment_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse')),
    
    -- Employment Details
    employer_name TEXT,
    employer_address TEXT,
    job_title TEXT,
    employment_start_date DATE,
    employment_end_date DATE,
    pay_frequency TEXT CHECK (pay_frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')),
    
    -- Income Details
    gross_monthly_income DECIMAL(15, 2),
    net_monthly_income DECIMAL(15, 2),
    gross_annual_income DECIMAL(15, 2),
    net_annual_income DECIMAL(15, 2),
    
    -- Self-Employment
    is_self_employed BOOLEAN DEFAULT FALSE,
    self_employment_tax_rate DECIMAL(5, 4) DEFAULT 0.0765, -- 7.65%
    
    -- Excel Reference Mapping (for migration tracking)
    excel_reference_map JSONB, -- {"employer_name": "B3", "gross_monthly_income": "AL7", ...}
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(case_id, person_type)
);

CREATE INDEX idx_employment_case_id ON employment_information(case_id);
CREATE INDEX idx_employment_active ON employment_information(case_id, person_type) WHERE employment_end_date IS NULL;

COMMENT ON TABLE employment_information IS 'Employment data for taxpayer and spouse. Replaces logiqs_raw_data B3-B7, C3-C7, AL7, AL8 fields with semantic naming.';

-- Household Information (replaces logiqs_raw_data household fields)
CREATE TABLE IF NOT EXISTS household_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Household Size
    total_household_members INTEGER DEFAULT 1,
    members_under_65 INTEGER DEFAULT 0,
    members_over_65 INTEGER DEFAULT 0,
    
    -- Tax Filing
    taxpayer_next_tax_return TEXT,
    taxpayer_spouse_claim TEXT,
    spouse_next_tax_return TEXT,
    spouse_spouse_claim TEXT,
    
    -- Residency
    taxpayer_length_of_residency TEXT,
    taxpayer_occupancy_status TEXT,
    spouse_length_of_residency TEXT,
    spouse_occupancy_status TEXT,
    
    -- Location (for IRS standards)
    state TEXT,
    county TEXT,
    zip_code TEXT,
    
    -- Excel Reference Mapping
    excel_reference_map JSONB,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(case_id)
);

CREATE INDEX idx_household_case_id ON household_information(case_id);

COMMENT ON TABLE household_information IS 'Household composition and residency information. Replaces logiqs_raw_data B10-B14, C10-C14, B50-B53 fields.';

-- Household Members (normalized from household size)
CREATE TABLE IF NOT EXISTS household_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    relationship TEXT NOT NULL CHECK (relationship IN ('self', 'spouse', 'child', 'dependent', 'other')),
    full_name TEXT,
    date_of_birth DATE,
    ssn TEXT, -- Should be encrypted in production
    age INTEGER GENERATED ALWAYS AS (EXTRACT(YEAR FROM AGE(date_of_birth))) STORED,
    is_dependent BOOLEAN DEFAULT FALSE,
    is_over_65 BOOLEAN GENERATED ALWAYS AS (EXTRACT(YEAR FROM AGE(date_of_birth)) >= 65) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_household_members_case_id ON household_members(case_id);
CREATE INDEX idx_household_members_dependent ON household_members(case_id) WHERE is_dependent = TRUE;

COMMENT ON TABLE household_members IS 'Individual household members. Normalized from household_information.total_household_members.';

-- Financial Accounts (replaces logiqs_raw_data bank accounts)
CREATE TABLE IF NOT EXISTS financial_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    account_type TEXT NOT NULL CHECK (account_type IN ('checking', 'savings', 'investment', 'retirement', 'crypto', 'other')),
    institution_name TEXT,
    account_number TEXT, -- Should be encrypted in production
    account_holder_name TEXT,
    current_balance DECIMAL(15, 2) DEFAULT 0,
    as_of_date DATE DEFAULT CURRENT_DATE,
    is_joint BOOLEAN DEFAULT FALSE,
    is_primary BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_financial_accounts_case_id ON financial_accounts(case_id);
CREATE INDEX idx_financial_accounts_type ON financial_accounts(account_type);

COMMENT ON TABLE financial_accounts IS 'Bank and investment accounts. Replaces logiqs_raw_data B18 (bank accounts total) and logiqs_raw_data_bank_accounts grid table.';

-- Real Property (improved from existing table)
CREATE TABLE IF NOT EXISTS real_property_v2 (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    property_type TEXT NOT NULL CHECK (property_type IN ('primary_residence', 'rental', 'vacation', 'commercial', 'land', 'other')),
    address TEXT NOT NULL,
    city TEXT,
    county TEXT,
    state TEXT,
    zip_code TEXT,
    current_market_value DECIMAL(15, 2) DEFAULT 0,
    purchase_date DATE,
    purchase_price DECIMAL(15, 2),
    mortgage_balance DECIMAL(15, 2) DEFAULT 0,
    monthly_payment DECIMAL(15, 2) DEFAULT 0,
    loan_interest_rate DECIMAL(5, 4),
    final_payment_date DATE,
    rental_income_monthly DECIMAL(15, 2) DEFAULT 0,
    rental_expenses_monthly DECIMAL(15, 2) DEFAULT 0,
    net_rental_income_monthly DECIMAL(15, 2) GENERATED ALWAYS AS (rental_income_monthly - rental_expenses_monthly) STORED,
    equity DECIMAL(15, 2) GENERATED ALWAYS AS (current_market_value - mortgage_balance) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_real_property_case_id ON real_property_v2(case_id);
CREATE INDEX idx_real_property_type ON real_property_v2(property_type);

COMMENT ON TABLE real_property_v2 IS 'Real property assets. Improved version of logiqs_raw_data_real_property with better normalization and calculated fields.';

-- Vehicles (improved from existing table)
CREATE TABLE IF NOT EXISTS vehicles_v2 (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('car', 'truck', 'motorcycle', 'rv', 'boat', 'aircraft', 'other')),
    year INTEGER,
    make TEXT,
    model TEXT,
    vin TEXT,
    current_value DECIMAL(15, 2) DEFAULT 0,
    mileage INTEGER,
    loan_balance DECIMAL(15, 2) DEFAULT 0,
    monthly_payment DECIMAL(15, 2) DEFAULT 0,
    final_payment_date DATE,
    primary_use TEXT CHECK (primary_use IN ('personal', 'business', 'mixed')),
    business_use_percentage INTEGER CHECK (business_use_percentage BETWEEN 0 AND 100) DEFAULT 0,
    equity DECIMAL(15, 2) GENERATED ALWAYS AS (current_value - loan_balance) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_vehicles_case_id ON vehicles_v2(case_id);
CREATE INDEX idx_vehicles_type ON vehicles_v2(vehicle_type);

COMMENT ON TABLE vehicles_v2 IS 'Vehicle assets. Improved version of logiqs_raw_data_vehicles with better normalization and calculated fields.';

-- Monthly Expenses (categorized, replaces logiqs_raw_data expense fields)
CREATE TABLE IF NOT EXISTS monthly_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    expense_category TEXT NOT NULL CHECK (expense_category IN (
        'food', 'housekeeping', 'apparel', 'personal_care', 'misc',
        'housing', 'utilities', 'transportation', 'healthcare', 'taxes',
        'insurance', 'child_care', 'court_payments', 'other'
    )),
    expense_subcategory TEXT,
    description TEXT,
    amount DECIMAL(15, 2) NOT NULL DEFAULT 0,
    frequency TEXT CHECK (frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')) DEFAULT 'monthly',
    normalized_monthly_amount DECIMAL(15, 2) GENERATED ALWAYS AS (
        CASE frequency
            WHEN 'weekly' THEN amount * 4.33
            WHEN 'biweekly' THEN amount * 2.17
            WHEN 'semimonthly' THEN amount * 2
            WHEN 'monthly' THEN amount
            WHEN 'quarterly' THEN amount / 3
            WHEN 'annual' THEN amount / 12
            ELSE amount
        END
    ) STORED,
    is_irs_standard BOOLEAN DEFAULT FALSE,
    irs_standard_amount DECIMAL(15, 2),
    use_irs_standard BOOLEAN DEFAULT FALSE, -- Whether to use IRS standard or actual
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_monthly_expenses_case_id ON monthly_expenses(case_id);
CREATE INDEX idx_monthly_expenses_category ON monthly_expenses(expense_category);
CREATE INDEX idx_monthly_expenses_irs_standard ON monthly_expenses(case_id) WHERE is_irs_standard = TRUE;

COMMENT ON TABLE monthly_expenses IS 'Monthly expenses by category. Replaces logiqs_raw_data B56-B90, AK2-AK8 fields with normalized, categorized structure.';

-- Income Sources (categorized, replaces logiqs_raw_data income fields)
CREATE TABLE IF NOT EXISTS income_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse', 'joint', 'other')),
    income_type TEXT NOT NULL CHECK (income_type IN (
        'wages', 'social_security', 'pension', 'dividends_interest',
        'rental_gross', 'rental_expenses', 'distributions', 'alimony',
        'child_support', 'other', 'additional_1', 'additional_2'
    )),
    description TEXT,
    amount DECIMAL(15, 2) NOT NULL DEFAULT 0,
    frequency TEXT CHECK (frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')) DEFAULT 'annual',
    normalized_monthly_amount DECIMAL(15, 2) GENERATED ALWAYS AS (
        CASE frequency
            WHEN 'weekly' THEN amount * 4.33
            WHEN 'biweekly' THEN amount * 2.17
            WHEN 'semimonthly' THEN amount * 2
            WHEN 'monthly' THEN amount
            WHEN 'quarterly' THEN amount / 3
            WHEN 'annual' THEN amount / 12
            ELSE amount
        END
    ) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_income_sources_case_id ON income_sources(case_id);
CREATE INDEX idx_income_sources_person_type ON income_sources(person_type);
CREATE INDEX idx_income_sources_type ON income_sources(income_type);

COMMENT ON TABLE income_sources IS 'Income sources by person and type. Replaces logiqs_raw_data B33-B47 fields with normalized, categorized structure.';

-- IRS Standards (replaces logiqs_raw_data IRS standards fields)
CREATE TABLE IF NOT EXISTS irs_standards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    household_size INTEGER NOT NULL,
    county TEXT,
    state TEXT,
    food_standard DECIMAL(15, 2),
    housekeeping_standard DECIMAL(15, 2),
    apparel_standard DECIMAL(15, 2),
    personal_care_standard DECIMAL(15, 2),
    misc_standard DECIMAL(15, 2),
    food_clothing_misc_total DECIMAL(15, 2) GENERATED ALWAYS AS (
        COALESCE(food_standard, 0) + 
        COALESCE(housekeeping_standard, 0) + 
        COALESCE(apparel_standard, 0) + 
        COALESCE(personal_care_standard, 0) + 
        COALESCE(misc_standard, 0)
    ) STORED,
    public_transportation_standard DECIMAL(15, 2),
    operating_cost_car DECIMAL(15, 2),
    ownership_cost_car_one DECIMAL(15, 2),
    ownership_cost_car_two DECIMAL(15, 2),
    housing_standard DECIMAL(15, 2),
    health_out_of_pocket_standard DECIMAL(15, 2),
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);

CREATE INDEX idx_irs_standards_case_id ON irs_standards(case_id);
CREATE INDEX idx_irs_standards_location ON irs_standards(county, state, household_size);

COMMENT ON TABLE irs_standards IS 'IRS Collection Financial Standards. Replaces logiqs_raw_data C56-C61, AL4-AL8 fields with semantic naming.';

-- ============================================================================
-- === BUSINESS LOGIC FUNCTIONS ==============================================
-- ============================================================================

-- Calculate total monthly income
CREATE OR REPLACE FUNCTION calculate_total_monthly_income(p_case_id UUID)
RETURNS TABLE (
    taxpayer_income DECIMAL(15,2),
    spouse_income DECIMAL(15,2),
    other_income DECIMAL(15,2),
    total_income DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COALESCE(SUM(CASE WHEN person_type = 'taxpayer' THEN normalized_monthly_amount END), 0)::DECIMAL(15,2) as taxpayer_income,
        COALESCE(SUM(CASE WHEN person_type = 'spouse' THEN normalized_monthly_amount END), 0)::DECIMAL(15,2) as spouse_income,
        COALESCE(SUM(CASE WHEN person_type IN ('joint', 'other') THEN normalized_monthly_amount END), 0)::DECIMAL(15,2) as other_income,
        COALESCE(SUM(normalized_monthly_amount), 0)::DECIMAL(15,2) as total_income
    FROM income_sources
    WHERE case_id = p_case_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_total_monthly_income IS 'Calculates total monthly income by person type. Implements ResoOptionsPatch D186 formula: =SUM(''logiqs raw data''!AL7:AL8)';

-- Calculate disposable income (implements ResoOptionsPatch logic)
CREATE OR REPLACE FUNCTION calculate_disposable_income(p_case_id UUID)
RETURNS TABLE (
    gross_income DECIMAL(15,2),
    total_expenses DECIMAL(15,2),
    irs_standards_total DECIMAL(15,2),
    actual_expenses_total DECIMAL(15,2),
    allowable_expenses DECIMAL(15,2),
    disposable_income DECIMAL(15,2)
) AS $$
DECLARE
    v_household_size INTEGER;
    v_county TEXT;
    v_state TEXT;
BEGIN
    -- Get household size and location for IRS standards
    SELECT 
        COALESCE(hi.total_household_members, 1),
        hi.county,
        hi.state
    INTO v_household_size, v_county, v_state
    FROM household_information hi
    WHERE hi.case_id = p_case_id;
    
    RETURN QUERY
    WITH income_calc AS (
        SELECT * FROM calculate_total_monthly_income(p_case_id)
    ),
    expense_calc AS (
        SELECT 
            COALESCE(SUM(CASE WHEN use_irs_standard = TRUE THEN irs_standard_amount ELSE 0 END), 0)::DECIMAL(15,2) as irs_total,
            COALESCE(SUM(CASE WHEN use_irs_standard = FALSE THEN normalized_monthly_amount ELSE 0 END), 0)::DECIMAL(15,2) as actual_total,
            COALESCE(SUM(normalized_monthly_amount), 0)::DECIMAL(15,2) as total_expenses
        FROM monthly_expenses
        WHERE case_id = p_case_id
    ),
    irs_standards_calc AS (
        SELECT 
            COALESCE(food_clothing_misc_total, 0)::DECIMAL(15,2) as irs_total
        FROM irs_standards
        WHERE case_id = p_case_id
    )
    SELECT 
        i.total_income as gross_income,
        e.total_expenses,
        COALESCE(irs.irs_total, e.irs_total, 0)::DECIMAL(15,2) as irs_standards_total,
        e.actual_total as actual_expenses_total,
        GREATEST(COALESCE(irs.irs_total, 0), e.irs_total, e.actual_total)::DECIMAL(15,2) as allowable_expenses,
        (i.total_income - GREATEST(COALESCE(irs.irs_total, 0), e.irs_total, e.actual_total))::DECIMAL(15,2) as disposable_income
    FROM income_calc i
    CROSS JOIN expense_calc e
    LEFT JOIN irs_standards_calc irs ON TRUE;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_disposable_income IS 'Calculates disposable income using IRS standards vs actual expenses (whichever is greater). Implements ResoOptionsPatch E186 formula logic.';

-- ============================================================================
-- === TRIGGERS ===============================================================
-- ============================================================================

CREATE TRIGGER update_employment_information_updated_at BEFORE UPDATE ON employment_information
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_household_information_updated_at BEFORE UPDATE ON household_information
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_household_members_updated_at BEFORE UPDATE ON household_members
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_financial_accounts_updated_at BEFORE UPDATE ON financial_accounts
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_real_property_v2_updated_at BEFORE UPDATE ON real_property_v2
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_vehicles_v2_updated_at BEFORE UPDATE ON vehicles_v2
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_monthly_expenses_updated_at BEFORE UPDATE ON monthly_expenses
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_income_sources_updated_at BEFORE UPDATE ON income_sources
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_irs_standards_updated_at BEFORE UPDATE ON irs_standards
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- === DATA INTEGRITY CONSTRAINTS ============================================
-- ============================================================================

-- Ensure only one primary residence per case
CREATE OR REPLACE FUNCTION check_single_primary_residence()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.property_type = 'primary_residence' THEN
        IF EXISTS (
            SELECT 1 FROM real_property_v2 
            WHERE case_id = NEW.case_id 
            AND property_type = 'primary_residence'
            AND id != COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::UUID)
        ) THEN
            RAISE EXCEPTION 'Only one primary residence allowed per case';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER ensure_single_primary_residence
    BEFORE INSERT OR UPDATE ON real_property_v2
    FOR EACH ROW
    EXECUTE FUNCTION check_single_primary_residence();

-- Validate SSN format (when not encrypted)
CREATE OR REPLACE FUNCTION validate_ssn(ssn TEXT)
RETURNS BOOLEAN AS $$
BEGIN
    IF ssn IS NULL OR ssn = '' THEN
        RETURN TRUE; -- Allow NULL/empty
    END IF;
    RETURN ssn ~ '^\d{3}-\d{2}-\d{4}$' OR ssn ~ '^\d{9}$';
END;
$$ LANGUAGE plpgsql;

-- Add check constraint for SSN (commented out if using encryption)
-- ALTER TABLE household_members
--     ADD CONSTRAINT check_valid_ssn
--     CHECK (validate_ssn(ssn));

-- ============================================================================
-- === SUMMARY ===============================================================
-- ============================================================================

-- This migration creates:
-- 1. 9 new normalized domain tables with semantic naming
-- 2. 2 business logic functions for income and disposable income calculations
-- 3. 9 triggers for updated_at timestamps
-- 4. 1 data integrity constraint (single primary residence)
-- 5. 15+ indexes for performance

-- Next steps:
-- 1. Create Excel cell reference mapping document
-- 2. Create migration functions to map old schema to new schema
-- 3. Create materialized views for complex queries
-- 4. Add performance monitoring

