-- Migration: Create TRT (Tax Return Transcript) table
-- TRT contains expenses, deductions, schedules from actual tax returns

CREATE TABLE IF NOT EXISTS trt_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    response_date DATE,
    form_number TEXT, -- e.g., "1040", "Schedule A", "Schedule C"
    tax_period_ending DATE,
    primary_ssn TEXT,
    spouse_ssn TEXT,
    type TEXT, -- "General", "Form", "Schedule"
    category TEXT, -- High-level category (Income, Expenses, Summary, etc.)
    sub_category TEXT, -- Detailed subcategory
    data TEXT, -- Field value or data
    numeric_value DECIMAL(15, 2), -- Parsed numeric value if data is a number
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_trt_records_case_id ON trt_records(case_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_tax_year_id ON trt_records(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_form_number ON trt_records(form_number);
CREATE INDEX IF NOT EXISTS idx_trt_records_category ON trt_records(category);
CREATE INDEX IF NOT EXISTS idx_trt_records_type ON trt_records(type);

-- Trigger for updated_at
CREATE TRIGGER update_trt_records_updated_at BEFORE UPDATE ON trt_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE trt_records IS 'Tax Return Transcript records - contains expenses, deductions, schedules from actual tax returns';
COMMENT ON COLUMN trt_records.form_number IS 'Form type (1040, Schedule A, Schedule C, etc.)';
COMMENT ON COLUMN trt_records.category IS 'High-level category (Income, Expenses, Summary, Cost of Goods Sold, Adjustments to Income, Tax and Credits, Other Taxes, Payments, Refund or Amount Owed)';
COMMENT ON COLUMN trt_records.sub_category IS 'Detailed subcategory within the main category';
COMMENT ON COLUMN trt_records.data IS 'Field value or data from the transcript';
COMMENT ON COLUMN trt_records.numeric_value IS 'Parsed numeric value if data field contains a number';

