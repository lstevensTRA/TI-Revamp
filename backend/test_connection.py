#!/usr/bin/env python3
"""
Test script to verify Supabase connection and calculations
"""

import asyncio
import sys
import os
from decimal import Decimal

# Add parent directory to path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from app.database import get_supabase_client
from app.services.resolution_options import calculate_resolution_options
from app.services.calculations import (
    calculate_tax_projection,
    calculate_wi_summary,
    calculate_csed,
)

async def test_connection():
    """Test basic Supabase connection"""
    print("=" * 60)
    print("TEST 1: Supabase Connection")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Test query
        response = supabase.table('cases').select('id').limit(1).execute()
        print("✅ Supabase connection successful!")
        print(f"   Response: {len(response.data)} rows returned")
        return True
    except Exception as e:
        print(f"❌ Connection failed: {e}")
        return False

async def test_create_case():
    """Test creating a test case"""
    print("\n" + "=" * 60)
    print("TEST 2: Create Test Case")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Create test client
        client_data = {
            'primary_taxpayer_ssn': '999999999',
            'primary_taxpayer_name': 'Test Client',
        }
        
        client_response = supabase.table('clients').upsert(
            client_data,
            on_conflict='primary_taxpayer_ssn'
        ).execute()
        
        if not client_response.data:
            raise Exception("Failed to create client")
        
        client_id = client_response.data[0]['id']
        print(f"✅ Created test client: {client_id}")
        
        # Create test case
        case_data = {
            'case_number': 'TEST-CONNECTION-001',
            'client_id': client_id,
            'status_code': 'TESTING',
        }
        
        case_response = supabase.table('cases').upsert(
            case_data,
            on_conflict='case_number'
        ).execute()
        
        if not case_response.data:
            raise Exception("Failed to create case")
        
        case_id = case_response.data[0]['id']
        print(f"✅ Created test case: {case_id}")
        
        # Create tax year
        tax_year_data = {
            'case_id': case_id,
            'year': 2024,
            'filing_status': 'Single',
            'return_filed': True,
            'return_filed_date': '2024-04-15',
        }
        
        # Check if tax year exists first
        existing_tax_year = supabase.table('tax_years').select('id').eq('case_id', case_id).eq('year', 2024).execute()
        
        if existing_tax_year.data:
            tax_year_id = existing_tax_year.data[0]['id']
            # Update existing
            tax_year_response = supabase.table('tax_years').update(tax_year_data).eq('id', tax_year_id).execute()
        else:
            # Insert new
            tax_year_response = supabase.table('tax_years').insert(tax_year_data).execute()
        
        if not tax_year_response.data:
            raise Exception("Failed to create tax year")
        
        tax_year_id = tax_year_response.data[0]['id']
        print(f"✅ Created test tax year: {tax_year_id}")
        
        return case_id, tax_year_id
        
    except Exception as e:
        print(f"❌ Test failed: {e}")
        import traceback
        traceback.print_exc()
        return None, None

async def test_calculations(case_id, tax_year_id):
    """Test calculation functions"""
    print("\n" + "=" * 60)
    print("TEST 3: Test Calculations")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Test tax projection
        print("\n3a. Tax Projection Calculation:")
        try:
            projection = await calculate_tax_projection(supabase, case_id, 2024)
            print(f"   ✅ Tax Projection: {projection}")
        except Exception as e:
            print(f"   ⚠️  Tax Projection (may need data): {e}")
        
        # Test WI summary
        print("\n3b. WI Summary Calculation:")
        try:
            summary = await calculate_wi_summary(supabase, case_id, 2024)
            print(f"   ✅ WI Summary: {summary}")
        except Exception as e:
            print(f"   ⚠️  WI Summary (may need data): {e}")
        
        # Test CSED
        print("\n3c. CSED Calculation:")
        try:
            csed = await calculate_csed(supabase, tax_year_id)
            print(f"   ✅ CSED: {csed}")
        except Exception as e:
            print(f"   ⚠️  CSED (may need data): {e}")
        
        return True
        
    except Exception as e:
        print(f"❌ Calculations test failed: {e}")
        import traceback
        traceback.print_exc()
        return False

async def test_resolution_options(case_id):
    """Test Resolution Options calculator"""
    print("\n" + "=" * 60)
    print("TEST 4: Resolution Options Calculator")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Test with sample data
        result = await calculate_resolution_options(
            supabase,
            case_id,
            total_tax_liability=Decimal("50000"),
            disposable_income_monthly=Decimal("500"),
            asset_equity=Decimal("0"),
            filing_status="Single",
            months_remaining_csed=120,
        )
        
        print("\n4a. Installment Agreement:")
        ia = result['installment_agreement']
        print(f"   Eligible: {ia['eligible']}")
        print(f"   Monthly Payment: ${ia['monthly_payment']}")
        print(f"   Term: {ia['term_months']} months")
        
        print("\n4b. Offer in Compromise:")
        oic = result['offer_in_compromise']
        print(f"   Eligible: {oic['eligible']}")
        print(f"   Offer Amount: ${oic['offer_amount']}")
        print(f"   RCP: ${oic['rcp']}")
        print(f"   Savings: ${oic['savings']}")
        
        print("\n4c. Currently Not Collectible:")
        cnc = result['currently_not_collectible']
        print(f"   Eligible: {cnc['eligible']}")
        print(f"   Reason: {cnc['reason']}")
        
        print("\n✅ Resolution Options calculation successful!")
        return True
        
    except Exception as e:
        print(f"❌ Resolution Options test failed: {e}")
        import traceback
        traceback.print_exc()
        return False

async def test_business_rules():
    """Test that business rules are seeded"""
    print("\n" + "=" * 60)
    print("TEST 5: Business Rules Verification")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Check WI type rules
        wi_rules = supabase.table('wi_type_rules').select('form_code', count='exact').execute()
        print(f"\n5a. WI Type Rules:")
        print(f"   ✅ Found {wi_rules.count if hasattr(wi_rules, 'count') else len(wi_rules.data)} rules")
        
        # Check AT transaction rules
        at_rules = supabase.table('at_transaction_rules').select('code', count='exact').execute()
        print(f"\n5b. AT Transaction Rules:")
        print(f"   ✅ Found {at_rules.count if hasattr(at_rules, 'count') else len(at_rules.data)} rules")
        
        # Check CSED rules
        csed_rules = supabase.table('csed_calculation_rules').select('event_category', count='exact').execute()
        print(f"\n5c. CSED Calculation Rules:")
        print(f"   ✅ Found {csed_rules.count if hasattr(csed_rules, 'count') else len(csed_rules.data)} rules")
        
        # Check status definitions
        status_defs = supabase.table('status_definitions').select('status_code', count='exact').execute()
        print(f"\n5d. Status Definitions:")
        print(f"   ✅ Found {status_defs.count if hasattr(status_defs, 'count') else len(status_defs.data)} definitions")
        
        # Verify specific rules exist
        w2_rule = supabase.table('wi_type_rules').select('*').eq('form_code', 'W-2').execute()
        code150_rule = supabase.table('at_transaction_rules').select('*').eq('code', '150').execute()
        
        if w2_rule.data:
            print(f"\n   ✅ W-2 rule found: {w2_rule.data[0]['form_name']}")
        if code150_rule.data:
            print(f"   ✅ Code 150 rule found: {code150_rule.data[0]['meaning']}")
        
        return True
        
    except Exception as e:
        print(f"❌ Business rules test failed: {e}")
        import traceback
        traceback.print_exc()
        return False

async def test_seed_data():
    """Test that seed data is present"""
    print("\n" + "=" * 60)
    print("TEST 6: Seed Data Verification")
    print("=" * 60)
    
    try:
        supabase = get_supabase_client()
        
        # Check test cases from seed.sql
        test_cases = supabase.table('cases').select('case_number').in_('case_number', ['CASE-001', 'CASE-002']).execute()
        print(f"\n6a. Test Cases:")
        print(f"   ✅ Found {len(test_cases.data)} test cases")
        for case in test_cases.data:
            print(f"      - {case['case_number']}")
        
        # Check clients
        clients = supabase.table('clients').select('primary_taxpayer_name', count='exact').execute()
        print(f"\n6b. Clients:")
        print(f"   ✅ Found {clients.count if hasattr(clients, 'count') else len(clients.data)} clients")
        
        # Check tax years
        tax_years = supabase.table('tax_years').select('year', count='exact').execute()
        print(f"\n6c. Tax Years:")
        print(f"   ✅ Found {tax_years.count if hasattr(tax_years, 'count') else len(tax_years.data)} tax years")
        
        # Check income documents
        income_docs = supabase.table('income_documents').select('document_type', count='exact').execute()
        print(f"\n6d. Income Documents:")
        print(f"   ✅ Found {income_docs.count if hasattr(income_docs, 'count') else len(income_docs.data)} documents")
        
        # Check account activity
        account_activity = supabase.table('account_activity').select('irs_transaction_code', count='exact').execute()
        print(f"\n6e. Account Activity:")
        print(f"   ✅ Found {account_activity.count if hasattr(account_activity, 'count') else len(account_activity.data)} transactions")
        
        return True
        
    except Exception as e:
        print(f"❌ Seed data test failed: {e}")
        import traceback
        traceback.print_exc()
        return False

async def main():
    """Run all tests"""
    print("\n" + "🚀 " * 30)
    print("TAX PROCESSING SYSTEM - CONNECTION TEST")
    print("🚀 " * 30 + "\n")
    
    # Test 1: Connection
    if not await test_connection():
        print("\n❌ Cannot proceed - connection failed")
        print("\n💡 Make sure:")
        print("   1. Supabase is configured (check .env file)")
        print("   2. Migrations have been run: ./run_migrations_and_seed.sh")
        return
    
    # Test 5: Business Rules (check seed data first)
    await test_business_rules()
    
    # Test 6: Seed Data
    await test_seed_data()
    
    # Test 2: Create case
    case_id, tax_year_id = await test_create_case()
    if not case_id:
        print("\n❌ Cannot proceed - failed to create test case")
        return
    
    # Test 3: Calculations
    await test_calculations(case_id, tax_year_id)
    
    # Test 4: Resolution Options
    await test_resolution_options(case_id)
    
    print("\n" + "=" * 60)
    print("✅ ALL TESTS COMPLETE")
    print("=" * 60)
    print(f"\nTest case created: TEST-CONNECTION-001")
    print("You can now test the frontend with this case ID!")
    print("\n💡 Next steps:")
    print("   1. Start backend: cd backend && uvicorn main:app --reload --port 8000")
    print("   2. Start frontend: cd frontend && npm start")
    print("   3. Test end-to-end: python backend/case_processing_test.py CASE-001")

if __name__ == "__main__":
    asyncio.run(main())

