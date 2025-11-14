"""
Mapping Validator
Compares tiparser response data to database records to find missing fields
"""

from typing import Dict, Any, List, Set
from supabase import Client
import httpx
from app.config import settings


async def validate_mapping(
    supabase: Client,
    case_id: str,
    tiparser_url: str = None
) -> Dict[str, Any]:
    """
    Validate that all fields from tiparser are mapped to database
    
    Compares:
    1. tiparser /analysis/at/{case_id} response → tax_years + account_activity
    2. tiparser /analysis/wi/{case_id} response → income_documents
    
    Returns:
    - Missing fields in database
    - Fields present in tiparser but not in DB
    - Fields in DB but not in tiparser
    - Mapping errors
    """
    if not tiparser_url:
        tiparser_url = settings.tiparser_url
    
    validation_results = {
        "case_id": case_id,
        "at_validation": {},
        "wi_validation": {},
        "errors": [],
        "warnings": [],
    }
    
    # Get case UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    if not case_response.data:
        case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
    if not case_response.data:
        validation_results["errors"].append(f"Case {case_id} not found in database")
        return validation_results
    
    case_uuid = case_response.data[0]["id"]
    
    # Fetch tiparser data
    async with httpx.AsyncClient(timeout=30.0) as client:
        # Get AT data from tiparser
        try:
            at_response = await client.get(
                f"{tiparser_url}/analysis/at/{case_id}",
                headers={"x-api-key": settings.tiparser_api_key} if settings.tiparser_api_key else {}
            )
            at_data = at_response.json() if at_response.status_code == 200 else {}
        except Exception as e:
            at_data = {}
            validation_results["errors"].append(f"Could not fetch AT data from tiparser: {e}")
        
        # Get WI data from tiparser
        try:
            wi_response = await client.get(
                f"{tiparser_url}/analysis/wi/{case_id}",
                headers={"x-api-key": settings.tiparser_api_key} if settings.tiparser_api_key else {}
            )
            wi_data = wi_response.json() if wi_response.status_code == 200 else {}
        except Exception as e:
            wi_data = {}
            validation_results["errors"].append(f"Could not fetch WI data from tiparser: {e}")
    
    # Validate AT mapping
    if at_data:
        validation_results["at_validation"] = await validate_at_mapping(
            supabase, case_uuid, at_data
        )
    
    # Validate WI mapping
    if wi_data:
        validation_results["wi_validation"] = await validate_wi_mapping(
            supabase, case_uuid, wi_data
        )
    
    return validation_results


async def validate_at_mapping(
    supabase: Client,
    case_uuid: str,
    at_data: dict
) -> Dict[str, Any]:
    """Validate AT data mapping"""
    records = at_data.get('records', []) or at_data.get('at_records', []) or at_data.get('data', [])
    
    # Get database records
    tax_years_response = supabase.table("tax_years").select("*").eq("case_id", case_uuid).execute()
    db_tax_years = {ty["year"]: ty for ty in tax_years_response.data}
    
    # Expected AT record fields (from data-structures.md)
    expected_at_fields = {
        'tax_year', 'owner', 'source_file', 'filing_status',
        'adjusted_gross_income', 'taxable_income', 'tax_per_return',
        'account_balance', 'accrued_interest', 'accrued_penalty',
        'return_filed', 'return_filed_date'
    }
    
    missing_fields = []
    missing_records = []
    field_comparisons = []
    
    for record in records:
        year = record.get('tax_year') or record.get('year') or record.get('taxYear')
        if isinstance(year, str):
            year = int(year) if year.isdigit() else None
        
        if not year:
            continue
        
        db_record = db_tax_years.get(year)
        
        if not db_record:
            missing_records.append({
                "year": year,
                "tiparser_has": list(record.keys()),
                "reason": "Tax year not found in database"
            })
            continue
        
        # Compare fields
        record_missing = []
        for field in expected_at_fields:
            tiparser_value = None
            db_value = None
            
            # Map field names
            if field == 'tax_year':
                tiparser_value = year
                db_value = db_record.get('year')
            elif field == 'owner':
                tiparser_value = record.get('owner') or record.get('Owner')
                db_value = db_record.get('owner')
            elif field == 'source_file':
                tiparser_value = record.get('source_file') or record.get('sourceFile')
                db_value = db_record.get('source_file')
            elif field == 'filing_status':
                tiparser_value = record.get('filing_status')
                db_value = db_record.get('filing_status')
            elif field == 'adjusted_gross_income':
                tiparser_value = record.get('adjusted_gross_income') or record.get('adjustedGrossIncome')
                db_value = db_record.get('calculated_agi')
            elif field == 'taxable_income':
                tiparser_value = record.get('taxable_income')
                db_value = db_record.get('taxable_income')
            elif field == 'tax_per_return':
                tiparser_value = record.get('tax_per_return')
                db_value = db_record.get('tax_per_return')
            elif field == 'account_balance':
                tiparser_value = record.get('account_balance') or record.get('accountBalance')
                db_value = db_record.get('calculated_account_balance')
            elif field == 'accrued_interest':
                tiparser_value = record.get('accrued_interest')
                db_value = db_record.get('accrued_interest')
            elif field == 'accrued_penalty':
                tiparser_value = record.get('accrued_penalty')
                db_value = db_record.get('accrued_penalty')
            elif field == 'return_filed':
                tiparser_value = record.get('return_filed') or record.get('returnFiled')
                db_value = db_record.get('return_filed')
            elif field == 'return_filed_date':
                tiparser_value = record.get('return_filed_date')
                db_value = db_record.get('return_filed_date')
            
            # Check if missing
            if tiparser_value is not None and tiparser_value != "" and db_value is None:
                record_missing.append({
                    "field": field,
                    "tiparser_value": tiparser_value,
                    "db_value": None,
                    "year": year
                })
        
        if record_missing:
            field_comparisons.append({
                "year": year,
                "missing_fields": record_missing
            })
    
    # Check transactions
    missing_transactions = []
    for record in records:
        year = record.get('tax_year') or record.get('year')
        if isinstance(year, str):
            year = int(year) if year.isdigit() else None
        
        if not year or year not in db_tax_years:
            continue
        
        db_tax_year = db_tax_years[year]
        transactions = record.get('transactions', []) or record.get('data', [])
        
        # Get DB transactions
        db_transactions = supabase.table("account_activity").select("*").eq(
            "tax_year_id", db_tax_year["id"]
        ).execute()
        
        if len(transactions) != len(db_transactions.data):
            missing_transactions.append({
                "year": year,
                "tiparser_count": len(transactions),
                "db_count": len(db_transactions.data),
                "missing": len(transactions) - len(db_transactions.data)
            })
    
    return {
        "total_records_tiparser": len(records),
        "total_records_db": len(db_tax_years),
        "missing_records": missing_records,
        "missing_fields": field_comparisons,
        "missing_transactions": missing_transactions,
        "summary": {
            "records_missing": len(missing_records),
            "fields_missing": sum(len(f["missing_fields"]) for f in field_comparisons),
            "transactions_missing": sum(t["missing"] for t in missing_transactions)
        }
    }


async def validate_wi_mapping(
    supabase: Client,
    case_uuid: str,
    wi_data: dict
) -> Dict[str, Any]:
    """Validate WI data mapping"""
    forms = wi_data.get('forms', []) or wi_data.get('data', [])
    
    # Get database records
    tax_years_response = supabase.table("tax_years").select("id, year").eq("case_id", case_uuid).execute()
    tax_year_map = {ty["year"]: ty["id"] for ty in tax_years_response.data}
    
    # Expected WI form fields
    expected_wi_fields = {
        'Year', 'Form', 'Category', 'Income', 'Withholding',
        'Issuer', 'Recipient', 'Fields', 'combined_income', 'filing_status'
    }
    
    missing_fields = []
    missing_forms = []
    
    for form in forms:
        year_str = form.get('Year') or form.get('year') or form.get('tax_year') or '2023'
        year = int(year_str) if isinstance(year_str, str) and year_str.isdigit() else (int(year_str) if isinstance(year_str, int) else 2023)
        
        tax_year_id = tax_year_map.get(year)
        if not tax_year_id:
            missing_forms.append({
                "year": year,
                "form_type": form.get('Form') or form.get('form_type'),
                "reason": "Tax year not found in database"
            })
            continue
        
        # Get DB form
        form_type = form.get('Form') or form.get('form_type') or form.get('document_type')
        db_forms = supabase.table("income_documents").select("*").eq(
            "tax_year_id", tax_year_id
        ).eq("document_type", form_type).execute()
        
        if not db_forms.data:
            missing_forms.append({
                "year": year,
                "form_type": form_type,
                "reason": "Form not found in database",
                "tiparser_has": list(form.keys())
            })
            continue
        
        db_form = db_forms.data[0]
        
        # Compare fields
        form_missing = []
        
        # Check issuer fields
        issuer = form.get('Issuer', {})
        if issuer:
            if (issuer.get('ID') or issuer.get('id')) and not db_form.get('issuer_id'):
                form_missing.append({"field": "issuer_id", "tiparser_value": issuer.get('ID'), "db_value": None})
            if (issuer.get('Name') or issuer.get('name')) and not db_form.get('issuer_name'):
                form_missing.append({"field": "issuer_name", "tiparser_value": issuer.get('Name'), "db_value": None})
            if (issuer.get('Address') or issuer.get('address')) and not db_form.get('issuer_address'):
                form_missing.append({"field": "issuer_address", "tiparser_value": issuer.get('Address'), "db_value": None})
        
        # Check recipient fields
        recipient = form.get('Recipient', {})
        if recipient:
            if (recipient.get('ID') or recipient.get('id')) and not db_form.get('recipient_id'):
                form_missing.append({"field": "recipient_id", "tiparser_value": recipient.get('ID'), "db_value": None})
            if (recipient.get('Name') or recipient.get('name')) and not db_form.get('recipient_name'):
                form_missing.append({"field": "recipient_name", "tiparser_value": recipient.get('Name'), "db_value": None})
            if (recipient.get('Address') or recipient.get('address')) and not db_form.get('recipient_address'):
                form_missing.append({"field": "recipient_address", "tiparser_value": recipient.get('Address'), "db_value": None})
        
        # Check other fields
        if form.get('combined_income') and not db_form.get('combined_income'):
            form_missing.append({"field": "combined_income", "tiparser_value": form.get('combined_income'), "db_value": None})
        
        if form_missing:
            missing_fields.append({
                "year": year,
                "form_type": form_type,
                "missing_fields": form_missing
            })
    
    return {
        "total_forms_tiparser": len(forms),
        "missing_forms": missing_forms,
        "missing_fields": missing_fields,
        "summary": {
            "forms_missing": len(missing_forms),
            "fields_missing": sum(len(f["missing_fields"]) for f in missing_fields)
        }
    }

