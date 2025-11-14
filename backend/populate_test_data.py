#!/usr/bin/env python3
"""
Populate Supabase with complete test data for case 54820
This creates realistic data so the UI has something to display immediately
"""

import sys
import os
from datetime import datetime, date
from decimal import Decimal
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from app.database import get_supabase_client

def populate_test_case():
    """Create complete test case with all data"""
    
    supabase = get_supabase_client()
    case_id = "54820"
    
    print("=" * 60)
    print("POPULATING TEST DATA FOR CASE 54820")
    print("=" * 60)
    
    # Step 1: Get or create case
    print("\n1. Creating/updating case...")
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if case_response.data:
        case_uuid = case_response.data[0]['id']
        print(f"   ✅ Case exists: {case_uuid}")
    else:
        # Create case
        case_data = {
            'case_number': case_id,
            'status_code': 'READY',
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }
        result = supabase.table('cases').insert(case_data).execute()
        case_uuid = result.data[0]['id']
        print(f"   ✅ Case created: {case_uuid}")
    
    # Update case status to READY
    supabase.table('cases').update({
        'status_code': 'READY',
        'updated_at': datetime.utcnow().isoformat()
    }).eq('id', case_uuid).execute()
    
    # Step 2: Create or get client
    print("\n2. Creating/updating client...")
    # Check if case already has a client
    case_data = supabase.table('cases').select('client_id').eq('id', case_uuid).execute()
    client_id = case_data.data[0].get('client_id') if case_data.data else None
    
    if client_id:
        # Verify client exists
        client_check = supabase.table('clients').select('id').eq('id', client_id).execute()
        if client_check.data:
            print(f"   ✅ Client exists: {client_id}")
        else:
            client_id = None
    
    if not client_id:
        # Create new client
        client_data = {
            'primary_taxpayer_ssn': '123-45-6789',
            'primary_taxpayer_name': 'John Doe',
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }
        result = supabase.table('clients').insert(client_data).execute()
        client_id = result.data[0]['id']
        
        # Link case to client
        supabase.table('cases').update({
            'client_id': client_id,
            'updated_at': datetime.utcnow().isoformat()
        }).eq('id', case_uuid).execute()
        
        print(f"   ✅ Client created and linked: {client_id}")
    
    # Step 3: Create tax years
    print("\n3. Creating tax years...")
    tax_years_data = []
    years = [2021, 2022, 2023]
    
    for year in years:
        # Check if tax year exists
        ty_response = supabase.table('tax_years').select('id').eq('case_id', case_uuid).eq('year', year).execute()
        
        if ty_response.data:
            tax_year_id = ty_response.data[0]['id']
            print(f"   ✅ Tax year {year} exists: {tax_year_id}")
        else:
            tax_year_data = {
                'case_id': case_uuid,
                'year': year,
                'filing_status': 'Single',
                'return_filed': True,
                'calculated_agi': float(75000 + (year - 2021) * 5000),
                'calculated_tax_liability': float(12000 + (year - 2021) * 2000),
                'calculated_account_balance': float(-15000 - (year - 2021) * 5000),
                'created_at': datetime.utcnow().isoformat(),
                'updated_at': datetime.utcnow().isoformat()
            }
            result = supabase.table('tax_years').insert(tax_year_data).execute()
            tax_year_id = result.data[0]['id']
            print(f"   ✅ Tax year {year} created: {tax_year_id}")
        
        tax_years_data.append({
            'id': tax_year_id,
            'year': year
        })
    
    # Step 4: Create AT transactions (Account Activity)
    print("\n4. Creating AT transactions...")
    at_transactions = [
        # 2021 transactions
        {'year': 2021, 'code': '150', 'desc': 'Tax Return Filed', 'amount': 12000.00, 'date': '2021-04-15'},
        {'year': 2021, 'code': '971', 'desc': 'Notice Issued', 'amount': 0.00, 'date': '2021-05-01'},
        {'year': 2021, 'code': '290', 'desc': 'Additional Tax Assessed', 'amount': 2000.00, 'date': '2021-06-15'},
        {'year': 2021, 'code': '670', 'desc': 'Payment Applied', 'amount': -500.00, 'date': '2021-07-01'},
        {'year': 2021, 'code': '180', 'desc': 'Interest Charged', 'amount': 300.00, 'date': '2021-08-01'},
        
        # 2022 transactions
        {'year': 2022, 'code': '150', 'desc': 'Tax Return Filed', 'amount': 14000.00, 'date': '2022-04-15'},
        {'year': 2022, 'code': '971', 'desc': 'Notice Issued', 'amount': 0.00, 'date': '2022-05-01'},
        {'year': 2022, 'code': '290', 'desc': 'Additional Tax Assessed', 'amount': 2500.00, 'date': '2022-06-15'},
        {'year': 2022, 'code': '670', 'desc': 'Payment Applied', 'amount': -1000.00, 'date': '2022-07-01'},
        {'year': 2022, 'code': '180', 'desc': 'Interest Charged', 'amount': 400.00, 'date': '2022-08-01'},
        
        # 2023 transactions
        {'year': 2023, 'code': '150', 'desc': 'Tax Return Filed', 'amount': 16000.00, 'date': '2023-04-15'},
        {'year': 2023, 'code': '971', 'desc': 'Notice Issued', 'amount': 0.00, 'date': '2023-05-01'},
        {'year': 2023, 'code': '290', 'desc': 'Additional Tax Assessed', 'amount': 3000.00, 'date': '2023-06-15'},
        {'year': 2023, 'code': '670', 'desc': 'Payment Applied', 'amount': -1500.00, 'date': '2023-07-01'},
        {'year': 2023, 'code': '180', 'desc': 'Interest Charged', 'amount': 500.00, 'date': '2023-08-01'},
    ]
    
    at_count = 0
    for tx in at_transactions:
        tax_year_id = next(ty['id'] for ty in tax_years_data if ty['year'] == tx['year'])
        
        at_data = {
            'tax_year_id': tax_year_id,
            'activity_date': tx['date'],
            'irs_transaction_code': tx['code'],
            'explanation': tx['desc'],
            'amount': float(tx['amount']),
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }
        
        supabase.table('account_activity').insert(at_data).execute()
        at_count += 1
    
    print(f"   ✅ Created {at_count} AT transactions")
    
    # Step 5: Create WI documents (Income Documents)
    print("\n5. Creating WI documents...")
    wi_documents = [
        # 2021 documents
        {'year': 2021, 'type': 'W-2', 'gross': 75000.00, 'withholding': 8000.00},
        {'year': 2021, 'type': '1099-INT', 'gross': 500.00, 'withholding': 0.00},
        {'year': 2021, 'type': '1099-DIV', 'gross': 1000.00, 'withholding': 150.00},
        
        # 2022 documents
        {'year': 2022, 'type': 'W-2', 'gross': 80000.00, 'withholding': 9000.00},
        {'year': 2022, 'type': '1099-INT', 'gross': 600.00, 'withholding': 0.00},
        {'year': 2022, 'type': '1099-DIV', 'gross': 1200.00, 'withholding': 180.00},
        
        # 2023 documents
        {'year': 2023, 'type': 'W-2', 'gross': 85000.00, 'withholding': 10000.00},
        {'year': 2023, 'type': '1099-INT', 'gross': 700.00, 'withholding': 0.00},
        {'year': 2023, 'type': '1099-DIV', 'gross': 1500.00, 'withholding': 225.00},
    ]
    
    wi_count = 0
    for doc in wi_documents:
        tax_year_id = next(ty['id'] for ty in tax_years_data if ty['year'] == doc['year'])
        
        wi_data = {
            'tax_year_id': tax_year_id,
            'document_type': doc['type'],
            'gross_amount': float(doc['gross']),
            'federal_withholding': float(doc['withholding']),
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }
        
        supabase.table('income_documents').insert(wi_data).execute()
        wi_count += 1
    
    print(f"   ✅ Created {wi_count} WI documents")
    
    # Step 6: Create tax projections
    print("\n6. Creating tax projections...")
    for ty in tax_years_data:
        tax_period = f"{ty['year']}-12-31"
        # Check if projection exists
        proj_response = supabase.table('tax_projections').select('id').eq('case_id', case_uuid).eq('tax_period', tax_period).execute()
        
        if not proj_response.data:
            proj_data = {
                'case_id': case_uuid,
                'tax_period': tax_period,
                'tp_income': float(75000 + (ty['year'] - 2021) * 5000),
                'tp_withholding': float(8000 + (ty['year'] - 2021) * 1000),
                'spouse_income': 0.00,
                'spouse_withholding': 0.00,
                'created_at': datetime.utcnow().isoformat(),
                'updated_at': datetime.utcnow().isoformat()
            }
            supabase.table('tax_projections').insert(proj_data).execute()
            print(f"   ✅ Created projection for {ty['year']}")
    
    # Step 7: Create Resolution Options
    print("\n7. Creating Resolution Options...")
    # Get total tax liability across all years
    total_liability = sum(12000 + (ty['year'] - 2021) * 2000 for ty in tax_years_data)
    
    ro_response = supabase.table('resolution_options').select('id').eq('case_id', case_uuid).execute()
    
    if not ro_response.data:
        ro_data = {
            'case_id': case_uuid,
            'total_tax_liability': float(total_liability),
            'disposable_income_monthly': 500.00,
            'asset_equity': 5000.00,
            'filing_status': 'Single',
            'months_remaining_csed': 120,
            'ia_eligible': True,
            'ia_monthly_payment': 500.00,
            'ia_term_months': 72,
            'oic_eligible': False,
            'oic_offer_amount': 0.00,
            'oic_rcp': 0.00,
            'oic_savings': 0.00,
            'cnc_eligible': False,
            'cnc_reason': None,
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }
        supabase.table('resolution_options').insert(ro_data).execute()
        print(f"   ✅ Created Resolution Options")
    
    print("\n" + "=" * 60)
    print("✅ TEST DATA POPULATION COMPLETE!")
    print("=" * 60)
    print(f"\nCase: {case_id}")
    print(f"Tax Years: {len(tax_years_data)}")
    print(f"AT Transactions: {at_count}")
    print(f"WI Documents: {wi_count}")
    print(f"\nRefresh the frontend to see the data!")

if __name__ == "__main__":
    try:
        populate_test_case()
    except Exception as e:
        import traceback
        print(f"\n❌ ERROR: {e}")
        print(traceback.format_exc())
        sys.exit(1)

