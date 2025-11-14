"""
Processing service functions
Replaces macro automation logic
"""

from typing import Dict, Any, List
from supabase import Client


def normalize_tax_period(period: Any) -> str:
    """
    Normalize tax period for matching (replicates macros.gs:529-534)
    Removes commas, trims whitespace, preserves slashes/dashes
    """
    if period is None:
        return ""
    s = str(period).strip()
    # Remove thousands commas; keep slashes/dashes so dates still match visually
    s = s.replace(",", "")
    return s


async def process_wi_to_ti_transfer(
    supabase: Client,
    case_id: str,
) -> Dict[str, Any]:
    """
    Process WI to TI transfer
    Replicates: macros.gs:433-525 (runWITransfers)
    
    This function:
    1. Reads Tax Investigation rows (tax_years) - column D = year (rows 9-49)
    2. For each tax year, calculates TP Income, TP Withholding, Spouse Income, Spouse Withholding
    3. Transfers these 4 values (Q:T columns) to tax_projections table
    4. Uses "last-wins" overwrite mode (later years overwrite earlier if same period)
    
    The macro logic:
    - Reads from "WI Raw Data 25" → "WI Raw Data 00" → "WI Raw Data 99" → "WI Raw Data 90"
    - Matches AK3/AK28/AK53 (tax period) to Tax Investigation column D
    - Transfers AR7:AR10, AR32:AR35, AR57:AR60 to Q:T columns
    - Q = TP Income, R = TP Withholding, S = Spouse Income, T = Spouse Withholding
    """
    from decimal import Decimal
    
    # Get case UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    if not case_response.data:
        case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
    if not case_response.data:
        raise ValueError(f"Case {case_id} not found")
    case_uuid = case_response.data[0]["id"]
    
    # Step 1: Read lookup keys (Tax Investigation column D = tax_years.year, rows 9-49)
    # In our system, this is all tax_years for the case
    tax_years_response = supabase.table("tax_years").select(
        "id, year, case_id"
    ).eq("case_id", case_uuid).order("year", desc=True).execute()
    
    # Create lookup map: normalized tax period -> tax_year_id
    # This replicates the keyToRow map from the macro
    lookup_map = {}
    for ty in tax_years_response.data:
        normalized_key = normalize_tax_period(ty["year"])
        if normalized_key:
            # Store both the tax_year_id and the row index for reference
            lookup_map[normalized_key] = {
                "tax_year_id": ty["id"],
                "year": ty["year"]
            }
    
    # Step 2: Process income documents grouped by year (replicates WI Raw Data sheets)
    # Process in order: 2025 → 2000 → 1999 → 1990 (descending, like macro)
    years_processed = []
    rows_touched = set()
    total_cells_written = 0
    
    # Get all income documents for this case
    all_income_docs = []
    for ty in tax_years_response.data:
        docs_response = supabase.table("income_documents").select(
            "id, tax_year_id, gross_amount, federal_withholding, "
            "calculated_category, fields, recipient_id, recipient_name"
        ).eq("tax_year_id", ty["id"]).execute()
        all_income_docs.extend(docs_response.data)
    
    # Group by tax_year_id
    docs_by_year = {}
    for doc in all_income_docs:
        ty_id = doc.get("tax_year_id")
        if ty_id not in docs_by_year:
            docs_by_year[ty_id] = []
        docs_by_year[ty_id].append(doc)
    
    # Step 3: For each tax year (in descending order, like macro processes sheets 25→00, 99→90)
    for ty in tax_years_response.data:
        ty_id = ty["id"]
        year = ty["year"]
        normalized_key = normalize_tax_period(year)
        
        # Skip if no match in lookup (shouldn't happen, but safety check)
        if normalized_key not in lookup_map:
            continue
        
        # Get income documents for this year
        year_docs = docs_by_year.get(ty_id, [])
        
        # Calculate Q:T values (TP Income, TP Withholding, Spouse Income, Spouse Withholding)
        # Q = TP Income (Primary taxpayer income)
        # R = TP Withholding (Primary taxpayer withholding)
        # S = Spouse Income (Spouse income)
        # T = Spouse Withholding (Spouse withholding)
        
        tp_income = Decimal("0")
        tp_withholding = Decimal("0")
        spouse_income = Decimal("0")
        spouse_withholding = Decimal("0")
        
        for doc in year_docs:
            amount = Decimal(str(doc.get("gross_amount", 0) or 0))
            withholding = Decimal(str(doc.get("federal_withholding", 0) or 0))
            
            # Determine if this is spouse income based on recipient_id or fields
            # In the original system, this would be determined by SSN matching
            # For now, we'll use a simple heuristic: check if recipient_name or fields indicate spouse
            fields = doc.get("fields", {}) or {}
            recipient_name = doc.get("recipient_name", "") or fields.get("recipient_name", "")
            
            # Check if this is spouse income (this is a simplification - real logic would match SSNs)
            # In the macro, this would be determined by matching recipient SSN to spouse SSN
            # For now, we'll assume all income is TP unless explicitly marked as spouse
            is_spouse = (
                "spouse" in str(recipient_name).lower() or
                fields.get("taxpayer_type") == "spouse" or
                fields.get("recipient_type") == "spouse"
            )
            
            if is_spouse:
                spouse_income += amount
                spouse_withholding += withholding
            else:
                tp_income += amount
                tp_withholding += withholding
        
        # Step 4: Update or create tax projection (this is the "write to Q:T" step)
        # Use "last-wins" overwrite mode (later years overwrite earlier)
        combined_income = tp_income + spouse_income
        combined_withholding = tp_withholding + spouse_withholding
        
        # Upsert tax projection
        projection_data = {
            "case_id": case_uuid,
            "tax_period": str(year),
            "tp_income": float(tp_income),
            "tp_withholding": float(tp_withholding),
            "spouse_income": float(spouse_income),
            "spouse_withholding": float(spouse_withholding),
            "combined_income": float(combined_income),
            "combined_withholding": float(combined_withholding),
        }
        
        try:
            # Check if projection exists
            existing = supabase.table("tax_projections").select("id").eq(
                "case_id", case_uuid
            ).eq("tax_period", str(year)).execute()
            
            if existing.data:
                # Update existing (last-wins)
                supabase.table("tax_projections").update(projection_data).eq(
                    "id", existing.data[0]["id"]
                ).execute()
            else:
                # Insert new
                supabase.table("tax_projections").insert(projection_data).execute()
            
            rows_touched.add(ty_id)
            total_cells_written += 4  # Q, R, S, T = 4 cells
            years_processed.append(year)
        except Exception as e:
            import logging
            logger = logging.getLogger(__name__)
            logger.warning(f"Failed to update tax projection for year {year}: {e}")
            continue
    
    return {
        "case_id": case_id,
        "years_processed": len(years_processed),
        "rows_touched": len(rows_touched),
        "total_cells_written": total_cells_written,
        "status": "success",
        "message": f"WI transfer complete. Years updated: {len(years_processed)}, Cells written: {total_cells_written}"
    }


async def classify_unfiled_returns(
    supabase: Client,
    case_id: str,
) -> Dict[str, Any]:
    """
    Classify unfiled returns as 1099 or W2
    Replicates: macros.gs:605-942 (NoAmendmentABC/Congrats)
    
    This function:
    1. Finds unfiled tax years
    2. Checks WI data for 1099 keywords
    3. Classifies returns as 1099 or W2
    4. Returns service codes for Logiqs
    """
    
    # 1099 keywords to check
    KEYWORDS = [
        '1099-K', '1099-MISC', '1099-NEC', '1099-PATR', '1099-S',
        'K-1 (Form 1041)', 'K-1 (Form 1120S)', 'K-1 (Form 1065)'
    ]
    
    # Get unfiled tax years
    unfiled_years_response = supabase.table("tax_years").select("*").eq("case_id", case_id).eq("return_filed", False).order("year", desc=True).execute()
    
    results = []
    count_1099 = 0
    count_w2 = 0
    
    for tax_year in unfiled_years_response.data:
        year = tax_year["year"]
        year_2digit = str(year)[-2:]
        
        # Check if any income documents for this year have 1099 keywords
        income_docs_response = supabase.table("income_documents").select("*").eq("tax_year_id", tax_year["id"]).execute()
        
        has_1099 = False
        for doc in income_docs_response.data:
            doc_type = doc.get("document_type", "").upper()
            if any(keyword in doc_type for keyword in KEYWORDS):
                has_1099 = True
                break
        
        # Classify: first return for year gets 1099 if it has 1099, others get W2
        if has_1099 and count_1099 == 0:
            classification = "1099"
            count_1099 += 1
        else:
            classification = "W2"
            count_w2 += 1
        
        results.append({
            "year": year,
            "classification": classification
        })
    
    # Generate service codes (from macro logic)
    service_codes = []
    if count_1099 > 0:
        service_codes.append({
            "label": "Tax Prep 1099",
            "count": count_1099,
            "code": "1040 – 1099"
        })
    if count_w2 > 0:
        service_codes.append({
            "label": "Tax Prep W2",
            "count": count_w2,
            "code": "1040 – W2"
        })
    
    return {
        "case_id": case_id,
        "unfiled_returns": results,
        "service_codes": service_codes,
        "counts": {
            "1099": count_1099,
            "w2": count_w2
        }
    }

