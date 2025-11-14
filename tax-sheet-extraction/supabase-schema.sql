-- ============================================================================
-- Supabase Schema for Tax Sheet Processing System
-- Based on data-structures.md - EXACT field names and types preserved
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- CORE TABLES - From data-structures.md
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Sheet Data Table
-- From data-structures.md line 10-31: SheetData dataclass
-- ----------------------------------------------------------------------------
CREATE TABLE sheet_data (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    ti_rep TEXT, -- Optional[str] from SheetData line 21
    tax_liability TEXT, -- Optional[str] from SheetData line 22
    total_assigned_fees TEXT, -- Optional[str] from SheetData line 23
    upsale_pricing_agent_name TEXT, -- Optional[str] from SheetData line 24
    upsale_complete_date TEXT, -- Optional[str] from SheetData line 25
    complexity_score TEXT, -- Optional[str] from SheetData line 26
    assigned_so_name TEXT, -- Optional[str] from SheetData line 27
    so2_name TEXT, -- Optional[str] from SheetData line 28
    has_tasks BOOLEAN DEFAULT FALSE, -- bool from SheetData line 30
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Services Rows (from SheetData.services_rows: List[Tuple[str, str, bool]])
-- Separate table because it's a list of tuples
CREATE TABLE sheet_data_services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sheet_data_id UUID NOT NULL REFERENCES sheet_data(id) ON DELETE CASCADE,
    left_value TEXT NOT NULL, -- First element of tuple
    right_value TEXT NOT NULL, -- Second element of tuple
    selected BOOLEAN NOT NULL, -- Third element of tuple (bool)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_sheet_data FOREIGN KEY (sheet_data_id) REFERENCES sheet_data(id) ON DELETE CASCADE
);

-- ----------------------------------------------------------------------------
-- AT Records Table
-- From data-structures.md line 107-126: AT Record structure
-- ----------------------------------------------------------------------------
CREATE TABLE at_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    tax_year TEXT, -- str from line 114
    owner TEXT CHECK (owner IN ('E', 'P')), -- "E" (E-filed) or "P" (Paper) from line 115
    source_file TEXT, -- str from line 116
    filing_status TEXT, -- str from line 117
    adjusted_gross_income DECIMAL(15, 2), -- float from line 118
    taxable_income DECIMAL(15, 2), -- float from line 119
    tax_per_return DECIMAL(15, 2), -- float from line 120
    account_balance DECIMAL(15, 2), -- float from line 121
    accrued_interest DECIMAL(15, 2), -- float from line 122
    accrued_penalty DECIMAL(15, 2), -- float from line 123
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AT Transactions (from AT Record.transactions: List[Dict])
-- Separate table because it's a list
CREATE TABLE at_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    at_record_id UUID NOT NULL REFERENCES at_records(id) ON DELETE CASCADE,
    code TEXT, -- Code from transaction dict
    explanation TEXT, -- Explanation from transaction dict
    date TEXT, -- Date from transaction dict
    data TEXT, -- Data (amount) from transaction dict
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_at_record FOREIGN KEY (at_record_id) REFERENCES at_records(id) ON DELETE CASCADE
);

-- ----------------------------------------------------------------------------
-- WI Forms Table
-- From data-structures.md line 130-156: WI Form structure
-- ----------------------------------------------------------------------------
CREATE TABLE wi_forms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    year TEXT, -- "Year": str from line 137
    form_type TEXT, -- "Form": str from line 138 (e.g., "W-2", "1099-B")
    category TEXT, -- "Category": str from line 139 ("SE", "Non-SE", "Other")
    -- Issuer fields (flattened from nested object line 140-143)
    issuer_id TEXT, -- "Issuer.ID": str from line 141
    issuer_name TEXT, -- "Issuer.Name": str from line 142
    issuer_address TEXT, -- "Issuer.Address": str from line 143
    -- Recipient fields (flattened from nested object line 145-148)
    recipient_id TEXT, -- "Recipient.ID": str from line 146
    recipient_name TEXT, -- "Recipient.Name": str from line 147
    recipient_address TEXT, -- "Recipient.Address": str from line 148
    -- Calculated/Additional fields
    fields JSONB, -- "Fields": Dict[str, Any] from line 150 (stored as JSONB)
    income DECIMAL(15, 2), -- "Income": float from line 151 (calculated)
    withholding DECIMAL(15, 2), -- "Withholding": float from line 152 (calculated)
    filing_status TEXT, -- "filing_status": str from line 153
    combined_income DECIMAL(15, 2), -- "combined_income": float from line 154
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- TRT Records Table
-- From data-structures.md line 160-177: TRT Record structure
-- ----------------------------------------------------------------------------
CREATE TABLE trt_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    response_date TEXT, -- "Response Date": str from line 167
    form_number TEXT, -- "Form Number": str from line 168
    tax_period_ending TEXT, -- "Tax Period Ending": str from line 169
    primary_ssn TEXT, -- "Primary SSN": str from line 170
    spouse_ssn TEXT, -- "Spouse SSN": str from line 171
    type TEXT, -- "Type": str from line 172 ("General", "Form", "Schedule")
    category TEXT, -- "Category": str from line 173
    sub_category TEXT, -- "Sub Category": str from line 174
    data TEXT, -- "Data": str from line 175
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- Tax Projection Rows Table
-- From data-structures.md line 181-197: Tax Projection Row structure
-- ----------------------------------------------------------------------------
CREATE TABLE tax_projection_rows (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    tax_period TEXT, -- "Tax Period": str from line 188
    tp_income DECIMAL(15, 2), -- "TP Income": float from line 189
    tp_withholding DECIMAL(15, 2), -- "TP Withholding": float from line 190
    spouse_income DECIMAL(15, 2), -- "Spouse Income": float from line 191
    spouse_withholding DECIMAL(15, 2), -- "Spouse Withholding": float from line 192
    combined_income DECIMAL(15, 2), -- "Combined Income": float from line 193
    combined_withholding DECIMAL(15, 2), -- "Combined Withholding": float from line 194
    projected_tax DECIMAL(15, 2), -- "Projected Tax": float from line 195
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- ANALYSIS TABLES - From Response Models
-- ============================================================================

-- ----------------------------------------------------------------------------
-- WI Analysis Summary Table
-- From data-structures.md line 37-63: WIAnalysisResponse structure
-- ----------------------------------------------------------------------------
CREATE TABLE wi_analysis_summary (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL,
    total_years INTEGER, -- from summary.total_years line 47
    total_forms INTEGER, -- from summary.total_forms line 48
    years_analyzed TEXT[], -- from years_analyzed line 45 (array of years)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- WI Year Summary (from summary.by_year structure line 49-59)
CREATE TABLE wi_year_summary (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    wi_analysis_id UUID NOT NULL REFERENCES wi_analysis_summary(id) ON DELETE CASCADE,
    year TEXT NOT NULL,
    total_income DECIMAL(15, 2), -- from by_year[year].total_income line 51
    estimated_agi DECIMAL(15, 2), -- from by_year[year].estimated_agi line 52
    number_of_forms INTEGER, -- from by_year[year].number_of_forms line 53
    se_income DECIMAL(15, 2), -- from by_year[year].se_income line 54
    se_withholding DECIMAL(15, 2), -- from by_year[year].se_withholding line 55
    nonse_income DECIMAL(15, 2), -- from by_year[year].nonse_income line 56
    nonse_withholding DECIMAL(15, 2), -- from by_year[year].nonse_withholding line 57
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_wi_analysis FOREIGN KEY (wi_analysis_id) REFERENCES wi_analysis_summary(id) ON DELETE CASCADE,
    UNIQUE(wi_analysis_id, year)
);

-- ============================================================================
-- LOGIQS INTEGRATION TABLES
-- From data-structures.md line 201-239: Logiqs Integration Structures
-- ============================================================================

-- ----------------------------------------------------------------------------
-- UpdateCase Payload Table
-- From data-structures.md line 203-224: UpdateCase Payload structure
-- ----------------------------------------------------------------------------
CREATE TABLE logiqs_updatecase (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id INTEGER NOT NULL, -- "CaseID": int from line 208
    service_id INTEGER, -- "ServiceID": int from line 209
    service_id1 INTEGER, -- "ServiceID1": int from line 210 (optional)
    service_id2 INTEGER, -- "ServiceID2": int from line 211 (optional)
    service_id3 INTEGER, -- ServiceID3 (optional)
    service_id4 INTEGER, -- ServiceID4 (optional)
    service_id5 INTEGER, -- ServiceID5 (optional)
    service_id6 INTEGER, -- ServiceID6 (optional, up to 6 from line 212)
    -- UDF fields from line 213-221
    udf13 TEXT, -- "udf13": str - TI Rep from line 215
    udf28 TEXT, -- "udf28": str - Upsale Complete Date from line 216
    udf29 TEXT, -- "udf29": str - Tax Liability from line 217
    udf53 INTEGER, -- "udf53": int - Assigned SO from line 218
    udf73 INTEGER, -- "udf73": int - Upsale Pricing Agent from line 219
    udf91 INTEGER, -- "udf91": int - Complexity Score from line 220
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- Task Payload Table
-- From data-structures.md line 226-239: Task Payload structure
-- ----------------------------------------------------------------------------
CREATE TABLE logiqs_tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id INTEGER NOT NULL, -- "CaseID": int from line 231
    subject TEXT, -- "Subject": str from line 232
    task_type INTEGER, -- "TaskType": int from line 233
    due_date TIMESTAMP WITH TIME ZONE, -- "DueDate": str ISO format from line 234
    reminder TIMESTAMP WITH TIME ZONE, -- "Reminder": str ISO format from line 235
    comments TEXT, -- "Comments": str from line 237
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Task User Assignments (from "UserID": List[int] from line 236)
CREATE TABLE logiqs_task_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES logiqs_tasks(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL, -- User ID from List[int]
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT fk_task FOREIGN KEY (task_id) REFERENCES logiqs_tasks(id) ON DELETE CASCADE
);

-- ============================================================================
-- HEADER CONFIGURATION TABLES
-- From data-structures.md line 243-297: Sheet Header Structures
-- ============================================================================

-- ----------------------------------------------------------------------------
-- AT Headers Configuration
-- From data-structures.md line 245-259: AT Headers array
-- ----------------------------------------------------------------------------
CREATE TABLE at_headers_config (
    id SERIAL PRIMARY KEY,
    position INTEGER NOT NULL, -- Position in array (0-indexed)
    header_name TEXT NOT NULL, -- Exact header name from array
    maps_to_field TEXT, -- Corresponding database field name
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(position, header_name)
);

INSERT INTO at_headers_config (position, header_name, maps_to_field) VALUES
(0, 'Response Date', 'response_date'),
(1, 'Form', 'form_number'),
(2, 'Period', 'tax_period'),
(3, 'Primary', 'primary_ssn'),
(4, 'Secondary', 'secondary_ssn'),
(5, 'Code', 'code'),
(6, 'Explanation', 'explanation'),
(7, 'Date', 'transaction_date'),
(8, 'Data', 'data_amount');

-- ----------------------------------------------------------------------------
-- WI Headers Configuration
-- From data-structures.md line 261-281: WI Headers array
-- ----------------------------------------------------------------------------
CREATE TABLE wi_headers_config (
    id SERIAL PRIMARY KEY,
    position INTEGER NOT NULL,
    header_name TEXT NOT NULL,
    maps_to_field TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(position, header_name)
);

INSERT INTO wi_headers_config (position, header_name, maps_to_field) VALUES
(0, 'Period', 'period'),
(1, 'ID', 'form_id'),
(2, 'Request Date', 'request_date'),
(3, 'Response Date', 'response_date'),
(4, 'Tracking Number', 'tracking_number'),
(5, 'Form Type', 'form_type'),
(6, 'Issuer ID', 'issuer_id'),
(7, 'Issuer Detail', 'issuer_detail'),
(8, 'Issuer Info', 'issuer_info'),
(9, 'Recipient ID', 'recipient_id'),
(10, 'Recipient Detail', 'recipient_detail'),
(11, 'Recipient Info', 'recipient_info'),
(12, 'Code', 'code'),
(13, 'Description', 'description'),
(14, 'Amount', 'amount');

-- ----------------------------------------------------------------------------
-- TRT Headers Configuration
-- From data-structures.md line 283-297: TRT Headers array
-- ----------------------------------------------------------------------------
CREATE TABLE trt_headers_config (
    id SERIAL PRIMARY KEY,
    position INTEGER NOT NULL,
    header_name TEXT NOT NULL,
    maps_to_field TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(position, header_name)
);

INSERT INTO trt_headers_config (position, header_name, maps_to_field) VALUES
(0, 'Response Date', 'response_date'),
(1, 'Form Number', 'form_number'),
(2, 'Tax Period Ending', 'tax_period_ending'),
(3, 'Primary SSN', 'primary_ssn'),
(4, 'Spouse SSN', 'spouse_ssn'),
(5, 'Type', 'type'),
(6, 'Category', 'category'),
(7, 'Sub Category', 'sub_category'),
(8, 'Data', 'data');

-- ============================================================================
-- CASE MANAGEMENT TABLES
-- ============================================================================

-- Cases table (referenced by case_id in many tables)
CREATE TABLE cases (
    id TEXT PRIMARY KEY, -- case_id as TEXT (matches existing format)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

-- Case ID indexes
CREATE INDEX idx_sheet_data_case_id ON sheet_data(case_id);
CREATE INDEX idx_at_records_case_id ON at_records(case_id);
CREATE INDEX idx_wi_forms_case_id ON wi_forms(case_id);
CREATE INDEX idx_trt_records_case_id ON trt_records(case_id);
CREATE INDEX idx_tax_projection_case_id ON tax_projection_rows(case_id);
CREATE INDEX idx_wi_analysis_case_id ON wi_analysis_summary(case_id);

-- Foreign key indexes
CREATE INDEX idx_at_transactions_at_record_id ON at_transactions(at_record_id);
CREATE INDEX idx_sheet_data_services_sheet_data_id ON sheet_data_services(sheet_data_id);
CREATE INDEX idx_wi_year_summary_wi_analysis_id ON wi_year_summary(wi_analysis_id);
CREATE INDEX idx_logiqs_task_users_task_id ON logiqs_task_users(task_id);

-- Tax year indexes
CREATE INDEX idx_at_records_tax_year ON at_records(tax_year);
CREATE INDEX idx_wi_forms_year ON wi_forms(year);
CREATE INDEX idx_trt_records_tax_period_ending ON trt_records(tax_period_ending);

-- ============================================================================
-- UPDATED_AT TRIGGERS
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Apply triggers to tables with updated_at
CREATE TRIGGER update_sheet_data_updated_at BEFORE UPDATE ON sheet_data
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_at_records_updated_at BEFORE UPDATE ON at_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_wi_forms_updated_at BEFORE UPDATE ON wi_forms
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_trt_records_updated_at BEFORE UPDATE ON trt_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tax_projection_updated_at BEFORE UPDATE ON tax_projection_rows
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_logiqs_updatecase_updated_at BEFORE UPDATE ON logiqs_updatecase
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_logiqs_tasks_updated_at BEFORE UPDATE ON logiqs_tasks
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) - Basic Setup
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE sheet_data ENABLE ROW LEVEL SECURITY;
ALTER TABLE sheet_data_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE at_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE at_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE wi_forms ENABLE ROW LEVEL SECURITY;
ALTER TABLE trt_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_projection_rows ENABLE ROW LEVEL SECURITY;
ALTER TABLE wi_analysis_summary ENABLE ROW LEVEL SECURITY;
ALTER TABLE wi_year_summary ENABLE ROW LEVEL SECURITY;
ALTER TABLE logiqs_updatecase ENABLE ROW LEVEL SECURITY;
ALTER TABLE logiqs_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE logiqs_task_users ENABLE ROW LEVEL SECURITY;

-- Note: RLS policies should be configured based on your authentication requirements
-- Example policy (adjust as needed):
-- CREATE POLICY "Users can view their own case data" ON sheet_data
--     FOR SELECT USING (auth.uid()::text = case_id);

-- ============================================================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================================================

COMMENT ON TABLE sheet_data IS 'From data-structures.md line 10-31: SheetData dataclass';
COMMENT ON TABLE at_records IS 'From data-structures.md line 107-126: AT Record structure';
COMMENT ON TABLE wi_forms IS 'From data-structures.md line 130-156: WI Form structure';
COMMENT ON TABLE trt_records IS 'From data-structures.md line 160-177: TRT Record structure';
COMMENT ON TABLE tax_projection_rows IS 'From data-structures.md line 181-197: Tax Projection Row structure';
COMMENT ON TABLE logiqs_updatecase IS 'From data-structures.md line 203-224: UpdateCase Payload structure';
COMMENT ON TABLE logiqs_tasks IS 'From data-structures.md line 226-239: Task Payload structure';

