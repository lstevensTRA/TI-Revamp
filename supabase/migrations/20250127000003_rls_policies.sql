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

