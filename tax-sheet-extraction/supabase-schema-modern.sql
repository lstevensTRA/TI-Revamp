-- ============================================================================
-- MODERN TAX CASE MANAGEMENT SYSTEM DATABASE SCHEMA
-- ============================================================================
-- This schema implements the LOGIC from Google Sheets in a proper relational
-- database structure. It does NOT copy sheet structures literally.
--
-- Source: business_logic_extraction.py, macros.gs, AI Glossary.xlsx
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- === CORE ENTITIES (Professional CRM/Case Management Structure) ==========
-- ============================================================================

-- Clients: Represents a person or couple (not a row in a sheet)
CREATE TABLE clients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    primary_taxpayer_ssn TEXT UNIQUE NOT NULL,
    primary_taxpayer_name TEXT NOT NULL,
    spouse_ssn TEXT,
    spouse_name TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cases: A tax resolution engagement (not a spreadsheet)
CREATE TABLE cases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    case_number TEXT UNIQUE NOT NULL,  -- Your existing case_id
    status_code TEXT,  -- References status_definitions table
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Tax Years: Each tax year is its own entity with relationships
CREATE TABLE tax_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    year INTEGER NOT NULL,
    filing_status TEXT,  -- Single, MFJ, MFS, HOH, etc.
    
    -- Calculated fields using TI sheet formulas
    calculated_agi DECIMAL(15, 2),  -- Using estimated_agi formula
    calculated_tax_liability DECIMAL(15, 2),  -- Using TI sheet formula
    calculated_account_balance DECIMAL(15, 2),  -- From AT data
    
    -- Return filing status
    return_filed BOOLEAN DEFAULT FALSE,
    return_filed_date DATE,
    owner TEXT CHECK (owner IN ('E', 'P')),  -- E-filed or Paper
    
    -- CSED calculation
    base_csed_date DATE,  -- Return filed date + 10 years
    calculated_csed_date DATE,  -- After tolling adjustments
    
    UNIQUE(case_id, year),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Income Documents: Instead of "WI Raw Data", we have proper income documents
CREATE TABLE income_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    
    -- Document identification
    document_type TEXT NOT NULL,  -- References wi_type_rules.form_code
    payer_ein TEXT,
    payer_name TEXT,
    payer_address TEXT,
    recipient_ssn TEXT,
    recipient_name TEXT,
    recipient_address TEXT,
    
    -- Amounts (the actual data)
    gross_amount DECIMAL(15, 2),
    federal_withholding DECIMAL(15, 2),
    
    -- Calculated fields using AI Glossary rules
    calculated_category TEXT,  -- Computed using wi_type_rules (SE, Non-SE, Neither)
    is_self_employment BOOLEAN,  -- Computed using wi_type_rules
    include_in_projection BOOLEAN,  -- Computed using wi_type_rules
    
    -- Form-specific fields stored as JSONB
    form_fields JSONB,  -- Form-specific data (e.g., Distribution Code for 1099-R)
    
    -- Source tracking
    source_file TEXT,  -- Original PDF filename
    parsed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Account Activity: Instead of "AT Raw Data", we have account activity
CREATE TABLE account_activity (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    
    activity_date DATE NOT NULL,
    irs_transaction_code TEXT NOT NULL,  -- References at_transaction_rules.code
    description TEXT,
    amount DECIMAL(15, 2),
    
    -- Calculated using AI Glossary rules
    calculated_effect TEXT,  -- Using at_transaction_rules.transaction_type
    affects_csed BOOLEAN,  -- Using at_transaction_rules.csed_toll_days
    indicates_collection_action BOOLEAN,  -- Using at_transaction_rules.indicates_collection_action
    affects_balance BOOLEAN,  -- Using at_transaction_rules.affects_balance
    
    -- Source tracking
    source_file TEXT,
    parsed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Tax Projections: Calculated projections using TI sheet formulas
CREATE TABLE tax_projections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_period TEXT NOT NULL,  -- "2024", "2024 TP", "2024 S", etc.
    
    -- Taxpayer data
    tp_income DECIMAL(15, 2),
    tp_withholding DECIMAL(15, 2),
    tp_se_income DECIMAL(15, 2),
    tp_nonse_income DECIMAL(15, 2),
    
    -- Spouse data
    spouse_income DECIMAL(15, 2),
    spouse_withholding DECIMAL(15, 2),
    spouse_se_income DECIMAL(15, 2),
    spouse_nonse_income DECIMAL(15, 2),
    
    -- Combined calculations
    combined_income DECIMAL(15, 2),
    combined_withholding DECIMAL(15, 2),
    
    -- Projected tax (using TI sheet formula)
    projected_tax DECIMAL(15, 2),
    projected_refund_or_owed DECIMAL(15, 2),  -- Withholding - Projected Tax
    
    -- Calculation metadata
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    calculation_version TEXT,  -- Track formula version
    
    UNIQUE(case_id, tax_period),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- CSED Tolling Events: Track tolling events for CSED calculations
CREATE TABLE csed_tolling_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    
    tolling_type TEXT NOT NULL,  -- bankruptcy, oic, cdp, penalty, etc.
    start_code TEXT,  -- Starting transaction code
    start_explanation TEXT,
    start_date DATE,
    
    end_code TEXT,  -- Ending transaction code
    end_explanation TEXT,
    end_date DATE,
    
    -- Calculated tolling
    interval_days INTEGER,  -- Days between start and end
    additional_toll_days INTEGER,  -- Extra days (e.g., 180 for bankruptcy, 30 for OIC)
    total_toll_days INTEGER,  -- interval_days + additional_toll_days
    
    -- Status
    is_open BOOLEAN DEFAULT FALSE,  -- If end_date is NULL or in future
    status TEXT,  -- matched, unmatched, open
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === BUSINESS RULE CONFIGURATION TABLES (from AI Glossary) =================
-- ============================================================================

-- WI Type Rules: From AI_Glossary.xlsx - WI Types sheet
CREATE TABLE wi_type_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    form_code TEXT UNIQUE NOT NULL,  -- "W-2", "1099-NEC", etc.
    form_full_name TEXT,
    category TEXT NOT NULL,  -- employment, self_employment, investment, neither
    line_item_for_ti TEXT,  -- Which TI calculation uses this
    is_self_employment BOOLEAN NOT NULL,
    include_in_projection BOOLEAN NOT NULL,
    affects_resolution_options BOOLEAN DEFAULT FALSE,
    resolution_income_asset TEXT,
    form_433_line TEXT,
    
    -- Income calculation rules
    income_fields JSONB,  -- Array of field names that contribute to income
    withholding_fields JSONB,  -- Array of field names that contribute to withholding
    
    -- Additional metadata
    threshold_amount DECIMAL(15, 2),  -- e.g., 1099-K threshold of 600
    notes TEXT,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AT Transaction Rules: From AI_Glossary.xlsx - LevyGarnishment sheet
CREATE TABLE at_transaction_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT UNIQUE NOT NULL,
    description TEXT,
    transaction_type TEXT NOT NULL,  -- return_filed, tax_assessment, oic_pending, etc.
    is_levy_indicator BOOLEAN DEFAULT FALSE,
    is_lien_indicator BOOLEAN DEFAULT FALSE,
    affects_balance BOOLEAN DEFAULT TRUE,
    indicates_collection_action BOOLEAN DEFAULT FALSE,
    csed_toll_days INTEGER DEFAULT 0,  -- Additional days to add to CSED
    starts_csed BOOLEAN DEFAULT FALSE,  -- Code 150 starts the 10-year clock
    good_code TEXT,  -- Code that resolves this
    bad_code TEXT,  -- Code that worsens this
    
    -- File status rules (for code 150)
    file_status_rules JSONB,  -- filed_if_text_contains, not_filed_if_text_contains
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- CSED Calculation Rules: From AI_Glossary.xlsx - CSEDs sheet
CREATE TABLE csed_calculation_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_category TEXT NOT NULL,  -- bankruptcy, oic, cdp, penalty, etc.
    start_code TEXT,
    start_description TEXT,
    end_code TEXT,
    end_description TEXT,
    standard_days INTEGER DEFAULT 3652,  -- 10 years
    additional_toll_days INTEGER DEFAULT 0,
    
    -- Matching rules
    requires_exact_code_match BOOLEAN DEFAULT TRUE,
    fuzzy_match_threshold INTEGER DEFAULT 85,  -- For explanation matching
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Status Definitions: From AI_Glossary.xlsx - Column G Status
CREATE TABLE status_definitions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    status_code TEXT UNIQUE NOT NULL,
    description TEXT,
    next_actions TEXT[],  -- Array of possible next actions
    is_active BOOLEAN DEFAULT TRUE,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === SERVICE AND RESOLUTION OPTIONS (from Logiqs Integration) ==============
-- ============================================================================

-- Case Services: Services assigned to a case (from Logiqs)
CREATE TABLE case_services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    service_id INTEGER,  -- Logiqs service ID
    service_name TEXT,
    is_selected BOOLEAN DEFAULT FALSE,
    assigned_date DATE,
    completed_date DATE,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Case Tasks: Tasks created from TI data (from Logiqs)
CREATE TABLE case_tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    subject TEXT NOT NULL,
    task_type INTEGER,
    due_date TIMESTAMP WITH TIME ZONE,
    reminder TIMESTAMP WITH TIME ZONE,
    comments TEXT,
    assigned_user_ids INTEGER[],  -- Array of user IDs
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Case Metadata: Additional case information (from Logiqs Raw Data)
CREATE TABLE case_metadata (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    ti_rep TEXT,
    tax_liability TEXT,
    total_assigned_fees TEXT,
    upsale_pricing_agent_name TEXT,
    upsale_complete_date TEXT,
    complexity_score TEXT,
    assigned_so_name TEXT,
    so2_name TEXT,
    
    -- Resolution options (from ResoOptionsPatch macro)
    resolution_option_1 TEXT,
    resolution_option_2 TEXT,
    resolution_option_3 TEXT,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === INDEXES FOR PERFORMANCE ===============================================
-- ============================================================================

-- Case lookups
CREATE INDEX idx_cases_case_number ON cases(case_number);
CREATE INDEX idx_cases_client_id ON cases(client_id);
CREATE INDEX idx_cases_status_code ON cases(status_code);

-- Tax year lookups
CREATE INDEX idx_tax_years_case_id ON tax_years(case_id);
CREATE INDEX idx_tax_years_year ON tax_years(year);
CREATE INDEX idx_tax_years_case_year ON tax_years(case_id, year);

-- Income document lookups
CREATE INDEX idx_income_documents_tax_year_id ON income_documents(tax_year_id);
CREATE INDEX idx_income_documents_document_type ON income_documents(document_type);
CREATE INDEX idx_income_documents_category ON income_documents(calculated_category);

-- Account activity lookups
CREATE INDEX idx_account_activity_tax_year_id ON account_activity(tax_year_id);
CREATE INDEX idx_account_activity_code ON account_activity(irs_transaction_code);
CREATE INDEX idx_account_activity_date ON account_activity(activity_date);

-- Tax projection lookups
CREATE INDEX idx_tax_projections_case_id ON tax_projections(case_id);
CREATE INDEX idx_tax_projections_tax_period ON tax_projections(tax_period);

-- CSED tolling lookups
CREATE INDEX idx_csed_tolling_tax_year_id ON csed_tolling_events(tax_year_id);
CREATE INDEX idx_csed_tolling_type ON csed_tolling_events(tolling_type);

-- Business rule lookups
CREATE INDEX idx_wi_type_rules_form_code ON wi_type_rules(form_code);
CREATE INDEX idx_at_transaction_rules_code ON at_transaction_rules(code);
CREATE INDEX idx_at_transaction_rules_type ON at_transaction_rules(transaction_type);

-- ============================================================================
-- === TRIGGERS FOR UPDATED_AT ===============================================
-- ============================================================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply triggers to all tables with updated_at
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

CREATE TRIGGER update_wi_type_rules_updated_at BEFORE UPDATE ON wi_type_rules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_at_transaction_rules_updated_at BEFORE UPDATE ON at_transaction_rules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_csed_calculation_rules_updated_at BEFORE UPDATE ON csed_calculation_rules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_status_definitions_updated_at BEFORE UPDATE ON status_definitions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_case_services_updated_at BEFORE UPDATE ON case_services
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_case_tasks_updated_at BEFORE UPDATE ON case_tasks
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_case_metadata_updated_at BEFORE UPDATE ON case_metadata
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- === ROW LEVEL SECURITY (Enable RLS) =======================================
-- ============================================================================

ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE cases ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE income_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_projections ENABLE ROW LEVEL SECURITY;
ALTER TABLE csed_tolling_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE case_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE case_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE case_metadata ENABLE ROW LEVEL SECURITY;

-- Note: RLS policies should be configured based on your authentication requirements
-- Example policy (adjust as needed):
-- CREATE POLICY "Users can view their own case data" ON cases
--     FOR SELECT USING (auth.uid()::text = case_id);

-- ============================================================================
-- === COMMENTS FOR DOCUMENTATION =============================================
-- ============================================================================

COMMENT ON TABLE clients IS 'Core client entity - represents a person or couple, not a sheet row';
COMMENT ON TABLE cases IS 'Tax resolution engagement - represents a case, not a spreadsheet';
COMMENT ON TABLE tax_years IS 'Each tax year is its own entity with calculated fields using TI sheet formulas';
COMMENT ON TABLE income_documents IS 'Income documents (W-2, 1099s) - replaces WI Raw Data sheets';
COMMENT ON TABLE account_activity IS 'IRS account activity - replaces AT Raw Data sheets';
COMMENT ON TABLE tax_projections IS 'Calculated tax projections using TI sheet formulas';
COMMENT ON TABLE csed_tolling_events IS 'CSED tolling events for calculation adjustments';
COMMENT ON TABLE wi_type_rules IS 'WI form categorization rules from AI Glossary';
COMMENT ON TABLE at_transaction_rules IS 'AT transaction code rules from AI Glossary';
COMMENT ON TABLE csed_calculation_rules IS 'CSED calculation rules from AI Glossary';

