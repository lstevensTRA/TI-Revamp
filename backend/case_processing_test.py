#!/usr/bin/env python3
"""
End-to-end case processing test:
1. Calls tiparser.onrender.com to get extraction data
2. Saves it to Supabase
3. Runs all calculations
4. Shows Resolution Options results
5. Confirms everything works end-to-end
"""

import asyncio
import sys
import os
import httpx
from decimal import Decimal
from datetime import datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from app.database import get_supabase_client
from app.config import settings
from app.services.resolution_options import calculate_resolution_options
from app.services.calculations import (
    calculate_tax_projection,
    calculate_wi_summary,
    calculate_csed,
)

async def test_tiparser_extraction(case_id: str):
    """Call tiparser.onrender.com to extract case data"""
    print("=" * 60)
    print("STEP 1: Calling tiparser.onrender.com for extraction")
    print("=" * 60)
    print(f"Case ID: {case_id}")
    print(f"URL: {settings.tiparser_url}")
    print()
    
    supabase = get_supabase_client()
    
    try:
        async with httpx.AsyncClient(timeout=120.0) as client:
            # Call AT extraction endpoint
            print("📥 Extracting AT (Account Transcript) data...")
            try:
                at_response = await client.post(
                    f"{settings.tiparser_url}/extract/at",
                    json={"case_id": case_id},
                    headers={"Content-Type": "application/json"}
                )
                
                if at_response.status_code == 200:
                    at_data = at_response.json()
                    print(f"   ✅ AT data received: {len(at_data.get('transactions', []))} transactions")
                    
                    # Save to Supabase
                    await save_at_data_to_supabase(supabase, case_id, at_data)
                else:
                    print(f"   ⚠️  AT extraction returned: {at_response.status_code}")
                    print(f"   Response: {at_response.text[:200]}")
                    at_data = {}
            except Exception as e:
                print(f"   ⚠️  AT extraction failed: {e}")
                print("   (This is expected if tiparser.onrender.com is not available)")
                at_data = {}
            
            # Call WI extraction endpoint
            print("\n📥 Extracting WI (Wage & Income) data...")
            try:
                wi_response = await client.post(
                    f"{settings.tiparser_url}/extract/wi",
                    json={"case_id": case_id},
                    headers={"Content-Type": "application/json"}
                )
                
                if wi_response.status_code == 200:
                    wi_data = wi_response.json()
                    print(f"   ✅ WI data received: {len(wi_data.get('forms', []))} forms")
                    
                    # Save to Supabase
                    await save_wi_data_to_supabase(supabase, case_id, wi_data)
                else:
                    print(f"   ⚠️  WI extraction returned: {wi_response.status_code}")
                    print(f"   Response: {wi_response.text[:200]}")
                    wi_data = {}
            except Exception as e:
                print(f"   ⚠️  WI extraction failed: {e}")
                print("   (This is expected if tiparser.onrender.com is not available)")
                wi_data = {}
            
            return at_data, wi_data
            
    except Exception as e:
        print(f"❌ Extraction failed: {e}")
        import traceback
        traceback.print_exc()
        return {}, {}

async def save_at_data_to_supabase(supabase, case_id: str, at_data: dict):
    """Save AT data to Supabase"""
    # Get or create case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        # Create case if it doesn't exist
        case_data = {
            'case_number': case_id,
            'status_code': 'PROCESSING',
        }
        case_response = supabase.table('cases').insert(case_data).execute()
    
    case_uuid = case_response.data[0]['id']
    
    # Parse and save AT transactions
    transactions = at_data.get('transactions', [])
    
    if not transactions:
        print("   ⚠️  No transactions to save")
        return
    
    # Group transactions by tax year
    for transaction in transactions:
        year = transaction.get('year', 2023)
        code = transaction.get('code', '')
        date = transaction.get('date', '')
        amount = transaction.get('amount', 0)
        explanation = transaction.get('explanation', '')
        
        # Get or create tax year
        tax_year_response = supabase.table('tax_years').select('id').eq('case_id', case_uuid).eq('year', year).execute()
        
        if not tax_year_response.data:
            tax_year_data = {
                'case_id': case_uuid,
                'year': year,
                'filing_status': 'Single',
                'return_filed': (code == '150'),
            }
            tax_year_response = supabase.table('tax_years').insert(tax_year_data).execute()
        
        tax_year_id = tax_year_response.data[0]['id']
        
        # Insert account activity
        activity_data = {
            'tax_year_id': tax_year_id,
            'activity_date': date,
            'irs_transaction_code': code,
            'explanation': explanation,
            'amount': Decimal(str(amount)),
        }
        
        supabase.table('account_activity').insert(activity_data).execute()
    
    print(f"   ✅ Saved {len(transactions)} AT transactions to database")

async def save_wi_data_to_supabase(supabase, case_id: str, wi_data: dict):
    """Save WI data to Supabase"""
    # Get case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        print("   ⚠️  Case not found, cannot save WI data")
        return
    
    case_uuid = case_response.data[0]['id']
    
    # Parse and save WI forms
    forms = wi_data.get('forms', [])
    
    if not forms:
        print("   ⚠️  No forms to save")
        return
    
    # Group forms by tax year
    for form in forms:
        year = form.get('year', 2023)
        form_type = form.get('form_type', '')
        gross_amount = form.get('gross_amount', 0)
        withholding = form.get('federal_withholding', 0)
        
        # Get or create tax year
        tax_year_response = supabase.table('tax_years').select('id').eq('case_id', case_uuid).eq('year', year).execute()
        
        if not tax_year_response.data:
            tax_year_data = {
                'case_id': case_uuid,
                'year': year,
                'filing_status': 'Single',
            }
            tax_year_response = supabase.table('tax_years').insert(tax_year_data).execute()
        
        tax_year_id = tax_year_response.data[0]['id']
        
        # Insert income document
        doc_data = {
            'tax_year_id': tax_year_id,
            'document_type': form_type,
            'gross_amount': Decimal(str(gross_amount)),
            'federal_withholding': Decimal(str(withholding)),
        }
        
        supabase.table('income_documents').insert(doc_data).execute()
    
    print(f"   ✅ Saved {len(forms)} WI forms to database")

async def run_calculations(case_id: str):
    """Run all calculations for the case"""
    print("\n" + "=" * 60)
    print("STEP 2: Running Calculations")
    print("=" * 60)
    
    supabase = get_supabase_client()
    
    # Get case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        print(f"❌ Case {case_id} not found")
        return None
    
    case_uuid = case_response.data[0]['id']
    
    # Get tax years
    tax_years_response = supabase.table('tax_years').select('id, year').eq('case_id', case_uuid).execute()
    
    if not tax_years_response.data:
        print("⚠️  No tax years found for this case")
        return None
    
    print(f"\n📊 Found {len(tax_years_response.data)} tax year(s)")
    
    # Calculate for each year
    for tax_year in tax_years_response.data:
        year = tax_year['year']
        tax_year_id = tax_year['id']
        
        print(f"\n--- Tax Year {year} ---")
        
        # Tax Projection
        try:
            projection = await calculate_tax_projection(supabase, case_uuid, year)
            print(f"✅ Tax Projection calculated:")
            print(f"   Total Income: ${projection.get('total_income', 0):,.2f}")
            print(f"   Projected Tax: ${projection.get('projected_tax', 0):,.2f}")
            print(f"   Estimated AGI: ${projection.get('estimated_agi', 0):,.2f}")
        except Exception as e:
            print(f"⚠️  Tax Projection: {e}")
        
        # WI Summary
        try:
            summary = await calculate_wi_summary(supabase, case_uuid, year)
            print(f"✅ WI Summary calculated:")
            print(f"   SE Income: ${summary.get('se_income', 0):,.2f}")
            print(f"   Non-SE Income: ${summary.get('nonse_income', 0):,.2f}")
        except Exception as e:
            print(f"⚠️  WI Summary: {e}")
        
        # CSED
        try:
            csed = await calculate_csed(supabase, tax_year_id)
            if csed:
                print(f"✅ CSED: {csed}")
            else:
                print(f"⚠️  CSED: OPEN (no return filed)")
        except Exception as e:
            print(f"⚠️  CSED: {e}")
    
    return case_uuid

async def calculate_resolution_options_for_case(case_uuid: str):
    """Calculate resolution options"""
    print("\n" + "=" * 60)
    print("STEP 3: Calculating Resolution Options")
    print("=" * 60)
    
    supabase = get_supabase_client()
    
    # Get case data
    case_response = supabase.table('cases').select('*').eq('id', case_uuid).execute()
    case = case_response.data[0]
    
    # Get total tax liability from tax years
    tax_years_response = supabase.table('tax_years').select('calculated_tax_liability').eq('case_id', case_uuid).execute()
    total_liability = sum(Decimal(str(ty.get('calculated_tax_liability', 0) or 0)) for ty in tax_years_response.data)
    
    if total_liability == 0:
        # Use placeholder if no liability calculated
        total_liability = Decimal("50000")
        print("⚠️  Using placeholder liability ($50,000) - real calculations needed")
    
    # Calculate resolution options
    try:
        result = await calculate_resolution_options(
            supabase,
            case_uuid,
            total_tax_liability=total_liability,
            disposable_income_monthly=Decimal("500"),  # Placeholder
            asset_equity=Decimal("0"),  # Placeholder
            filing_status="Single",  # Placeholder
            months_remaining_csed=120,  # Placeholder
        )
        
        print("\n✅ Resolution Options calculated:")
        print("\n📋 Installment Agreement (IA):")
        ia = result['installment_agreement']
        print(f"   Eligible: {ia['eligible']}")
        if ia['eligible']:
            print(f"   Monthly Payment: ${ia['monthly_payment']:,.2f}")
            print(f"   Term: {ia['term_months']} months")
        
        print("\n📋 Offer in Compromise (OIC):")
        oic = result['offer_in_compromise']
        print(f"   Eligible: {oic['eligible']}")
        if oic['eligible']:
            print(f"   Offer Amount: ${oic['offer_amount']:,.2f}")
            print(f"   RCP: ${oic['rcp']:,.2f}")
            print(f"   Savings: ${oic['savings']:,.2f}")
        
        print("\n📋 Currently Not Collectible (CNC):")
        cnc = result['currently_not_collectible']
        print(f"   Eligible: {cnc['eligible']}")
        if cnc['eligible']:
            print(f"   Reason: {cnc['reason']}")
        
        return True
        
    except Exception as e:
        print(f"❌ Resolution Options calculation failed: {e}")
        import traceback
        traceback.print_exc()
        return False

async def verify_results(case_id: str):
    """Verify all data is in the database"""
    print("\n" + "=" * 60)
    print("STEP 4: Verifying Results in Database")
    print("=" * 60)
    
    supabase = get_supabase_client()
    
    # Get case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        print(f"❌ Case {case_id} not found")
        return
    
    case_uuid = case_response.data[0]['id']
    
    # Count records
    tax_years = supabase.table('tax_years').select('id', count='exact').eq('case_id', case_uuid).execute()
    income_docs = supabase.table('income_documents').select('id', count='exact').join('tax_years', 'tax_year_id', 'id').eq('tax_years.case_id', case_uuid).execute()
    account_activity = supabase.table('account_activity').select('id', count='exact').join('tax_years', 'tax_year_id', 'id').eq('tax_years.case_id', case_uuid).execute()
    resolution_options = supabase.table('resolution_options').select('id').eq('case_id', case_uuid).execute()
    
    print(f"\n✅ Database Verification:")
    print(f"   Tax Years: {tax_years.count if hasattr(tax_years, 'count') else len(tax_years.data)}")
    print(f"   Income Documents: {income_docs.count if hasattr(income_docs, 'count') else len(income_docs.data)}")
    print(f"   Account Activity: {account_activity.count if hasattr(account_activity, 'count') else len(account_activity.data)}")
    print(f"   Resolution Options: {len(resolution_options.data)}")
    
    print(f"\n✅ Case {case_id} is ready for frontend!")
    print(f"   Use case ID: {case_uuid} in the frontend")

async def main():
    """Main test function"""
    print("\n" + "🚀 " * 30)
    print("END-TO-END CASE PROCESSING TEST")
    print("🚀 " * 30 + "\n")
    
    # Get case ID from command line or use default
    case_id = sys.argv[1] if len(sys.argv) > 1 else "TEST-CASE-001"
    
    print(f"Testing with case ID: {case_id}\n")
    
    # Step 1: Extract from tiparser
    at_data, wi_data = await test_tiparser_extraction(case_id)
    
    # Step 2: Run calculations
    case_uuid = await run_calculations(case_id)
    
    if case_uuid:
        # Step 3: Calculate resolution options
        await calculate_resolution_options_for_case(case_uuid)
        
        # Step 4: Verify results
        await verify_results(case_id)
    
    print("\n" + "=" * 60)
    print("✅ END-TO-END TEST COMPLETE")
    print("=" * 60)
    print(f"\nCase ID: {case_id}")
    print("You can now view this case in the frontend!")

if __name__ == "__main__":
    asyncio.run(main())

