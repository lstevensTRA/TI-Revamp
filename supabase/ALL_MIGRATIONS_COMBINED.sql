
-- ============================================================================
-- Migration: 20250127000001_create_tax_processing_schema.sql
-- ============================================================================

-- Migration: Create Tax Processing Schema
-- This includes all tables from supabase-schema-modern.sql plus Resolution Options

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- === CORE ENTITIES ==========================================================
-- ============================================================================

-- Clients table
CREATE TABLE IF NOT EXISTS clients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    primary_taxpayer_ssn TEXT NOT NULL UNIQUE,
    primary_taxpayer_name TEXT NOT NULL,
    spouse_ssn TEXT,
    spouse_name TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cases table
CREATE TABLE IF NOT EXISTS cases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_number TEXT NOT NULL UNIQUE,
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    status_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Tax Years table
CREATE TABLE IF NOT EXISTS tax_years (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    year INTEGER NOT NULL,
    filing_status TEXT,
    return_filed BOOLEAN DEFAULT FALSE,
    return_filed_date DATE,
    base_csed_date DATE,
    calculated_agi DECIMAL(15, 2),
    calculated_tax_liability DECIMAL(15, 2),
    calculated_account_balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, year)
);

-- ============================================================================
-- === INCOME DOCUMENTS (WI Forms) ===========================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS income_documents (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    document_type TEXT NOT NULL,
    gross_amount DECIMAL(15, 2) DEFAULT 0,
    federal_withholding DECIMAL(15, 2) DEFAULT 0,
    calculated_category TEXT, -- SE, Non-SE, Neither
    is_self_employment BOOLEAN DEFAULT FALSE,
    include_in_projection BOOLEAN DEFAULT TRUE,
    fields JSONB, -- Additional form-specific fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === ACCOUNT ACTIVITY (AT Transactions) ====================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS account_activity (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    activity_date DATE NOT NULL,
    irs_transaction_code TEXT NOT NULL,
    explanation TEXT,
    amount DECIMAL(15, 2),
    calculated_transaction_type TEXT,
    affects_balance BOOLEAN DEFAULT FALSE,
    affects_csed BOOLEAN DEFAULT FALSE,
    indicates_collection_action BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === TAX PROJECTIONS =======================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS tax_projections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_period TEXT NOT NULL,
    tp_income DECIMAL(15, 2) DEFAULT 0,
    tp_withholding DECIMAL(15, 2) DEFAULT 0,
    spouse_income DECIMAL(15, 2) DEFAULT 0,
    spouse_withholding DECIMAL(15, 2) DEFAULT 0,
    combined_income DECIMAL(15, 2) DEFAULT 0,
    combined_withholding DECIMAL(15, 2) DEFAULT 0,
    projected_tax DECIMAL(15, 2) DEFAULT 0,
    projected_refund_or_owed DECIMAL(15, 2) DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, tax_period)
);

-- ============================================================================
-- === CSED TOLLING EVENTS ===================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS csed_tolling_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    tolling_type TEXT NOT NULL, -- bankruptcy, oic, cdp, penalty, etc.
    start_code TEXT,
    start_date DATE,
    end_code TEXT,
    end_date DATE,
    interval_days INTEGER DEFAULT 0,
    additional_toll_days INTEGER DEFAULT 0,
    total_toll_days INTEGER DEFAULT 0,
    is_open BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === RESOLUTION OPTIONS ====================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS resolution_options (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    total_tax_liability DECIMAL(15, 2) NOT NULL,
    disposable_income_monthly DECIMAL(15, 2) NOT NULL,
    asset_equity DECIMAL(15, 2) DEFAULT 0,
    filing_status TEXT,
    months_remaining_csed INTEGER,
    
    -- Installment Agreement (IA)
    ia_eligible BOOLEAN DEFAULT FALSE,
    ia_monthly_payment DECIMAL(15, 2),
    ia_term_months INTEGER,
    
    -- Offer in Compromise (OIC)
    oic_eligible BOOLEAN DEFAULT FALSE,
    oic_offer_amount DECIMAL(15, 2),
    oic_rcp DECIMAL(15, 2), -- Reasonable Collection Potential
    oic_future_income_potential DECIMAL(15, 2),
    oic_savings DECIMAL(15, 2),
    
    -- Currently Not Collectible (CNC)
    cnc_eligible BOOLEAN DEFAULT FALSE,
    cnc_reason TEXT,
    
    -- Metadata
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);

-- ============================================================================
-- === BUSINESS RULE CONFIGURATION TABLES ====================================
-- ============================================================================

-- WI Type Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS wi_type_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    form_code TEXT NOT NULL UNIQUE,
    form_name TEXT NOT NULL,
    category TEXT NOT NULL, -- SE, Non-SE, Neither
    is_self_employment BOOLEAN DEFAULT FALSE,
    include_in_projection BOOLEAN DEFAULT TRUE,
    affects_resolution_options BOOLEAN DEFAULT FALSE,
    resolution_income_asset TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AT Transaction Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS at_transaction_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code TEXT NOT NULL UNIQUE,
    meaning TEXT NOT NULL,
    transaction_type TEXT NOT NULL,
    affects_balance BOOLEAN DEFAULT FALSE,
    affects_csed BOOLEAN DEFAULT FALSE,
    indicates_collection_action BOOLEAN DEFAULT FALSE,
    starts_csed BOOLEAN DEFAULT FALSE,
    csed_toll_days INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- CSED Calculation Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS csed_calculation_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    event_category TEXT NOT NULL,
    start_code TEXT,
    end_code TEXT,
    standard_days INTEGER DEFAULT 3652, -- 10 years
    additional_toll_days INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Status Definitions (from AI Glossary)
CREATE TABLE IF NOT EXISTS status_definitions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    status_code TEXT NOT NULL UNIQUE,
    description TEXT NOT NULL,
    next_actions TEXT[],
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === TRIGGERS ==============================================================
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Apply updated_at triggers to all tables
CREATE TRIGGER update_clients_updated_at BEFORE UPDATE ON clients
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_cases_updated_at BEFORE UPDATE ON cases
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tax_years_updated_at BEFORE UPDATE ON tax_years
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_income_documents_updated_at BEFORE UPDATE ON income_documents
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_account_activity_updated_at BEFORE UPDATE ON account_activity
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tax_projections_updated_at BEFORE UPDATE ON tax_projections
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_csed_tolling_events_updated_at BEFORE UPDATE ON csed_tolling_events
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_resolution_options_updated_at BEFORE UPDATE ON resolution_options
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- === COMMENTS ==============================================================
-- ============================================================================

COMMENT ON TABLE clients IS 'Taxpayers (individuals or couples)';
COMMENT ON TABLE cases IS 'Tax resolution engagements';
COMMENT ON TABLE tax_years IS 'Individual tax years with calculated fields';
COMMENT ON TABLE income_documents IS 'Income documents (W-2, 1099, etc.) - replaces WI Raw Data sheets';
COMMENT ON TABLE account_activity IS 'Account transcript transactions - replaces AT Raw Data sheets';
COMMENT ON TABLE tax_projections IS 'Calculated tax projections';
COMMENT ON TABLE csed_tolling_events IS 'CSED calculation tolling events';
COMMENT ON TABLE resolution_options IS 'Resolution options calculations (IA, OIC, CNC)';
COMMENT ON TABLE wi_type_rules IS 'WI form categorization rules from AI Glossary';
COMMENT ON TABLE at_transaction_rules IS 'AT transaction code rules from AI Glossary';
COMMENT ON TABLE csed_calculation_rules IS 'CSED calculation rules from AI Glossary';
COMMENT ON TABLE status_definitions IS 'Status code definitions from AI Glossary';




-- ============================================================================
-- Migration: 20250127000002_create_indexes.sql
-- ============================================================================

-- Migration: Create Indexes for Performance

-- Case lookups
CREATE INDEX IF NOT EXISTS idx_cases_case_number ON cases(case_number);
CREATE INDEX IF NOT EXISTS idx_cases_client_id ON cases(client_id);
CREATE INDEX IF NOT EXISTS idx_cases_status_code ON cases(status_code);

-- Tax year lookups
CREATE INDEX IF NOT EXISTS idx_tax_years_case_id ON tax_years(case_id);
CREATE INDEX IF NOT EXISTS idx_tax_years_year ON tax_years(year);
CREATE INDEX IF NOT EXISTS idx_tax_years_case_year ON tax_years(case_id, year);

-- Income documents
CREATE INDEX IF NOT EXISTS idx_income_documents_tax_year_id ON income_documents(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_income_documents_document_type ON income_documents(document_type);
CREATE INDEX IF NOT EXISTS idx_income_documents_category ON income_documents(calculated_category);

-- Account activity
CREATE INDEX IF NOT EXISTS idx_account_activity_tax_year_id ON account_activity(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_account_activity_code ON account_activity(irs_transaction_code);
CREATE INDEX IF NOT EXISTS idx_account_activity_date ON account_activity(activity_date);

-- Tax projections
CREATE INDEX IF NOT EXISTS idx_tax_projections_case_id ON tax_projections(case_id);
CREATE INDEX IF NOT EXISTS idx_tax_projections_tax_period ON tax_projections(tax_period);

-- CSED tolling events
CREATE INDEX IF NOT EXISTS idx_csed_tolling_tax_year_id ON csed_tolling_events(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_csed_tolling_type ON csed_tolling_events(tolling_type);

-- Resolution options
CREATE INDEX IF NOT EXISTS idx_resolution_options_case_id ON resolution_options(case_id);

-- Business rules
CREATE INDEX IF NOT EXISTS idx_wi_type_rules_form_code ON wi_type_rules(form_code);
CREATE INDEX IF NOT EXISTS idx_at_transaction_rules_code ON at_transaction_rules(code);
CREATE INDEX IF NOT EXISTS idx_status_definitions_code ON status_definitions(status_code);

-- Full text search indexes (for case search)
CREATE INDEX IF NOT EXISTS idx_cases_case_number_trgm ON cases USING gin(case_number gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_clients_ssn_trgm ON clients USING gin(primary_taxpayer_ssn gin_trgm_ops);

-- Enable pg_trgm extension for fuzzy search
CREATE EXTENSION IF NOT EXISTS pg_trgm;




-- ============================================================================
-- Migration: 20250127000003_rls_policies.sql
-- ============================================================================

-- Migration: Row Level Security (RLS) Policies

-- Enable RLS on all tables
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE cases ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE income_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_projections ENABLE ROW LEVEL SECURITY;
ALTER TABLE csed_tolling_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE resolution_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE wi_type_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE at_transaction_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE csed_calculation_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE status_definitions ENABLE ROW LEVEL SECURITY;

-- Policy: Allow authenticated users to read all data
-- (Adjust based on your authentication requirements)

-- For development: Allow all access (REMOVE IN PRODUCTION)
CREATE POLICY "Allow all for authenticated users" ON clients
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON cases
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON tax_years
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON income_documents
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON account_activity
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON tax_projections
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON csed_tolling_events
    FOR ALL USING (true);

CREATE POLICY "Allow all for authenticated users" ON resolution_options
    FOR ALL USING (true);

-- Business rules are read-only for all
CREATE POLICY "Allow read for all" ON wi_type_rules
    FOR SELECT USING (true);

CREATE POLICY "Allow read for all" ON at_transaction_rules
    FOR SELECT USING (true);

CREATE POLICY "Allow read for all" ON csed_calculation_rules
    FOR SELECT USING (true);

CREATE POLICY "Allow read for all" ON status_definitions
    FOR SELECT USING (true);

-- NOTE: In production, replace with proper authentication-based policies:
-- Example:
-- CREATE POLICY "Users can view their own cases" ON cases
--     FOR SELECT USING (auth.uid()::text = user_id);




-- ============================================================================
-- Migration: 20250127000004_create_functions.sql
-- ============================================================================

-- Migration: Create Database Functions
-- Replicates calculation logic from Google Sheets

-- ============================================================================
-- === FUNCTION: Categorize Income Document ==================================
-- ============================================================================

CREATE OR REPLACE FUNCTION categorize_income_document(
    p_document_type TEXT
)
RETURNS TABLE (
    category TEXT,
    is_self_employment BOOLEAN,
    include_in_projection BOOLEAN,
    affects_resolution_options BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        wtr.category::TEXT,
        wtr.is_self_employment,
        wtr.include_in_projection,
        COALESCE(wtr.affects_resolution_options, false)
    FROM wi_type_rules wtr
    WHERE wtr.form_code = p_document_type
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Process IRS Transaction =====================================
-- ============================================================================

CREATE OR REPLACE FUNCTION process_irs_transaction(
    p_code TEXT
)
RETURNS TABLE (
    transaction_type TEXT,
    affects_balance BOOLEAN,
    affects_csed BOOLEAN,
    indicates_collection_action BOOLEAN,
    starts_csed BOOLEAN,
    csed_toll_days INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        atr.transaction_type::TEXT,
        atr.affects_balance,
        atr.affects_csed,
        atr.indicates_collection_action,
        atr.starts_csed,
        atr.csed_toll_days
    FROM at_transaction_rules atr
    WHERE atr.code = p_code
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate Tax Projection ====================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_tax_projection(
    p_case_id UUID,
    p_year INTEGER
)
RETURNS TABLE (
    total_income DECIMAL(15, 2),
    total_withholding DECIMAL(15, 2),
    se_income DECIMAL(15, 2),
    nonse_income DECIMAL(15, 2),
    projected_tax DECIMAL(15, 2),
    projected_refund_or_owed DECIMAL(15, 2),
    estimated_agi DECIMAL(15, 2)
) AS $$
DECLARE
    v_se_income DECIMAL(15, 2) := 0;
    v_nonse_income DECIMAL(15, 2) := 0;
    v_se_withholding DECIMAL(15, 2) := 0;
    v_nonse_withholding DECIMAL(15, 2) := 0;
    v_total_income DECIMAL(15, 2);
    v_total_withholding DECIMAL(15, 2);
    v_estimated_agi DECIMAL(15, 2);
    v_projected_tax DECIMAL(15, 2);
BEGIN
    -- Get tax year ID
    DECLARE
        v_tax_year_id UUID;
    BEGIN
        SELECT id INTO v_tax_year_id
        FROM tax_years
        WHERE case_id = p_case_id AND year = p_year
        LIMIT 1;
        
        IF v_tax_year_id IS NULL THEN
            RAISE EXCEPTION 'Tax year % not found for case %', p_year, p_case_id;
        END IF;
        
        -- Calculate SE and Non-SE income
        SELECT 
            COALESCE(SUM(CASE WHEN calculated_category = 'SE' THEN gross_amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'Non-SE' THEN gross_amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'SE' THEN federal_withholding ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'Non-SE' THEN federal_withholding ELSE 0 END), 0)
        INTO v_se_income, v_nonse_income, v_se_withholding, v_nonse_withholding
        FROM income_documents
        WHERE tax_year_id = v_tax_year_id;
        
        -- Calculate totals
        v_total_income := v_se_income + v_nonse_income;
        v_total_withholding := v_se_withholding + v_nonse_withholding;
        
        -- Calculate Estimated AGI: Total Income - (SE Income * 0.0765)
        v_estimated_agi := v_total_income - (v_se_income * 0.0765);
        
        -- Projected tax (simplified - would need actual tax brackets)
        v_projected_tax := v_estimated_agi * 0.15; -- Placeholder
        
        RETURN QUERY SELECT 
            v_total_income,
            v_total_withholding,
            v_se_income,
            v_nonse_income,
            v_projected_tax,
            v_projected_tax - v_total_withholding,
            v_estimated_agi;
    END;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate CSED ==============================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_csed(
    p_tax_year_id UUID
)
RETURNS DATE AS $$
DECLARE
    v_return_filed_date DATE;
    v_base_csed DATE;
    v_total_toll_days INTEGER := 0;
    v_calculated_csed DATE;
BEGIN
    -- Get return filed date
    SELECT return_filed_date INTO v_return_filed_date
    FROM tax_years
    WHERE id = p_tax_year_id;
    
    IF v_return_filed_date IS NULL THEN
        RETURN NULL; -- CSED is OPEN
    END IF;
    
    -- Base CSED: Return Filed Date + 10 years
    v_base_csed := v_return_filed_date + INTERVAL '10 years';
    
    -- Add tolling days from events
    SELECT COALESCE(SUM(total_toll_days), 0) INTO v_total_toll_days
    FROM csed_tolling_events
    WHERE tax_year_id = p_tax_year_id
      AND is_open = false;
    
    -- Calculate final CSED
    v_calculated_csed := v_base_csed + (v_total_toll_days || ' days')::INTERVAL;
    
    RETURN v_calculated_csed;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate WI Summary ========================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_wi_summary(
    p_case_id UUID,
    p_year INTEGER DEFAULT NULL
)
RETURNS TABLE (
    year INTEGER,
    total_forms INTEGER,
    se_income DECIMAL(15, 2),
    se_withholding DECIMAL(15, 2),
    nonse_income DECIMAL(15, 2),
    nonse_withholding DECIMAL(15, 2),
    other_income DECIMAL(15, 2),
    other_withholding DECIMAL(15, 2),
    total_income DECIMAL(15, 2),
    total_withholding DECIMAL(15, 2),
    estimated_agi DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ty.year,
        COUNT(id.id)::INTEGER as total_forms,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.gross_amount ELSE 0 END), 0) as se_income,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.federal_withholding ELSE 0 END), 0) as se_withholding,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'Non-SE' THEN id.gross_amount ELSE 0 END), 0) as nonse_income,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'Non-SE' THEN id.federal_withholding ELSE 0 END), 0) as nonse_withholding,
        COALESCE(SUM(CASE WHEN id.calculated_category NOT IN ('SE', 'Non-SE') THEN id.gross_amount ELSE 0 END), 0) as other_income,
        COALESCE(SUM(CASE WHEN id.calculated_category NOT IN ('SE', 'Non-SE') THEN id.federal_withholding ELSE 0 END), 0) as other_withholding,
        COALESCE(SUM(id.gross_amount), 0) as total_income,
        COALESCE(SUM(id.federal_withholding), 0) as total_withholding,
        COALESCE(SUM(id.gross_amount), 0) - (COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.gross_amount ELSE 0 END), 0) * 0.0765) as estimated_agi
    FROM tax_years ty
    LEFT JOIN income_documents id ON id.tax_year_id = ty.id
    WHERE ty.case_id = p_case_id
      AND (p_year IS NULL OR ty.year = p_year)
    GROUP BY ty.year
    ORDER BY ty.year DESC;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === TRIGGER: Auto-categorize income documents =============================
-- ============================================================================

CREATE OR REPLACE FUNCTION auto_categorize_income_document()
RETURNS TRIGGER AS $$
BEGIN
    -- Auto-categorize when document_type is set
    IF NEW.document_type IS NOT NULL THEN
        SELECT 
            category,
            is_self_employment,
            include_in_projection
        INTO 
            NEW.calculated_category,
            NEW.is_self_employment,
            NEW.include_in_projection
        FROM categorize_income_document(NEW.document_type)
        LIMIT 1;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_categorize_income_document
    BEFORE INSERT OR UPDATE OF document_type ON income_documents
    FOR EACH ROW
    EXECUTE FUNCTION auto_categorize_income_document();

-- ============================================================================
-- === TRIGGER: Auto-process account activity =================================
-- ============================================================================

CREATE OR REPLACE FUNCTION auto_process_account_activity()
RETURNS TRIGGER AS $$
BEGIN
    -- Auto-process when transaction code is set
    IF NEW.irs_transaction_code IS NOT NULL THEN
        SELECT 
            transaction_type,
            affects_balance,
            affects_csed,
            indicates_collection_action,
            starts_csed
        INTO 
            NEW.calculated_transaction_type,
            NEW.affects_balance,
            NEW.affects_csed,
            NEW.indicates_collection_action,
            NEW.affects_csed  -- Using affects_csed as proxy for starts_csed
        FROM process_irs_transaction(NEW.irs_transaction_code)
        LIMIT 1;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_process_account_activity
    BEFORE INSERT OR UPDATE OF irs_transaction_code ON account_activity
    FOR EACH ROW
    EXECUTE FUNCTION auto_process_account_activity();



