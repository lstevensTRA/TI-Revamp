-- Migration: Create Tax Processing Schema
-- This includes all tables from supabase-schema-modern.sql plus Resolution Options

-- Enable UUID extension (Supabase uses gen_random_uuid() by default)
-- CREATE EXTENSION IF NOT EXISTS "uuid-ossp";  -- Not needed, gen_random_uuid() is built-in

-- ============================================================================
-- === CORE ENTITIES ==========================================================
-- ============================================================================

-- Clients table
CREATE TABLE IF NOT EXISTS clients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    primary_taxpayer_ssn TEXT NOT NULL UNIQUE,
    primary_taxpayer_name TEXT NOT NULL,
    spouse_ssn TEXT,
    spouse_name TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cases table
CREATE TABLE IF NOT EXISTS cases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_number TEXT NOT NULL UNIQUE,
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    status_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Tax Years table
CREATE TABLE IF NOT EXISTS tax_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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

