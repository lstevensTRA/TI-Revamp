"""
Data Saver Service
Functions to save AT, WI, TRT, and Logiqs Raw Data to Supabase
Extracted from extraction.py to avoid circular imports
"""

from supabase import Client
from decimal import Decimal
from datetime import datetime, date
import logging
from typing import Dict, Any, Optional, Tuple

logger = logging.getLogger(__name__)


def _load_rule_map(supabase: Client, table: str, key_field: str) -> Dict[str, Dict[str, Any]]:
    """
    Load business rule rows keyed by ``key_field``.
    """
    try:
        response = supabase.table(table).select("*").limit(1000).execute()
    except Exception as exc:  # pragma: no cover - defensive
        logger.warning("Failed to load rules from %s: %s", table, exc)
        return {}

    rules: Dict[str, Dict[str, Any]] = {}
    for row in response.data or []:
        key = row.get(key_field)
        if key:
            rules[str(key)] = row
    logger.debug("Loaded %s rules from %s", len(rules), table)
    return rules


def _parse_year(value: Any, default: int = 2023) -> int:
    if value is None:
        return default
    if isinstance(value, int):
        return value
    if isinstance(value, str):
        digits = "".join(ch for ch in value if ch.isdigit())
        if len(digits) >= 4:
            try:
                return int(digits[:4])
            except ValueError:
                return default
    return default


def _parse_date(value: Any) -> Optional[date]:
    if value is None or value == "":
        return None
    if isinstance(value, date):
        return value
    if isinstance(value, datetime):
        return value.date()
    if isinstance(value, str):
        candidates = ["%Y-%m-%d", "%m/%d/%Y", "%Y/%m/%d", "%m-%d-%Y"]
        for fmt in candidates:
            try:
                return datetime.strptime(value.strip(), fmt).date()
            except ValueError:
                continue
        # Fallback: grab first YYYY-MM-DD sequence
        import re

        match = re.search(r"(\d{4})-(\d{1,2})-(\d{1,2})", value)
        if match:
            y, m, d = (int(part) for part in match.groups())
            return date(y, m, d)
    return None


def _to_decimal(value: Any) -> Optional[Decimal]:
    if value in (None, "", "null"):
        return None
    if isinstance(value, Decimal):
        return value
    try:
        return Decimal(str(value))
    except Exception:
        return None


def _ensure_case(supabase: Client, case_id: str) -> str:
    """
    Return UUID for the given case number, creating it if missing.
    """
    response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    if response.data:
        return response.data[0]["id"]

    case_response = supabase.table("cases").insert(
        {"case_number": case_id, "status_code": "PROCESSING"}
    ).execute()
    logger.info("✅ Created case %s", case_id)
    return case_response.data[0]["id"]


def _ensure_tax_year(
    supabase: Client,
    case_uuid: str,
    year: int,
    defaults: Optional[Dict[str, Any]] = None,
) -> Tuple[str, bool]:
    """
    Ensure a tax year exists. Returns (tax_year_id, created_flag).
    """
    response = (
        supabase.table("tax_years")
        .select("id")
        .eq("case_id", case_uuid)
        .eq("year", year)
        .execute()
    )
    if response.data:
        return response.data[0]["id"], False

    payload = {"case_id": case_uuid, "year": year}
    if defaults:
        payload.update({k: v for k, v in defaults.items() if v is not None})
    created = supabase.table("tax_years").insert(payload).execute()
    logger.info("Created tax year %s for case %s", year, case_uuid)
    return created.data[0]["id"], True


async def save_at_data(
    supabase: Client,
    case_id: str,
    at_data: dict,
    progress_callback=None,
) -> int:
    """
    Save AT (Account Transcript) data returned by TiParser.
    """
    case_uuid = _ensure_case(supabase, case_id)
    records = (
        at_data.get("records", [])
        or at_data.get("at_records", [])
        or at_data.get("data", [])
    )
    if not records and "transactions" in at_data:
        records = [
            {
                "tax_year": at_data.get("tax_year", "2023"),
                "transactions": at_data.get("transactions", []),
            }
        ]

    at_rules = _load_rule_map(supabase, "at_transaction_rules", "code")

    transactions_saved = 0
    tax_years_created = 0
    csed_events_created = 0

    logger.info("TiParser returned %s AT tax years for case %s", len(records), case_id)

    for record in records:
        year = _parse_year(
            record.get("tax_year")
            or record.get("year")
            or record.get("taxYear")
        )
        transactions = record.get("transactions") or record.get("data") or []

        defaults = {
            "filing_status": record.get("filing_status") or record.get("FilingStatus"),
        }
        tax_year_id, created = _ensure_tax_year(supabase, case_uuid, year, defaults)
        if created:
            tax_years_created += 1

        # Update summary columns that exist on tax_years
        updates: Dict[str, Any] = {}
        agi = _to_decimal(record.get("adjusted_gross_income") or record.get("adjustedGrossIncome"))
        if agi is not None:
            updates["calculated_agi"] = float(agi)
        tax_per_return = _to_decimal(
            record.get("tax_per_return") or record.get("TaxPerReturn")
        )
        if tax_per_return is not None:
            updates["calculated_tax_liability"] = float(tax_per_return)
        balance = _to_decimal(record.get("account_balance") or record.get("accountBalance"))
        if balance is not None:
            updates["calculated_account_balance"] = float(balance)
        if record.get("return_filed") is True or record.get("returnFiled") is True:
            updates["return_filed"] = True
        filed_date = _parse_date(record.get("return_filed_date") or record.get("returnFiledDate"))
        if filed_date:
            updates["return_filed_date"] = filed_date.isoformat()

        if updates:
            updates["updated_at"] = datetime.utcnow().isoformat()
            supabase.table("tax_years").update(updates).eq("id", tax_year_id).execute()

        # Reset account_activity rows for clean import
        try:
            supabase.table("account_activity").delete().eq("tax_year_id", tax_year_id).execute()
        except Exception as exc:  # pragma: no cover - supabase should allow deletes
            logger.warning("Unable to clear existing account_activity for tax_year %s: %s", tax_year_id, exc)

        for txn in transactions:
            code = str(
                txn.get("code")
                or txn.get("Code")
                or txn.get("transaction_code")
                or ""
            ).strip()
            txn_date = _parse_date(
                txn.get("date") or txn.get("Date") or txn.get("activity_date")
            )
            if not code or txn_date is None:
                logger.debug("Skipping AT transaction with missing code/date: %s", txn)
                continue

            amount = _to_decimal(
                txn.get("amount") or txn.get("Amount") or txn.get("data")
            )
            rule = at_rules.get(code, {})

            activity_data = {
                "tax_year_id": tax_year_id,
                "activity_date": txn_date.isoformat(),
                "irs_transaction_code": code,
                "explanation": txn.get("explanation")
                or txn.get("Explanation")
                or txn.get("description")
                or rule.get("meaning"),
                "amount": float(amount) if amount is not None else 0,
                "calculated_transaction_type": rule.get("transaction_type"),
                "affects_balance": rule.get("affects_balance", False),
                "affects_csed": rule.get("affects_csed", False),
                "indicates_collection_action": rule.get("indicates_collection_action", False),
            }

            try:
                supabase.table("account_activity").insert(activity_data).execute()
                transactions_saved += 1
                if progress_callback and transactions_saved % 10 == 0:
                    progress_callback(
                        f"Saving AT transactions... {transactions_saved} saved",
                        transactions_saved,
                    )
            except Exception as exc:
                logger.error(
                    "Failed to insert account_activity for code %s on %s: %s",
                    code,
                    txn_date,
                    exc,
                )
                continue

            # CSED event handling
            starts_csed = bool(rule.get("starts_csed"))
            toll_days = int(rule.get("csed_toll_days") or 0)
            if starts_csed or toll_days > 0:
                csed_payload = {
                    "tax_year_id": tax_year_id,
                    "tolling_type": "assessment" if starts_csed else "tolling",
                    "start_code": code,
                    "start_date": txn_date.isoformat(),
                    "additional_toll_days": toll_days,
                    "total_toll_days": toll_days,
                    "is_open": False,
                    "created_at": datetime.utcnow().isoformat(),
                    "updated_at": datetime.utcnow().isoformat(),
                }
                try:
                    supabase.table("csed_tolling_events").insert(csed_payload).execute()
                    csed_events_created += 1
                except Exception as exc:
                    logger.warning("Failed to insert CSED tolling event for %s: %s", code, exc)

            if starts_csed:
                supabase.table("tax_years").update(
                    {"return_filed": True, "return_filed_date": txn_date.isoformat()}
                ).eq("id", tax_year_id).execute()

    logger.info(
        "✅ AT pipeline for case %s | tax years created: %s | transactions saved: %s | csed events: %s",
        case_id,
        tax_years_created,
        transactions_saved,
        csed_events_created,
    )
    return transactions_saved


async def save_wi_data(
    supabase: Client,
    case_id: str,
    wi_data: dict,
    progress_callback=None,
) -> int:
    """
    Save WI (Wage & Income) data returned by TiParser.
    """
    case_uuid = _ensure_case(supabase, case_id)
    forms = wi_data.get("forms") or wi_data.get("data") or []
    if not forms and isinstance(wi_data.get("years_data"), dict):
        forms = []
        for year, year_forms in wi_data["years_data"].items():
            for entry in year_forms:
                enriched = dict(entry)
                enriched.setdefault("tax_year", year)
                forms.append(enriched)
    wi_rules = _load_rule_map(supabase, "wi_type_rules", "form_code")

    documents_saved = 0
    tax_years_created = 0
    employment_records = 0
    income_sources_created = 0

    logger.info("TiParser returned %s WI documents for case %s", len(forms), case_id)

    for form in forms:
        year = _parse_year(
            form.get("Year") or form.get("year") or form.get("tax_year")
        )
        defaults = {"filing_status": form.get("FilingStatus", "Single")}
        tax_year_id, created = _ensure_tax_year(supabase, case_uuid, year, defaults)
        if created:
            tax_years_created += 1

        form_type = form.get("Form") or form.get("form") or form.get("form_type") or ""
        rule = wi_rules.get(form_type, {})

        category = form.get("Category") or form.get("category")
        calculated_category = rule.get("category") or category or "Neither"
        is_self_employment = bool(rule.get("is_self_employment"))

        issuer = form.get("Issuer") or form.get("issuer") or {}
        recipient = form.get("Recipient") or form.get("recipient") or {}
        if not isinstance(issuer, dict):
            issuer = {}
        if not isinstance(recipient, dict):
            recipient = {}

        gross_amount = _to_decimal(
            form.get("Income") or form.get("income") or form.get("gross_income")
        )
        withholding = _to_decimal(
            form.get("Withholding")
            or form.get("withholding")
            or form.get("federal_withholding")
        )

        income_doc_payload = {
            "tax_year_id": tax_year_id,
            "document_type": form_type,
            "gross_amount": float(gross_amount) if gross_amount is not None else 0,
            "federal_withholding": float(withholding) if withholding is not None else 0,
            "calculated_category": calculated_category,
            "is_self_employment": is_self_employment,
            "include_in_projection": rule.get("include_in_projection", True),
            "issuer_id": issuer.get("id") or issuer.get("ID"),
            "issuer_name": issuer.get("name") or issuer.get("Name"),
            "issuer_address": issuer.get("address") or issuer.get("Address"),
            "recipient_id": recipient.get("id") or recipient.get("ID"),
            "recipient_name": recipient.get("name") or recipient.get("Name"),
            "recipient_address": recipient.get("address") or recipient.get("Address"),
            "fields": form,
        }
        combined_income = (gross_amount or Decimal("0")) + (withholding or Decimal("0"))
        income_doc_payload["combined_income"] = float(combined_income)

        try:
            supabase.table("income_documents").insert(income_doc_payload).execute()
            documents_saved += 1
            if progress_callback and documents_saved % 5 == 0:
                progress_callback(
                    f"Saving WI forms... {documents_saved} saved",
                    documents_saved,
                )
        except Exception as exc:
            logger.warning("Failed to insert WI document %s: %s", form_type, exc)
            continue

        person_type = _detect_person_type(recipient, form)

        if form_type.upper() == "W-2":
            if _upsert_employment_information(
                supabase,
                case_uuid,
                person_type,
                issuer,
                gross_amount,
                is_self_employment,
            ):
                employment_records += 1

        if _insert_income_source(
            supabase,
            case_uuid,
            person_type,
            form_type,
            gross_amount,
            rule,
        ):
            income_sources_created += 1

        if form_type.startswith("1099"):
            try:
                supabase.table("unfiled_return_classification").insert(
                    {
                        "case_id": case_uuid,
                        "tax_year_id": tax_year_id,
                        "classification": "Tax Prep 1099",
                        "has_1099_keywords": True,
                    }
                ).execute()
            except Exception:
                pass  # Duplicate classifications are safe to ignore

    logger.info(
        "✅ WI pipeline for case %s | tax years created: %s | documents saved: %s | employment records: %s | income sources: %s",
        case_id,
        tax_years_created,
        documents_saved,
        employment_records,
        income_sources_created,
    )
    return documents_saved


def _detect_person_type(recipient: Dict[str, Any], form: Dict[str, Any]) -> str:
    """
    Heuristic to decide whether income belongs to taxpayer or spouse.
    """
    candidate_fields = [
        recipient.get("name"),
        recipient.get("Name"),
        form.get("RecipientName"),
        form.get("recipient_name"),
        form.get("taxpayerType"),
        form.get("taxpayer_type"),
        form.get("Label"),
        form.get("owner"),
        form.get("Owner"),
    ]
    for value in candidate_fields:
        if not value:
            continue
        if "spouse" in str(value).lower():
            return "spouse"
    taxpayer_type = (
        recipient.get("taxpayer_type")
        or recipient.get("TaxpayerType")
        or form.get("taxpayer_type")
    )
    if taxpayer_type and str(taxpayer_type).lower() == "spouse":
        return "spouse"
    return "taxpayer"


def _upsert_employment_information(
    supabase: Client,
    case_uuid: str,
    person_type: str,
    issuer: Dict[str, Any],
    gross_amount: Optional[Decimal],
    is_self_employment: bool,
) -> bool:
    """
    Insert/update employment information for W-2 income.
    """
    employer_name = (
        issuer.get("name")
        or issuer.get("Name")
        or issuer.get("company")
        or issuer.get("Company")
    )
    if not employer_name:
        return False

    gross_annual = float(gross_amount) if gross_amount is not None else 0.0
    gross_monthly = gross_annual / 12 if gross_annual else None

    payload = {
        "employer_name": employer_name,
        "employer_address": issuer.get("address") or issuer.get("Address"),
        "gross_annual_income": gross_annual or None,
        "gross_monthly_income": gross_monthly,
        "is_self_employed": is_self_employment,
        "updated_at": datetime.utcnow().isoformat(),
    }

    existing = (
        supabase.table("employment_information")
        .select("id")
        .eq("case_id", case_uuid)
        .eq("person_type", person_type)
        .execute()
    )
    if existing.data:
        supabase.table("employment_information").update(payload).eq(
            "id", existing.data[0]["id"]
        ).execute()
    else:
        payload.update({"case_id": case_uuid, "person_type": person_type})
        supabase.table("employment_information").insert(payload).execute()
    return True


def _income_type_from_form(form_type: str) -> str:
    mapping = {
        "W-2": "wages",
        "1099-NEC": "self_employment",
        "1099-MISC": "self_employment",
        "1099-K": "self_employment",
        "1099-DIV": "dividends_interest",
        "1099-INT": "dividends_interest",
        "1099-R": "distributions",
        "SSA-1099": "social_security",
        "1099-G": "other",
    }
    return mapping.get(form_type.upper(), "other")


def _insert_income_source(
    supabase: Client,
    case_uuid: str,
    person_type: str,
    form_type: str,
    gross_amount: Optional[Decimal],
    rule: Dict[str, Any],
) -> bool:
    """
    Insert an income source row per document.
    """
    if gross_amount is None:
        gross_amount = Decimal("0")

    payload = {
        "case_id": case_uuid,
        "person_type": person_type,
        "income_type": _income_type_from_form(form_type),
        "amount": float(gross_amount),
        "frequency": "annual",
        "description": rule.get("category"),
    }
    try:
        supabase.table("income_sources").insert(payload).execute()
        return True
    except Exception as exc:
        logger.warning("Failed to insert income source for %s: %s", form_type, exc)
        return False


async def save_trt_data(supabase: Client, case_id: str, trt_data: dict, progress_callback=None) -> int:
    """
    Save TRT (Tax Return Transcript) data to Supabase
    Parses tiparser /analysis/trt/{case_id} response format
    """
    # Get or create case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        case_data = {
            'case_number': case_id,
            'status_code': 'PROCESSING',
        }
        case_response = supabase.table('cases').insert(case_data).execute()
    
    case_uuid = case_response.data[0]['id']
    
    # Tiparser TRT response format: {records: [{response_date, form_number, tax_period_ending, ...}]}
    # OR: {trt_records: [...]} OR: {data: [...]}
    records = trt_data.get('records', []) or trt_data.get('trt_records', []) or trt_data.get('data', [])
    
    saved_count = 0
    total_records = len(records)
    
    for record_idx, record in enumerate(records):
        # Extract year from tax_period_ending or year field
        tax_period_ending = record.get('tax_period_ending') or record.get('taxPeriodEnding') or record.get('Tax Period Ending')
        year = None
        if tax_period_ending:
            if isinstance(tax_period_ending, str):
                # Parse date string (assuming format like "2023-12-31" or "12/31/2023")
                try:
                    from datetime import datetime
                    if '/' in tax_period_ending:
                        dt = datetime.strptime(tax_period_ending, '%m/%d/%Y')
                    else:
                        dt = datetime.strptime(tax_period_ending, '%Y-%m-%d')
                    year = dt.year
                except:
                    pass
            elif isinstance(tax_period_ending, datetime):
                year = tax_period_ending.year
        
        # Fallback to year field if available
        if not year:
            year = record.get('year') or record.get('Year') or record.get('tax_year') or 2023
            if isinstance(year, str):
                year = int(year) if year.isdigit() else 2023
        
        # Get or create tax year
        tax_year_response = supabase.table('tax_years').select('id').eq('case_id', case_uuid).eq('year', year).execute()
        
        if not tax_year_response.data:
            tax_year_data = {
                'case_id': case_uuid,
                'year': year,
            }
            tax_year_response = supabase.table('tax_years').insert(tax_year_data).execute()
        
        tax_year_id = tax_year_response.data[0]['id']
        
        # Parse response_date
        response_date = None
        if record.get('response_date'):
            try:
                if isinstance(record['response_date'], str):
                    if '/' in record['response_date']:
                        response_date = datetime.strptime(record['response_date'], '%m/%d/%Y').date()
                    else:
                        response_date = datetime.strptime(record['response_date'], '%Y-%m-%d').date()
                elif isinstance(record['response_date'], datetime):
                    response_date = record['response_date'].date()
            except:
                pass
        
        # Parse tax_period_ending as date
        tax_period_ending_date = None
        if tax_period_ending:
            try:
                if isinstance(tax_period_ending, str):
                    if '/' in tax_period_ending:
                        tax_period_ending_date = datetime.strptime(tax_period_ending, '%m/%d/%Y').date()
                    else:
                        tax_period_ending_date = datetime.strptime(tax_period_ending, '%Y-%m-%d').date()
                elif isinstance(tax_period_ending, datetime):
                    tax_period_ending_date = tax_period_ending.date()
            except:
                pass
        
        # Parse numeric_value from data field
        numeric_value = None
        data_str = str(record.get('data', '') or record.get('Data', '') or '')
        if data_str:
            try:
                # Remove currency symbols, commas, parentheses
                cleaned = data_str.replace('$', '').replace(',', '').replace('(', '-').replace(')', '').strip()
                if cleaned:
                    numeric_value = float(cleaned)
            except:
                pass
        
        # Build TRT record data
        trt_record_data = {
            'case_id': case_uuid,
            'tax_year_id': tax_year_id,
            'response_date': response_date,
            'form_number': record.get('form_number') or record.get('formNumber') or record.get('Form Number') or '',
            'tax_period_ending': tax_period_ending_date,
            'primary_ssn': record.get('primary_ssn') or record.get('primarySSN') or record.get('Primary SSN') or '',
            'spouse_ssn': record.get('spouse_ssn') or record.get('spouseSSN') or record.get('Spouse SSN') or '',
            'type': record.get('type') or record.get('Type') or '',
            'category': record.get('category') or record.get('Category') or '',
            'sub_category': record.get('sub_category') or record.get('subCategory') or record.get('Sub Category') or '',
            'data': data_str,
            'numeric_value': numeric_value,
        }
        
        try:
            supabase.table('trt_records').insert(trt_record_data).execute()
            saved_count += 1
            
            # Update progress if callback provided
            if progress_callback and saved_count % 10 == 0:  # Update every 10 records
                progress_callback(f"Saving TRT records... {saved_count}/{total_records}", saved_count)
        except Exception as e:
            logger.warning(f"Failed to insert TRT record: {e}")
            continue
    
    return saved_count


async def save_logiqs_raw_data(supabase: Client, case_id: str, interview_data: dict, progress_callback=None) -> bool:
    """
    Save Logiqs Raw Data (interview data) to Supabase
    Maps InterviewDataResponse fields to logiqs_raw_data table cells
    
    Cell mappings from macros.gs ResoOptionsPatch:
    - D184: ='Logiqs Raw Data'!c61
    - D185: ='logiqs raw data'!C76
    - D186: =SUM('logiqs raw data'!AL7:AL8)
    - E186: =SUM('logiqs raw data'!AK7:AK8)
    - D187: ='logiqs raw data'!AL5
    - E188: ='logiqs raw data'!AL4
    - D189: ='logiqs raw data'!B79
    - D190: ='logiqs raw data'!C80
    - D194: ='logiqs raw data'!B87
    - D195: ='logiqs raw data'!B88
    - D196: ='logiqs raw data'!B90
    """
    # Get or create case
    case_response = supabase.table('cases').select('id').eq('case_number', case_id).execute()
    
    if not case_response.data:
        case_data = {
            'case_number': case_id,
            'status_code': 'PROCESSING',
        }
        case_response = supabase.table('cases').insert(case_data).execute()
    
    case_uuid = case_response.data[0]['id']
    
    # Map interview data fields to cell references
    # Based on COMPLETE_FIELD_INVENTORY.md - Logiqs Raw Data Tab section
    # Maps all ~100+ fields from InterviewDataResponse to database columns
    
    employment = interview_data.get('employment', {})
    assets = interview_data.get('assets', {})
    income = interview_data.get('income', {})
    expenses = interview_data.get('expenses', {})
    raw_data = interview_data.get('raw_data', {})
    result = interview_data.get('Result', {})  # IRS Standards
    
    # Helper function to safely extract nested values
    def safe_get(data, *keys, default=None):
        for key in keys:
            if isinstance(data, dict):
                data = data.get(key)
            else:
                return default
            if data is None:
                return default
        return data if data is not None else default
    
    def safe_decimal(value, default=0):
        try:
            if value is None or value == '':
                return default
            return float(value)
        except (ValueError, TypeError):
            return default
    
    def safe_date(value):
        if not value:
            return None
        try:
            from datetime import datetime
            if isinstance(value, str):
                # Try common date formats
                for fmt in ['%m/%d/%Y', '%Y-%m-%d', '%m-%d-%Y']:
                    try:
                        return datetime.strptime(value, fmt).date()
                    except:
                        continue
            return None
        except:
            return None
    
    # Build comprehensive logiqs_data mapping
    logiqs_data = {
        'case_id': case_uuid,
        
        # Structured JSONB sections
        'employment': employment,
        'household': {
            'taxpayer': {
                'house_members': safe_get(employment, 'clientHouseMembers'),
                'next_tax_return': safe_get(employment, 'clientNextTaxReturn'),
                'spouse_claim': safe_get(employment, 'clientSpouseClaim'),
                'length_of_residency': safe_get(employment, 'clientLengthofresidency'),
                'occupancy_status': safe_get(employment, 'clientOccupancyStatus'),
            },
            'spouse': {
                'house_members': safe_get(employment, 'spouseHouseMembers'),
                'next_tax_return': safe_get(employment, 'spouseNextTaxReturn'),
                'spouse_claim': safe_get(employment, 'spouseSpouseClaim'),
                'length_of_residency': safe_get(employment, 'spouseLengthofresidency'),
                'occupancy_status': safe_get(employment, 'spouseOccupancyStatus'),
            }
        },
        'assets': assets,
        'income': income,
        'expenses': expenses,
        'irs_standards': result,
        
        # Employment Section (Taxpayer - Column B)
        'b3': safe_get(employment, 'clientEmployer', default=''),
        'b4': safe_date(safe_get(employment, 'clientStartWorkingDate')),
        'b5': safe_decimal(safe_get(employment, 'clientGrossIncome')),
        'b6': safe_decimal(safe_get(employment, 'clientNetIncome')),
        'b7': safe_get(employment, 'clientFrequentlyPaid', default=''),
        
        # Employment Section (Spouse - Column C)
        'c3': safe_get(employment, 'spouseEmployer', default=''),
        'c4': safe_date(safe_get(employment, 'spouseStartWorkingDate')),
        'c5': safe_decimal(safe_get(employment, 'spouseGrossIncome')),
        'c6': safe_decimal(safe_get(employment, 'spouseNetIncome')),
        'c7': safe_get(employment, 'spouseFrequentlyPaid', default=''),
        
        # Household Section (Taxpayer - Column B)
        'b10': safe_get(employment, 'clientHouseMembers', default=''),
        'b11': safe_get(employment, 'clientNextTaxReturn', default=''),
        'b12': safe_get(employment, 'clientSpouseClaim', default=''),
        'b13': safe_get(employment, 'clientLengthofresidency', default=''),
        'b14': safe_get(employment, 'clientOccupancyStatus', default=''),
        
        # Household Section (Spouse - Column C)
        'c10': safe_get(employment, 'spouseHouseMembers', default=''),
        'c11': safe_get(employment, 'spouseNextTaxReturn', default=''),
        'c12': safe_get(employment, 'spouseSpouseClaim', default=''),
        'c13': safe_get(employment, 'spouseLengthofresidency', default=''),
        'c14': safe_get(employment, 'spouseOccupancyStatus', default=''),
        
        # Assets Section (Column B - Market Values)
        'b18': safe_decimal(safe_get(assets, 'bankAccounts', 'accountsData')),  # Sum of all balances
        'b19': safe_decimal(safe_get(assets, 'cashOnHand')),
        'b20': safe_decimal(safe_get(assets, 'investments', 'investmentMarketValue')),
        'b21': safe_decimal(safe_get(assets, 'lifeInsurance', 'insuranceMarketValue')),
        'b22': safe_decimal(safe_get(assets, 'retirement', 'retirementMarketValue')),
        'b23': safe_decimal(safe_get(assets, 'realProperty', 'realEstateMarketValue')),
        'b24': safe_decimal(safe_get(assets, 'vehicles', 'vehicle1MarketValue')),
        'b25': safe_decimal(safe_get(assets, 'vehicles', 'vehicle2MarketValue')),
        'b26': safe_decimal(safe_get(assets, 'vehicles', 'vehicle3MarketValue')),
        'b27': safe_decimal(safe_get(assets, 'vehicles', 'vehicle4MarketValue')),
        'b28': safe_decimal(safe_get(assets, 'personalEffects', 'personalEffectsMarketValue')),
        'b29': safe_decimal(safe_get(assets, 'otherAssets', 'otherAssetsMarketValue')),
        
        # Assets Section (Column D - Loans)
        'd20': safe_decimal(safe_get(assets, 'investments', 'investmentLoan')),
        'd21': safe_decimal(safe_get(assets, 'lifeInsurance', 'insuranceLoan')),
        'd22': safe_decimal(safe_get(assets, 'retirement', 'retirementLoan')),
        'd23': safe_decimal(safe_get(assets, 'realProperty', 'realEstateLoan')),
        'd24': safe_decimal(safe_get(assets, 'vehicles', 'vehicle1Loan')),
        'd25': safe_decimal(safe_get(assets, 'vehicles', 'vehicle2Loan')),
        'd26': safe_decimal(safe_get(assets, 'vehicles', 'vehicle3Loan')),
        'd27': safe_decimal(safe_get(assets, 'vehicles', 'vehicle4Loan')),
        'd28': safe_decimal(safe_get(assets, 'personalEffects', 'personalEffectsLoan')),
        'd29': safe_decimal(safe_get(assets, 'otherAssets', 'otherAssetsLoan')),
        
        # Income Section (Taxpayer - Column B)
        'b33': safe_decimal(safe_get(income, 'taxpayerIncome', 'wages')),
        'b34': safe_decimal(safe_get(income, 'taxpayerIncome', 'socialSecurity')),
        'b35': safe_decimal(safe_get(income, 'taxpayerIncome', 'pension')),
        
        # Income Section (Spouse - Column B)
        'b36': safe_decimal(safe_get(income, 'spouseIncome', 'wages')),
        'b37': safe_decimal(safe_get(income, 'spouseIncome', 'socialSecurity')),
        'b38': safe_decimal(safe_get(income, 'spouseIncome', 'pension')),
        
        # Income Section (Other - Column B)
        'b39': safe_decimal(safe_get(income, 'otherIncome', 'dividendsInterest')),
        'b40': safe_decimal(safe_get(income, 'otherIncome', 'rentalGross')),
        'b41': safe_decimal(safe_get(income, 'otherIncome', 'rentalExpenses')),
        'b42': safe_decimal(safe_get(income, 'otherIncome', 'distributions')),
        'b43': safe_decimal(safe_get(income, 'otherIncome', 'alimony')),
        'b44': safe_decimal(safe_get(income, 'otherIncome', 'childSupport')),
        'b45': safe_decimal(safe_get(income, 'otherIncome', 'other')),
        'b46': safe_decimal(safe_get(raw_data, 'IncomeAdditional1')),
        'b47': safe_decimal(safe_get(raw_data, 'IncomeAdditional2')),
        
        # Expenses Section - Family Size & Location
        'b50': safe_get(expenses, 'familySize', 'under65', default=''),
        'b51': safe_get(expenses, 'familySize', 'over65', default=''),
        'b52': safe_get(expenses, 'location', 'state', default=''),
        'b53': safe_get(expenses, 'location', 'county', default=''),
        
        # Expenses Section - Food/Clothing/Misc
        'b56': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'food')),
        'b57': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'housekeeping')),
        'b58': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'apparel')),
        'b59': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'personalCare')),
        'b60': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'misc')),
        
        # Expenses Section - Housing
        'b64': safe_decimal(safe_get(expenses, 'housing', 'mortgageLien1')),
        'b65': safe_decimal(safe_get(expenses, 'housing', 'mortgageLien2')),
        'b66': safe_decimal(safe_get(expenses, 'housing', 'rent')),
        'b67': safe_decimal(safe_get(expenses, 'housing', 'insurance')),
        'b68': safe_decimal(safe_get(expenses, 'housing', 'propertyTax')),
        'b69': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'gas')),
        'b70': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'electricity')),
        'b71': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'water')),
        'b72': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'sewer')),
        'b73': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'cable')),
        'b74': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'trash')),
        'b75': safe_decimal(safe_get(expenses, 'housing', 'utilities', 'phone')),
        
        # Expenses Section - Healthcare
        'b79': safe_decimal(safe_get(expenses, 'healthcare', 'healthInsurance')),  # Also used in formula
        'b80': safe_decimal(safe_get(expenses, 'healthcare', 'prescriptions')),
        'b81': safe_decimal(safe_get(expenses, 'healthcare', 'copays')),
        
        # Expenses Section - Taxes
        'b84': safe_decimal(safe_get(expenses, 'taxes')),
        
        # Expenses Section - Other Expenses
        'b87': safe_decimal(safe_get(raw_data, 'ExpenseCourtPayments')),  # Also used in formula
        'b88': safe_decimal(safe_get(raw_data, 'ExpenseChildCare')),  # Also used in formula
        'b89': safe_decimal(safe_get(raw_data, 'ExpenseWholeLifeInsurance')),
        'b90': safe_decimal(safe_get(raw_data, 'ExpenseTermLifeInsurance')),  # Also used in formula
        
        # Expenses Section - Transportation (Column AK)
        'ak2': safe_get(expenses, 'transportation', 'vehicleCount', default=''),
        'ak4': safe_decimal(safe_get(expenses, 'transportation', 'publicTransportation')),
        'ak5': safe_decimal(safe_get(raw_data, 'ExpenseAutoTotal')),
        'ak6': safe_decimal(safe_get(expenses, 'transportation', 'autoInsurance')),
        'ak7': safe_decimal(safe_get(expenses, 'transportation', 'autoPayment1')),  # Also used in formula
        'ak8': safe_decimal(safe_get(expenses, 'transportation', 'autoPayment2')),  # Also used in formula
        
        # IRS Standards (Column C)
        'c56': safe_decimal(safe_get(result, 'Food')),
        'c57': safe_decimal(safe_get(result, 'Housekeeping')),
        'c58': safe_decimal(safe_get(result, 'Apparel')),
        'c59': safe_decimal(safe_get(result, 'PersonalCare')),
        'c60': safe_decimal(safe_get(result, 'Misc')),
        'c61_irs': safe_decimal(safe_get(result, 'FoodClothingMiscTotal')),
        'c61': safe_get(employment, 'clientEmployer', default=''),  # Original formula cell
        'c76': safe_get(employment, 'spouseEmployer', default=''),  # Original formula cell
        'c80': safe_decimal(safe_get(result, 'HealthOutOfPocket')),  # Original formula cell
        
        # IRS Standards (Column AL)
        'al4': safe_decimal(safe_get(result, 'PublicTrans')),  # Original formula cell
        'al5': safe_decimal(safe_get(expenses, 'foodClothingMisc', 'food')),  # Original formula cell (may need adjustment)
        'al7': safe_decimal(safe_get(income, 'taxpayerIncome', 'wages')),  # Original formula cell (monthly income)
        'al8': safe_decimal(safe_get(income, 'spouseIncome', 'wages')),  # Original formula cell (monthly income)
        
        # Store full response as JSONB for reference
        'raw_response': interview_data,
    }
    
    # Calculate bank accounts total (B18) from accountsData array if not directly provided
    if not logiqs_data.get('b18') and safe_get(assets, 'bankAccounts', 'accountsData'):
        accounts_data = safe_get(assets, 'bankAccounts', 'accountsData')
        if isinstance(accounts_data, list):
            logiqs_data['b18'] = sum(safe_decimal(acc.get('Balance', 0)) for acc in accounts_data if isinstance(acc, dict))
    
    # Upsert (update if exists, insert if not)
    try:
        # Check if record exists
        existing = supabase.table('logiqs_raw_data').select('id').eq('case_id', case_uuid).execute()
        
        if existing.data:
            # Update existing record
            result = supabase.table('logiqs_raw_data').update(logiqs_data).eq('case_id', case_uuid).execute()
            logiqs_raw_data_id = existing.data[0]['id']
        else:
            # Insert new record
            result = supabase.table('logiqs_raw_data').insert(logiqs_data).execute()
            logiqs_raw_data_id = result.data[0]['id'] if result.data else None
        
        if not logiqs_raw_data_id:
            raise Exception("Failed to get logiqs_raw_data ID")
        
        # Save grid tables
        # Vehicles Grid (from assets.vehicles.vehiclesGrid[])
        vehicles_grid = safe_get(assets, 'vehicles', 'vehiclesGrid')
        if isinstance(vehicles_grid, list):
            # Delete existing vehicles for this case
            supabase.table('logiqs_raw_data_vehicles').delete().eq('logiqs_raw_data_id', logiqs_raw_data_id).execute()
            # Insert new vehicles
            for vehicle in vehicles_grid:
                if isinstance(vehicle, dict):
                    vehicle_data = {
                        'logiqs_raw_data_id': logiqs_raw_data_id,
                        'year': safe_get(vehicle, 'year', default=''),
                        'make': safe_get(vehicle, 'make', default=''),
                        'model': safe_get(vehicle, 'model', default=''),
                        'current_value': safe_decimal(safe_get(vehicle, 'currentValue')),
                        'mileage': safe_get(vehicle, 'mileage', default=''),
                        'monthly_payment': safe_decimal(safe_get(vehicle, 'monthlyPayment')),
                        'loan_balance': safe_decimal(safe_get(vehicle, 'loanBalance')),
                        'final_payment_date': safe_date(safe_get(vehicle, 'finalPaymentDate')),
                    }
                    supabase.table('logiqs_raw_data_vehicles').insert(vehicle_data).execute()
        
        # Real Property Grid (from assets.realProperty.propertyGrid[])
        property_grid = safe_get(assets, 'realProperty', 'propertyGrid')
        if isinstance(property_grid, list):
            # Delete existing properties
            supabase.table('logiqs_raw_data_real_property').delete().eq('logiqs_raw_data_id', logiqs_raw_data_id).execute()
            # Insert new properties
            for property_item in property_grid:
                if isinstance(property_item, dict):
                    property_data = {
                        'logiqs_raw_data_id': logiqs_raw_data_id,
                        'property_address': safe_get(property_item, 'propertyAddress', default=''),
                        'current_value': safe_decimal(safe_get(property_item, 'currentValue')),
                        'purchased_date': safe_date(safe_get(property_item, 'purchasedDate')),
                        'purchased_price': safe_decimal(safe_get(property_item, 'purchasedPrice')),
                        'monthly_payment': safe_decimal(safe_get(property_item, 'monthlyPayment')),
                        'loan_balance': safe_decimal(safe_get(property_item, 'loanBalance')),
                        'final_payment_date': safe_date(safe_get(property_item, 'finalPaymentDate')),
                    }
                    supabase.table('logiqs_raw_data_real_property').insert(property_data).execute()
        
        # Bank Accounts Grid (from assets.bankAccounts.accountsGrid[])
        bank_accounts_grid = safe_get(assets, 'bankAccounts', 'accountsGrid')
        if isinstance(bank_accounts_grid, list):
            # Delete existing bank accounts
            supabase.table('logiqs_raw_data_bank_accounts').delete().eq('logiqs_raw_data_id', logiqs_raw_data_id).execute()
            # Insert new bank accounts
            for account in bank_accounts_grid:
                if isinstance(account, dict):
                    account_data = {
                        'logiqs_raw_data_id': logiqs_raw_data_id,
                        'type': safe_get(account, 'type', default=''),
                        'full_name': safe_get(account, 'fullName', default=''),
                        'balance': safe_decimal(safe_get(account, 'balance')),
                    }
                    supabase.table('logiqs_raw_data_bank_accounts').insert(account_data).execute()
        
        # Other Expenses Grid (from expenses.otherExpenses[])
        other_expenses = safe_get(expenses, 'otherExpenses')
        if isinstance(other_expenses, list):
            # Delete existing other expenses
            supabase.table('logiqs_raw_data_other_expenses').delete().eq('logiqs_raw_data_id', logiqs_raw_data_id).execute()
            # Insert new other expenses
            for expense in other_expenses:
                if isinstance(expense, dict):
                    expense_data = {
                        'logiqs_raw_data_id': logiqs_raw_data_id,
                        'name': safe_get(expense, 'name', default=''),
                        'amount': safe_decimal(safe_get(expense, 'amount')),
                    }
                    supabase.table('logiqs_raw_data_other_expenses').insert(expense_data).execute()
        
        if progress_callback:
            progress_callback("Saved Logiqs Raw Data with all fields and grid tables", 95)
        
        # Populate normalized V2 tables directly from interview_data (before Excel)
        from app.services.logiqs_v2_populator import populate_all_v2_tables
        
        if progress_callback:
            progress_callback("Populating normalized V2 schema tables...", 96)
        
        v2_results = await populate_all_v2_tables(supabase, case_uuid, interview_data)
        logger.info(f"V2 tables populated for case {case_id}: {v2_results}")
        
        if progress_callback:
            progress_callback("Saved Logiqs Raw Data and populated V2 normalized tables", 100)
        
        return True
    except Exception as e:
        logger.error(f"Failed to save Logiqs Raw Data: {e}")
        import traceback
        logger.error(traceback.format_exc())
        return False

