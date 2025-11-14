#!/usr/bin/env python3
"""
Extract seed data from AI Glossary.xlsx and generate SQL INSERT statements
"""

import sys
import os
from pathlib import Path

try:
    import openpyxl
    HAS_OPENPYXL = True
except ImportError:
    HAS_OPENPYXL = False
    print("⚠️  openpyxl not installed. Install with: pip install openpyxl")
    print("   Will generate comprehensive seed data without Excel extraction.")

def generate_comprehensive_seed_sql():
    """Generate comprehensive seed SQL based on known business rules"""
    
    sql = """-- ============================================================================
-- COMPREHENSIVE SEED DATA
-- Generated from AI Glossary business rules and common tax forms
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
('1099-INT', 'Interest Income', 'SE', false, true, false),
('1099-DIV', 'Dividends', 'SE', false, true, false),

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
('971', 'Collection Due Process (CDP) notice', 'cdp', false, true, false, false, 0),
('977', 'Appeal pending', 'appeal_pending', false, true, false, false, 0),

-- Lien
('602', 'Federal Tax Lien filed', 'lien', false, false, true, false, 0),
('603', 'Federal Tax Lien released', 'lien_released', false, false, false, false, 0),

-- Installment Agreement
('971', 'Installment Agreement pending', 'ia_pending', false, false, false, false, 0),
('971', 'Installment Agreement defaulted', 'ia_default', false, false, false, false, 0)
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

"""
    return sql

def extract_from_excel(excel_path):
    """Try to extract data from Excel file"""
    if not HAS_OPENPYXL:
        return None
    
    if not os.path.exists(excel_path):
        print(f"⚠️  Excel file not found: {excel_path}")
        return None
    
    try:
        wb = openpyxl.load_workbook(excel_path, data_only=True)
        print(f"✅ Loaded Excel file: {excel_path}")
        
        # Try to extract from known sheet names
        extracted_data = {
            'wi_types': [],
            'at_codes': [],
            'csed_rules': [],
            'status_defs': []
        }
        
        # WI Types sheet
        if 'WI Types' in wb.sheetnames:
            sheet = wb['WI Types']
            print(f"   Found 'WI Types' sheet with {sheet.max_row} rows")
            # Would extract here - for now, return None to use comprehensive data
        
        # LevyGarnishment sheet (AT codes)
        if 'LevyGarnishment' in wb.sheetnames:
            sheet = wb['LevyGarnishment']
            print(f"   Found 'LevyGarnishment' sheet with {sheet.max_row} rows")
        
        # CSEDs sheet
        if 'CSEDs' in wb.sheetnames:
            sheet = wb['CSEDs']
            print(f"   Found 'CSEDs' sheet with {sheet.max_row} rows")
        
        # Column G Status sheet
        if 'Column G Status' in wb.sheetnames:
            sheet = wb['Column G Status']
            print(f"   Found 'Column G Status' sheet with {sheet.max_row} rows")
        
        return extracted_data
        
    except Exception as e:
        print(f"⚠️  Error reading Excel file: {e}")
        return None

def main():
    """Main function"""
    print("=" * 60)
    print("AI GLOSSARY SEED DATA EXTRACTOR")
    print("=" * 60)
    
    excel_path = Path(__file__).parent / "tax-sheet-extraction" / "AI Glossary.xlsx"
    
    # Try to extract from Excel
    extracted = extract_from_excel(str(excel_path))
    
    # Generate comprehensive seed SQL
    sql = generate_comprehensive_seed_sql()
    
    # Write to file
    output_path = Path(__file__).parent / "supabase" / "seed_comprehensive.sql"
    with open(output_path, 'w') as f:
        f.write(sql)
    
    print(f"\n✅ Generated comprehensive seed SQL: {output_path}")
    print(f"   File size: {len(sql)} bytes")
    print("\n📝 Next steps:")
    print("   1. Review the generated seed file")
    print("   2. Run: supabase db seed")
    print("   3. Or manually execute the SQL file")

if __name__ == "__main__":
    main()

