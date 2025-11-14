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

-- Enable pg_trgm extension for fuzzy search (must be before indexes)
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Full text search indexes (for case search)
CREATE INDEX IF NOT EXISTS idx_cases_case_number_trgm ON cases USING gin(case_number gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_clients_ssn_trgm ON clients USING gin(primary_taxpayer_ssn gin_trgm_ops);

