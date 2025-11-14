-- Seed Data: Initial Configuration and Test Data
-- ============================================================================
-- This file contains comprehensive seed data for:
-- 1. Business rules (WI types, AT codes, CSED rules, Status definitions)
-- 2. Test cases with realistic data
-- ============================================================================

-- ============================================================================
-- === WI TYPE RULES (Income Document Types) ===================================
-- ============================================================================

INSERT INTO wi_type_rules (form_code, form_name, category, is_self_employment, include_in_projection, affects_resolution_options) VALUES
-- Employment Income (Non-SE)
('W-2', 'Wage and Tax Statement', 'Non-SE', false, true, false),
('W-2G', 'Gambling Winnings', 'Non-SE', false, true, false),
('W-2GU', 'Unemployment Compensation', 'Non-SE', false, true, false),

-- Self-Employment Income (SE)
('1099-NEC', 'Nonemployee Compensation', 'SE', true, true, true),
('1099-MISC', 'Miscellaneous Income', 'SE', true, true, true),
('1099-K', 'Payment Card and Third Party Network Transactions', 'SE', true, true, true),
('1099-INT', 'Interest Income', 'Non-SE', false, true, false),
('1099-DIV', 'Dividends', 'Non-SE', false, true, false),

-- Retirement and Investment (Non-SE)
('1099-R', 'Distributions From Pensions, Annuities, Retirement', 'Non-SE', false, true, false),
('1099-B', 'Proceeds From Broker Transactions', 'Neither', false, true, false),
('1099-SA', 'Distributions From HSA, Archer MSA, or Medicare', 'Neither', false, true, false),

-- Social Security
('SSA-1099', 'Social Security Benefit Statement', 'Non-SE', false, true, false),
('RRB-1099', 'Railroad Retirement Benefits', 'Non-SE', false, true, false),

-- Other Income
('1099-G', 'Certain Government Payments', 'Non-SE', false, true, false),
('1099-C', 'Cancellation of Debt', 'Neither', false, true, false),
('1099-A', 'Acquisition or Abandonment of Secured Property', 'Neither', false, true, false)
ON CONFLICT (form_code) DO UPDATE SET
    form_name = EXCLUDED.form_name,
    category = EXCLUDED.category,
    is_self_employment = EXCLUDED.is_self_employment,
    include_in_projection = EXCLUDED.include_in_projection,
    affects_resolution_options = EXCLUDED.affects_resolution_options;

-- ============================================================================
-- === AT TRANSACTION RULES (IRS Transaction Codes) ==========================
-- ============================================================================

INSERT INTO at_transaction_rules (code, meaning, transaction_type, affects_balance, affects_csed, indicates_collection_action, starts_csed, csed_toll_days) VALUES
-- Return Filed / Tax Assessment
('150', 'Return filed / Tax assessed', 'return_filed', true, false, false, true, 0),
('290', 'Additional tax assessed', 'tax_assessment', true, false, false, false, 0),
('291', 'Tax abatement / adjustment', 'tax_abatement', true, false, false, false, 0),
('300', 'Additional tax on amended return', 'tax_assessment', true, false, false, false, 0),

-- Payments
('610', 'Payment received', 'payment', true, false, false, false, 0),
('670', 'Payment applied from other year', 'payment', true, false, false, false, 0),
('680', 'Payment applied from other account', 'payment', true, false, false, false, 0),

-- Penalties
('196', 'Estimated tax penalty', 'penalty', true, false, false, false, 30),
('276', 'Delinquency penalty', 'penalty', true, false, false, false, 30),

-- Offer in Compromise
('480', 'Offer-in-Compromise pending', 'oic_pending', false, true, false, false, 30),
('481', 'Offer-in-Compromise rejected', 'oic_rejected', false, false, false, false, 0),
('482', 'Offer-in-Compromise accepted', 'oic_accepted', false, true, false, false, 0),
('483', 'Offer-in-Compromise withdrawn', 'oic_withdrawn', false, false, false, false, 0),

-- Bankruptcy
('520', 'Bankruptcy / Collection freeze', 'collection_freeze', false, true, false, false, 180),
('521', 'Bankruptcy freeze released', 'collection_unfreeze', false, false, false, false, 0),
('780', 'Account included in bankruptcy', 'bankruptcy', false, true, false, false, 180),

-- Collection Actions
('530', 'Currently Not Collectible', 'cnc', false, false, false, false, 0),
('971', 'Notice issued (levy/garnishment precursor)', 'levy_precursor', false, true, true, false, 0),
('972', 'Notice of levy', 'levy', false, true, true, false, 0),
('973', 'Notice of intent to levy', 'levy_intent', false, true, true, false, 0),

-- Appeals / CDP
('977', 'Appeal pending', 'appeal_pending', false, true, false, false, 0),

-- Lien
('602', 'Federal Tax Lien filed', 'lien', false, false, true, false, 0),
('603', 'Federal Tax Lien released', 'lien_released', false, false, false, false, 0)
ON CONFLICT (code) DO UPDATE SET
    meaning = EXCLUDED.meaning,
    transaction_type = EXCLUDED.transaction_type,
    affects_balance = EXCLUDED.affects_balance,
    affects_csed = EXCLUDED.affects_csed,
    indicates_collection_action = EXCLUDED.indicates_collection_action,
    starts_csed = EXCLUDED.starts_csed,
    csed_toll_days = EXCLUDED.csed_toll_days;

-- ============================================================================
-- === CSED CALCULATION RULES =================================================
-- ============================================================================

INSERT INTO csed_calculation_rules (event_category, start_code, end_code, standard_days, additional_toll_days) VALUES
-- Base CSED: 10 years from return filed
('base_csed', '150', NULL, 3652, 0),

-- Bankruptcy: 6 months (180 days) after release
('bankruptcy', '520', '521', 0, 180),

-- OIC: 30 days after acceptance
('oic_pending', '480', '482', 0, 30),
('oic_rejected', '480', '481', 0, 0),

-- CDP: Duration of appeal process
('cdp', '971', '977', 0, 0),

-- Penalties: Add 30 days
('penalty_196', '196', NULL, 3652, 30),
('penalty_276', '276', NULL, 3652, 30)
ON CONFLICT DO NOTHING;

-- ============================================================================
-- === STATUS DEFINITIONS =====================================================
-- ============================================================================

INSERT INTO status_definitions (status_code, description, next_actions) VALUES
('NEW', 'New case - not yet processed', ARRAY['Extract documents', 'Review case details']),
('PROCESSING', 'Case is being processed', ARRAY['Review documents', 'Calculate projections', 'Verify calculations']),
('READY', 'Case is ready for review', ARRAY['Review calculations', 'Generate recommendations', 'Prepare resolution options']),
('REVIEW', 'Case under review', ARRAY['Review resolution options', 'Client consultation', 'Finalize strategy']),
('PENDING', 'Waiting on client or IRS', ARRAY['Follow up with client', 'Check IRS status', 'Update case status']),
('COMPLETE', 'Case processing complete', ARRAY['Finalize case', 'Archive documents', 'Close case']),
('ON_HOLD', 'Case on hold', ARRAY['Review hold reason', 'Resume processing']),
('CLOSED', 'Case closed', ARRAY['Archive', 'Final review'])
ON CONFLICT (status_code) DO UPDATE SET
    description = EXCLUDED.description,
    next_actions = EXCLUDED.next_actions;

-- ============================================================================
-- === TEST DATA =============================================================
-- ============================================================================

-- Test Client 1: W2-only case (simple)
INSERT INTO clients (id, primary_taxpayer_ssn, primary_taxpayer_name) VALUES
('11111111-1111-1111-1111-111111111111', '123456789', 'John Doe')
ON CONFLICT (primary_taxpayer_ssn) DO NOTHING;

INSERT INTO cases (id, case_number, client_id, status_code) VALUES
('22222222-2222-2222-2222-222222222222', 'CASE-001', '11111111-1111-1111-1111-111111111111', 'READY')
ON CONFLICT (case_number) DO NOTHING;

INSERT INTO tax_years (id, case_id, year, filing_status, return_filed, return_filed_date) VALUES
('33333333-3333-3333-3333-333333333333', '22222222-2222-2222-2222-222222222222', 2023, 'Single', true, '2024-04-15'),
('44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 2022, 'Single', true, '2023-04-15')
ON CONFLICT (case_id, year) DO NOTHING;

INSERT INTO income_documents (tax_year_id, document_type, gross_amount, federal_withholding, calculated_category) VALUES
('33333333-3333-3333-3333-333333333333', 'W-2', 50000.00, 5000.00, 'Non-SE'),
('33333333-3333-3333-3333-333333333333', 'W-2', 30000.00, 3000.00, 'Non-SE'),
('44444444-4444-4444-4444-444444444444', 'W-2', 48000.00, 4800.00, 'Non-SE')
ON CONFLICT DO NOTHING;

INSERT INTO account_activity (tax_year_id, activity_date, irs_transaction_code, explanation, amount, affects_balance) VALUES
('33333333-3333-3333-3333-333333333333', '2024-04-15', '150', 'Return filed', 15000.00, true),
('33333333-3333-3333-3333-333333333333', '2024-05-01', '290', 'Additional tax assessed', 500.00, true)
ON CONFLICT DO NOTHING;

-- Test Client 2: 1099 case with multiple years (complex)
INSERT INTO clients (id, primary_taxpayer_ssn, primary_taxpayer_name) VALUES
('55555555-5555-5555-5555-555555555555', '987654321', 'Jane Smith')
ON CONFLICT (primary_taxpayer_ssn) DO NOTHING;

INSERT INTO cases (id, case_number, client_id, status_code) VALUES
('66666666-6666-6666-6666-666666666666', 'CASE-002', '55555555-5555-5555-5555-555555555555', 'PROCESSING')
ON CONFLICT (case_number) DO NOTHING;

INSERT INTO tax_years (id, case_id, year, filing_status, return_filed) VALUES
('77777777-7777-7777-7777-777777777777', '66666666-6666-6666-6666-666666666666', 2023, 'Single', false),
('88888888-8888-8888-8888-888888888888', '66666666-6666-6666-6666-666666666666', 2022, 'Single', false),
('99999999-9999-9999-9999-999999999999', '66666666-6666-6666-6666-666666666666', 2021, 'Single', true)
ON CONFLICT (case_id, year) DO NOTHING;

INSERT INTO income_documents (tax_year_id, document_type, gross_amount, federal_withholding, calculated_category, is_self_employment) VALUES
('77777777-7777-7777-7777-777777777777', '1099-NEC', 75000.00, 0.00, 'SE', true),
('77777777-7777-7777-7777-777777777777', '1099-K', 25000.00, 0.00, 'SE', true),
('88888888-8888-8888-8888-888888888888', '1099-MISC', 60000.00, 0.00, 'SE', true),
('88888888-8888-8888-8888-888888888888', 'W-2', 20000.00, 2000.00, 'Non-SE', false),
('99999999-9999-9999-9999-999999999999', '1099-NEC', 55000.00, 0.00, 'SE', true)
ON CONFLICT DO NOTHING;

INSERT INTO account_activity (tax_year_id, activity_date, irs_transaction_code, explanation, amount, affects_balance) VALUES
('99999999-9999-9999-9999-999999999999', '2022-04-15', '150', 'Return filed', 12000.00, true),
('99999999-9999-9999-9999-999999999999', '2022-05-15', '290', 'Additional tax assessed', 1500.00, true),
('99999999-9999-9999-9999-999999999999', '2023-01-15', '480', 'OIC pending', 0.00, false)
ON CONFLICT DO NOTHING;

-- Resolution Options test data
INSERT INTO resolution_options (case_id, total_tax_liability, disposable_income_monthly, asset_equity, filing_status, months_remaining_csed) VALUES
('22222222-2222-2222-2222-222222222222', 15500.00, 500.00, 0.00, 'Single', 120),
('66666666-6666-6666-6666-666666666666', 45000.00, 800.00, 5000.00, 'Single', 96)
ON CONFLICT (case_id) DO NOTHING;

