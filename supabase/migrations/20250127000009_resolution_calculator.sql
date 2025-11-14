-- Migration: Resolution Calculator Schema
-- Stores resolution analyses, DI calculations, and cost-of-inaction data

-- Resolution Analyses Table
CREATE TABLE IF NOT EXISTS resolution_analyses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    analysis_date TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Client Profile Data
    total_liability DECIMAL(15, 2) NOT NULL,
    monthly_disposable_income DECIMAL(15, 2) NOT NULL,
    asset_equity DECIMAL(15, 2) DEFAULT 0,
    csed_date DATE,
    months_to_csed INTEGER,
    filing_compliance BOOLEAN DEFAULT TRUE,
    
    -- Resolution Qualifications
    oic_qualified BOOLEAN DEFAULT FALSE,
    oic_offer_amount DECIMAL(15, 2),
    oic_rcp DECIMAL(15, 2),
    oic_savings_amount DECIMAL(15, 2),
    oic_savings_percentage DECIMAL(5, 2),
    
    cnc_qualified BOOLEAN DEFAULT FALSE,
    cnc_protection_period TEXT,
    
    ia_qualified BOOLEAN DEFAULT FALSE,
    ia_type TEXT, -- 'Streamlined' or 'Regular'
    ia_monthly_payment DECIMAL(15, 2),
    ia_payoff_months INTEGER,
    ia_total_interest DECIMAL(15, 2),
    
    ppia_qualified BOOLEAN DEFAULT FALSE,
    ppia_monthly_payment DECIMAL(15, 2),
    ppia_total_paid DECIMAL(15, 2),
    ppia_amount_forgiven DECIMAL(15, 2),
    
    -- Recommendation
    recommended_strategy TEXT CHECK (recommended_strategy IN ('OIC', 'CNC', 'IA', 'PPIA')),
    
    -- Cost of Inaction (stored as JSONB for flexibility)
    cost_of_inaction JSONB,
    
    -- Metadata
    created_by TEXT,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(case_id, analysis_date)
);

-- DI Calculations Table
CREATE TABLE IF NOT EXISTS di_calculations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    calculation_date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    -- Income Data
    gross_monthly_income DECIMAL(15, 2) NOT NULL,
    income_sources JSONB, -- Array of income sources with amounts
    
    -- Expense Data (stored as JSONB for flexibility)
    allowable_expenses JSONB NOT NULL, -- {housing: 2000, food: 800, etc.}
    irs_standards_used BOOLEAN DEFAULT TRUE,
    
    -- Calculated Values
    total_allowable_expenses DECIMAL(15, 2) NOT NULL,
    net_disposable_income DECIMAL(15, 2) NOT NULL,
    
    -- Data Source
    data_source TEXT CHECK (data_source IN ('excel', 'supabase', 'manual')),
    source_sheet_name TEXT, -- If from Excel
    
    -- Metadata
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Resolution Scenarios Table (for what-if analysis)
CREATE TABLE IF NOT EXISTS resolution_scenarios (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    scenario_name TEXT NOT NULL,
    
    -- Scenario Parameters
    adjusted_disposable_income DECIMAL(15, 2),
    adjusted_asset_equity DECIMAL(15, 2),
    adjusted_liability DECIMAL(15, 2),
    
    -- Results
    resolution_analysis_id UUID REFERENCES resolution_analyses(id) ON DELETE CASCADE,
    
    -- Metadata
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cost of Inaction Projections Table
CREATE TABLE IF NOT EXISTS cost_of_inaction_projections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    projection_date DATE NOT NULL,
    
    -- Projections by time period
    current_balance DECIMAL(15, 2) NOT NULL,
    six_months_balance DECIMAL(15, 2),
    one_year_balance DECIMAL(15, 2),
    two_years_balance DECIMAL(15, 2),
    five_years_balance DECIMAL(15, 2),
    
    -- Breakdown
    principal_debt DECIMAL(15, 2),
    accrued_interest DECIMAL(15, 2),
    failure_to_pay_penalty DECIMAL(15, 2),
    failure_to_file_penalty DECIMAL(15, 2),
    enforced_collection_costs DECIMAL(15, 2),
    
    -- Collection Risks (stored as JSONB)
    collection_risks JSONB, -- {wageGarnishment: {...}, bankLevy: {...}, etc.}
    
    -- Monthly cost breakdown
    monthly_interest_cost DECIMAL(15, 2),
    monthly_penalty_cost DECIMAL(15, 2),
    total_monthly_cost DECIMAL(15, 2),
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_resolution_analyses_case_id ON resolution_analyses(case_id);
CREATE INDEX IF NOT EXISTS idx_resolution_analyses_date ON resolution_analyses(analysis_date);
CREATE INDEX IF NOT EXISTS idx_di_calculations_case_id ON di_calculations(case_id);
CREATE INDEX IF NOT EXISTS idx_di_calculations_date ON di_calculations(calculation_date);
CREATE INDEX IF NOT EXISTS idx_resolution_scenarios_case_id ON resolution_scenarios(case_id);
CREATE INDEX IF NOT EXISTS idx_cost_projections_case_id ON cost_of_inaction_projections(case_id);

-- Update triggers
CREATE TRIGGER update_resolution_analyses_updated_at BEFORE UPDATE ON resolution_analyses
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_di_calculations_updated_at BEFORE UPDATE ON di_calculations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_resolution_scenarios_updated_at BEFORE UPDATE ON resolution_scenarios
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_cost_projections_updated_at BEFORE UPDATE ON cost_of_inaction_projections
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Comments
COMMENT ON TABLE resolution_analyses IS 'Comprehensive resolution strategy analysis for each case';
COMMENT ON TABLE di_calculations IS 'Disposable Income calculations from Excel or Supabase';
COMMENT ON TABLE resolution_scenarios IS 'What-if scenarios for resolution planning';
COMMENT ON TABLE cost_of_inaction_projections IS 'Projected costs of not taking action';

