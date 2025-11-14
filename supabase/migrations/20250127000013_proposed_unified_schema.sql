-- ============================================================================
-- PROPOSED UNIFIED SCHEMA
-- ============================================================================
-- This migration implements the complete unified schema covering:
-- 1. Complete Field Inventory (all sheet fields)
-- 2. Macros Field Inventory (all macro cell references and formulas)
-- 3. AI Glossary Field Inventory (all business rule configuration tables)
--
-- Based on: COMPLETE_UNIFIED_FIELD_INVENTORY.md
-- ============================================================================

-- ============================================================================
-- === MACRO-DERIVED TABLES (from macros.gs) ================================
-- ============================================================================

-- WI Transfer Data (from runWITransfers macro)
-- Stores data transferred from WI Raw Data sheets to Tax Investigation Q:T columns
CREATE TABLE IF NOT EXISTS wi_transfer_data (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    source_sheet TEXT NOT NULL, -- WI Raw Data {YY} sheet name
    lookup_key TEXT NOT NULL, -- AK3, AK28, or AK53 value (normalized tax period)
    lookup_cell TEXT NOT NULL, -- 'AK3', 'AK28', or 'AK53'
    q_value DECIMAL(15, 2), -- From AR7, AR32, or AR57
    r_value DECIMAL(15, 2), -- From AR8, AR33, or AR58
    s_value DECIMAL(15, 2), -- From AR9, AR34, or AR59
    t_value DECIMAL(15, 2), -- From AR10, AR35, or AR60
    source_cells TEXT, -- 'AR7:AR10', 'AR32:AR35', or 'AR57:AR60'
    transfer_order INTEGER NOT NULL, -- Processing order (last-wins overwrite mode)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_wi_transfer_data_tax_year_id ON wi_transfer_data(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_wi_transfer_data_lookup_key ON wi_transfer_data(lookup_key);

COMMENT ON TABLE wi_transfer_data IS 'WI → TI data transfer (from runWITransfers macro). Maps WI Raw Data AR7:AR10/AR32:AR35/AR57:AR60 to Tax Investigation Q:T columns via AK3/AK28/AK53 lookup keys.';

-- Resolution Options (from ResoOptionsPatch macro)
-- Already exists, but we'll add the ResoOptionsPatch formula fields
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d184 TEXT; -- Taxpayer Employer (='Logiqs Raw Data'!C61)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d185 TEXT; -- Spouse Employer (='logiqs raw data'!C76)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d186 DECIMAL(15, 2); -- Monthly Income Total (=SUM('logiqs raw data'!AL7:AL8))
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS e186 DECIMAL(15, 2); -- Monthly Expenses Total (=SUM('logiqs raw data'!AK7:AK8))
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d187 DECIMAL(15, 2); -- Food Expense (='logiqs raw data'!AL5)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS e188 DECIMAL(15, 2); -- Public Transportation (='logiqs raw data'!AL4)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d189 DECIMAL(15, 2); -- Health Insurance (='logiqs raw data'!B79)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d190 DECIMAL(15, 2); -- Health Out of Pocket (='logiqs raw data'!C80)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d194 DECIMAL(15, 2); -- Court Ordered Payments (='logiqs raw data'!B87)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d195 DECIMAL(15, 2); -- Child Care (='logiqs raw data'!B88)
ALTER TABLE resolution_options ADD COLUMN IF NOT EXISTS d196 DECIMAL(15, 2); -- Term Life Insurance (='logiqs raw data'!B90)

COMMENT ON COLUMN resolution_options.d184 IS 'ResoOptionsPatch formula: =''Logiqs Raw Data''!C61 (Taxpayer Employer)';
COMMENT ON COLUMN resolution_options.d185 IS 'ResoOptionsPatch formula: =''logiqs raw data''!C76 (Spouse Employer)';
COMMENT ON COLUMN resolution_options.d186 IS 'ResoOptionsPatch formula: =SUM(''logiqs raw data''!AL7:AL8) (Monthly Income Total)';
COMMENT ON COLUMN resolution_options.e186 IS 'ResoOptionsPatch formula: =SUM(''logiqs raw data''!AK7:AK8) (Monthly Expenses Total)';
COMMENT ON COLUMN resolution_options.d187 IS 'ResoOptionsPatch formula: =''logiqs raw data''!AL5 (Food Expense)';
COMMENT ON COLUMN resolution_options.e188 IS 'ResoOptionsPatch formula: =''logiqs raw data''!AL4 (Public Transportation)';
COMMENT ON COLUMN resolution_options.d189 IS 'ResoOptionsPatch formula: =''logiqs raw data''!B79 (Health Insurance)';
COMMENT ON COLUMN resolution_options.d190 IS 'ResoOptionsPatch formula: =''logiqs raw data''!C80 (Health Out of Pocket)';
COMMENT ON COLUMN resolution_options.d194 IS 'ResoOptionsPatch formula: =''logiqs raw data''!B87 (Court Ordered Payments)';
COMMENT ON COLUMN resolution_options.d195 IS 'ResoOptionsPatch formula: =''logiqs raw data''!B88 (Child Care)';
COMMENT ON COLUMN resolution_options.d196 IS 'ResoOptionsPatch formula: =''logiqs raw data''!B90 (Term Life Insurance)';

-- Unfiled Return Classification (from NoAmendmentABC/Congrats macros)
CREATE TABLE IF NOT EXISTS unfiled_return_classification (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    classification TEXT NOT NULL, -- "Tax Prep 1099" or "Tax Prep W2"
    has_1099_keywords BOOLEAN DEFAULT FALSE,
    is_first_for_year BOOLEAN DEFAULT FALSE,
    service_labels JSONB, -- Array: ["COMPLIANCE", "1040 – W2", "RESO", "ABC", "NOTES"]
    service_values JSONB, -- Array: ["1", "1", "2", "2", "Info"] (mapped from L_MAP)
    extra_labels JSONB, -- G53: "Tax Planning (General Withholdings)", G54: "Federal Resolution (ABC)"
    extra_values JSONB, -- I53: 1, I54: 1
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_unfiled_return_classification_case_id ON unfiled_return_classification(case_id);
CREATE INDEX IF NOT EXISTS idx_unfiled_return_classification_tax_year_id ON unfiled_return_classification(tax_year_id);

COMMENT ON TABLE unfiled_return_classification IS 'Unfiled return classification from NoAmendmentABC/Congrats macros. Classifies unfiled returns as "Tax Prep 1099" or "Tax Prep W2" based on WI sheet 1099 keyword detection.';

-- Blurbs (from Blurb/Blurbs macros)
CREATE TABLE IF NOT EXISTS blurbs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    source_cell TEXT NOT NULL, -- U52, U53, or U150
    destination_range TEXT NOT NULL, -- J53:S57 or J53:S63
    content TEXT,
    values JSONB, -- Array of values for destination range (J:S columns)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_blurbs_case_id ON blurbs(case_id);

COMMENT ON TABLE blurbs IS 'Blurb data from Blurb/Blurbs macros. Copies values from U52/U53/U150 to J53:S57/J53:S63.';

-- Quick Set Values (from QS1-QS30 macros)
CREATE TABLE IF NOT EXISTS quick_set_values (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    row_number INTEGER NOT NULL CHECK (row_number BETWEEN 87 AND 116),
    source_cell TEXT NOT NULL, -- AC87-AC116
    destination_range TEXT NOT NULL, -- J87:U87 through J116:U116
    values JSONB NOT NULL, -- Array of 12 values for columns J-U
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, row_number)
);

CREATE INDEX IF NOT EXISTS idx_quick_set_values_case_id ON quick_set_values(case_id);
CREATE INDEX IF NOT EXISTS idx_quick_set_values_row_number ON quick_set_values(row_number);

COMMENT ON TABLE quick_set_values IS 'Quick Set values from QS1-QS30 macros. Copies values from AC87:AC116 to J87:U116.';

-- AUR Analysis (from AURcheck macro)
CREATE TABLE IF NOT EXISTS aur_analysis (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    tax_period TEXT NOT NULL, -- From Tax Investigation D9:D49
    filing_status TEXT, -- VLOOKUP from AT Raw Data column C
    return_filed TEXT, -- VLOOKUP from AT Raw Data column B
    account_balance DECIMAL(15, 2), -- VLOOKUP from AT Raw Data column G
    is_bold BOOLEAN DEFAULT FALSE, -- For hide/show logic (hideBoldRowsInD)
    row_number INTEGER, -- Original row number (9-49)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aur_analysis_case_id ON aur_analysis(case_id);
CREATE INDEX IF NOT EXISTS idx_aur_analysis_tax_year_id ON aur_analysis(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_aur_analysis_tax_period ON aur_analysis(tax_period);

COMMENT ON TABLE aur_analysis IS 'AUR Analysis data from AURcheck macro. Links tax periods from Tax Investigation to AUR sheet with VLOOKUP formulas for filing status, return filed status, and account balance.';

-- Duplicate Detections (from DupeCheck macro)
CREATE TABLE IF NOT EXISTS duplicate_detections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    sheet_name TEXT NOT NULL, -- WI Raw Data {YY}
    duplicate_count INTEGER NOT NULL DEFAULT 0,
    matching_values TEXT[] NOT NULL, -- Array of matching A-values
    first_location TEXT, -- Cell reference (e.g., "D5")
    first_location_row INTEGER, -- Row number for hyperlink
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_duplicate_detections_case_id ON duplicate_detections(case_id);
CREATE INDEX IF NOT EXISTS idx_duplicate_detections_sheet_name ON duplicate_detections(sheet_name);

COMMENT ON TABLE duplicate_detections IS 'Duplicate detection results from DupeCheck macro. Scans all WI Raw Data sheets for "duplicate(s) found" in column D and reports in columns E-H.';

-- ============================================================================
-- === ADD PROJECTED BALANCE TO TAX_YEARS (from ProjectedBalance macro) ===
-- ============================================================================

-- Already exists in tax_years table, but ensure it's documented
COMMENT ON COLUMN tax_years.projected_balance IS 'Projected balance from Tax Projection lookup (ProjectedBalance macro formula: =iferror(if(B9>0,vlookup(B9,''Tax Projection''!$A$43:$B$57,2,False)),""))';

-- ============================================================================
-- === BUSINESS RULE CONFIGURATION TABLES (from AI Glossary) ==================
-- ============================================================================

-- WI Type Rules (already exists, but ensure all fields are present)
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS line_item_for_ti TEXT;
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS resolution_income_asset TEXT;
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS form_433_line TEXT;
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS income_fields JSONB;
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS withholding_fields JSONB;
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS threshold_amount DECIMAL(15, 2);
ALTER TABLE wi_type_rules ADD COLUMN IF NOT EXISTS notes TEXT;

COMMENT ON COLUMN wi_type_rules.line_item_for_ti IS 'Which TI calculation uses this form (from AI Glossary - WI Types sheet)';
COMMENT ON COLUMN wi_type_rules.resolution_income_asset IS 'How this form affects resolution options: Income, Asset, Both (from AI Glossary)';
COMMENT ON COLUMN wi_type_rules.form_433_line IS 'Form 433-A line reference (from AI Glossary)';
COMMENT ON COLUMN wi_type_rules.income_fields IS 'Array of field names that contribute to income (from AI Glossary)';
COMMENT ON COLUMN wi_type_rules.withholding_fields IS 'Array of field names that contribute to withholding (from AI Glossary)';
COMMENT ON COLUMN wi_type_rules.threshold_amount IS 'Minimum amount threshold (e.g., 600 for 1099-K) (from AI Glossary)';

-- AT Transaction Rules (already exists, but ensure all fields are present)
ALTER TABLE at_transaction_rules ADD COLUMN IF NOT EXISTS good_code TEXT;
ALTER TABLE at_transaction_rules ADD COLUMN IF NOT EXISTS bad_code TEXT;
ALTER TABLE at_transaction_rules ADD COLUMN IF NOT EXISTS file_status_rules JSONB;

COMMENT ON COLUMN at_transaction_rules.good_code IS 'Transaction code that resolves this issue (from AI Glossary - LevyGarnishment sheet)';
COMMENT ON COLUMN at_transaction_rules.bad_code IS 'Transaction code that worsens this issue (from AI Glossary - LevyGarnishment sheet)';
COMMENT ON COLUMN at_transaction_rules.file_status_rules IS 'Rules for determining filed status: {"filed_if_text_contains": [...], "not_filed_if_text_contains": [...]} (from AI Glossary)';

-- CSED Calculation Rules (ensure it exists with all fields)
CREATE TABLE IF NOT EXISTS csed_calculation_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_category TEXT NOT NULL, -- base_csed, bankruptcy, oic_pending, penalty
    start_code TEXT NOT NULL, -- 150, 520, 480
    start_description TEXT,
    end_code TEXT, -- 521, 482, NULL
    end_description TEXT,
    standard_days INTEGER NOT NULL DEFAULT 3652, -- 3652 = 10 years
    additional_toll_days INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_csed_calculation_rules_start_code ON csed_calculation_rules(start_code);
CREATE INDEX IF NOT EXISTS idx_csed_calculation_rules_event_category ON csed_calculation_rules(event_category);

COMMENT ON TABLE csed_calculation_rules IS 'CSED calculation rules from AI Glossary - CSEDs sheet. Defines tolling event rules, start/end codes, and toll days.';

-- Status Definitions (ensure it exists with all fields)
CREATE TABLE IF NOT EXISTS status_definitions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    status_code TEXT UNIQUE NOT NULL, -- NEW, PROCESSING, READY, REVIEW, PENDING, COMPLETE, ON_HOLD, CLOSED
    description TEXT NOT NULL,
    next_actions JSONB NOT NULL, -- Array of suggested next actions
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_status_definitions_status_code ON status_definitions(status_code);

COMMENT ON TABLE status_definitions IS 'Status code definitions from AI Glossary - Column G Status sheet. Defines valid case statuses and next actions.';

-- ============================================================================
-- === TRIGGERS FOR UPDATED_AT ===============================================
-- ============================================================================

CREATE TRIGGER update_wi_transfer_data_updated_at BEFORE UPDATE ON wi_transfer_data
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_unfiled_return_classification_updated_at BEFORE UPDATE ON unfiled_return_classification
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_blurbs_updated_at BEFORE UPDATE ON blurbs
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_quick_set_values_updated_at BEFORE UPDATE ON quick_set_values
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_aur_analysis_updated_at BEFORE UPDATE ON aur_analysis
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_duplicate_detections_updated_at BEFORE UPDATE ON duplicate_detections
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_csed_calculation_rules_updated_at BEFORE UPDATE ON csed_calculation_rules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_status_definitions_updated_at BEFORE UPDATE ON status_definitions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- === SUMMARY ===============================================================
-- ============================================================================

-- This migration adds:
-- 1. 6 new macro-derived tables (wi_transfer_data, unfiled_return_classification, blurbs, quick_set_values, aur_analysis, duplicate_detections)
-- 2. 11 new columns to resolution_options (ResoOptionsPatch formula fields)
-- 3. Enhanced business rule tables with all AI Glossary fields
-- 4. Complete coverage of all macros.gs cell references and formulas
-- 5. Complete coverage of all AI Glossary configuration data

-- Total new tables: 6
-- Total new columns: 20+
-- Total indexes: 15+
-- Total triggers: 8

