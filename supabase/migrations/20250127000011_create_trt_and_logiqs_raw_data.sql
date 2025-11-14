-- Migration: Create TRT Records and Logiqs Raw Data tables
-- TRT: Tax Return Transcript data (expenses, deductions, schedules from PDFs)
-- Logiqs Raw Data: Pre-aggregated data from tiparser endpoint (separate from TRT)

-- ============================================================================
-- === TRT RECORDS TABLE =====================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS trt_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    
    -- TRT Record fields (from tiparser /analysis/trt/{case_id} response)
    response_date DATE,
    form_number TEXT, -- e.g., "1040", "Schedule A", "Schedule C", "Schedule E"
    tax_period_ending DATE,
    primary_ssn TEXT,
    spouse_ssn TEXT,
    type TEXT, -- "General", "Form", "Schedule"
    category TEXT, -- High-level: "Income", "Expenses", "Summary", "Cost of Goods Sold", "Adjustments to Income", "Tax and Credits", "Other Taxes", "Payments", "Refund or Amount Owed"
    sub_category TEXT, -- Detailed subcategory within category
    data TEXT, -- Field value or data (raw text)
    numeric_value DECIMAL(15, 2), -- Parsed numeric value if data is a number
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes for TRT records
CREATE INDEX IF NOT EXISTS idx_trt_records_case_id ON trt_records(case_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_tax_year_id ON trt_records(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_form_number ON trt_records(form_number);
CREATE INDEX IF NOT EXISTS idx_trt_records_category ON trt_records(category);
CREATE INDEX IF NOT EXISTS idx_trt_records_type ON trt_records(type);
CREATE INDEX IF NOT EXISTS idx_trt_records_case_year ON trt_records(case_id, tax_year_id);

-- Trigger for TRT records
CREATE TRIGGER update_trt_records_updated_at BEFORE UPDATE ON trt_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE trt_records IS 'Tax Return Transcript records - contains expenses, deductions, schedules from actual tax returns (PDFs)';
COMMENT ON COLUMN trt_records.form_number IS 'Form type (1040, Schedule A, Schedule C, Schedule E, etc.)';
COMMENT ON COLUMN trt_records.category IS 'High-level category (Income, Expenses, Summary, Cost of Goods Sold, Adjustments to Income, Tax and Credits, Other Taxes, Payments, Refund or Amount Owed)';
COMMENT ON COLUMN trt_records.sub_category IS 'Detailed subcategory within the main category';
COMMENT ON COLUMN trt_records.data IS 'Field value or data from the transcript';
COMMENT ON COLUMN trt_records.numeric_value IS 'Parsed numeric value if data field contains a number';

-- ============================================================================
-- === LOGIQS RAW DATA TABLE =================================================
-- ============================================================================

-- Option 1: Column-based table (if cell references are fixed)
-- This matches the exact cell references used in macros.gs ResoOptionsPatch
CREATE TABLE IF NOT EXISTS logiqs_raw_data (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Cell references from macros.gs (Logiqs Raw Data tab cells)
    -- These match the cell references used in ResoOptionsPatch macro:
    -- D184: ='Logiqs Raw Data'!c61
    c61 TEXT,
    -- D185: ='logiqs raw data'!C76
    c76 TEXT,
    -- D190: ='logiqs raw data'!c80
    c80 TEXT,
    -- D189: ='logiqs raw data'!B79
    b79 TEXT,
    -- D194: ='logiqs raw data'!b87
    b87 TEXT,
    -- D195: ='logiqs raw data'!b88
    b88 TEXT,
    -- D196: ='logiqs raw data'!b90
    b90 TEXT,
    -- E188: ='logiqs raw data'!AL4
    al4 TEXT,
    -- D187: ='logiqs raw data'!AL5
    al5 TEXT,
    -- D186: =SUM('logiqs raw data'!AL7:AL8)
    al7 DECIMAL(15, 2),
    al8 DECIMAL(15, 2),
    -- E186: =SUM('logiqs raw data'!AK7:AK8)
    ak7 DECIMAL(15, 2),
    ak8 DECIMAL(15, 2),
    
    -- Store full response as JSONB for flexibility (in case there are more fields)
    raw_response JSONB,
    
    -- Metadata
    extracted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- One record per case (upsert on case_id)
    UNIQUE(case_id)
);

-- Indexes for Logiqs Raw Data
CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_case_id ON logiqs_raw_data(case_id);

-- Trigger for Logiqs Raw Data
CREATE TRIGGER update_logiqs_raw_data_updated_at BEFORE UPDATE ON logiqs_raw_data
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE logiqs_raw_data IS 'Pre-aggregated Logiqs Raw Data from tiparser endpoint - separate from TRT transcript data';
COMMENT ON COLUMN logiqs_raw_data.raw_response IS 'Full JSON response from tiparser endpoint for reference';

-- ============================================================================
-- === ALTERNATIVE: KEY-VALUE STORAGE (if cell references are dynamic) =======
-- ============================================================================

-- Uncomment if tiparser returns dynamic cell references
-- This allows storing any cell reference, not just the fixed ones above

/*
CREATE TABLE IF NOT EXISTS logiqs_raw_data_cells (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    cell_reference TEXT NOT NULL, -- e.g., "C61", "AL7", "B79"
    cell_value TEXT, -- Raw value as string
    numeric_value DECIMAL(15, 2), -- Parsed numeric if applicable
    data_type TEXT, -- "text", "number", "formula", etc.
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, cell_reference)
);

CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_cells_case_id ON logiqs_raw_data_cells(case_id);
CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_cells_cell_ref ON logiqs_raw_data_cells(cell_reference);

CREATE TRIGGER update_logiqs_raw_data_cells_updated_at BEFORE UPDATE ON logiqs_raw_data_cells
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
*/


