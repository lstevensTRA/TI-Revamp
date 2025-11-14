"""
Tab data transformation endpoints
Maps database schema to UI tab display format
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import Dict, Any, List
from datetime import datetime, timedelta
from supabase import Client

from app.database import get_supabase_client

router = APIRouter()


@router.get("/tax-investigation/{case_id}")
async def get_tax_investigation_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Tax Investigation tab data
    Transforms: tax_years + account_activity + tax_projections -> TI sheet format
    """
    try:
        # Get case UUID
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years - explicitly select all columns including the ones from migrations 20250127000005 and 20250127000006
        tax_years_response = supabase.table("tax_years").select(
            "id, year, case_id, filing_status, return_filed, return_filed_date, "
            "base_csed_date, calculated_agi, calculated_tax_liability, calculated_account_balance, "
            "reason, status, levy_status, lien_filed, projected_balance, "
            "exam_aur_analysis, aur_projected, notes, "
            "owner, source_file, taxable_income, tax_per_return, accrued_interest, accrued_penalty, "
            "created_at, updated_at"
        ).eq("case_id", case_uuid).order("year", desc=True).execute()
        
        # DEBUG: Log what we got
        print(f"[TABS] Tax Investigation - Found {len(tax_years_response.data)} tax years for case {case_id}")
        if tax_years_response.data:
            print(f"[TABS] Sample tax year fields: {list(tax_years_response.data[0].keys())}")
        
        # Get tax year IDs
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        
        # Get account activity for all years (using tax_year_id, not case_id)
        account_activity_data = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                activity_response = supabase.table("account_activity").select("*").eq("tax_year_id", ty_id).execute()
                account_activity_data.extend(activity_response.data)
        
        print(f"[TABS] Tax Investigation - Found {len(account_activity_data)} account activity records")
        
        # Get tax projections
        tax_projections_response = supabase.table("tax_projections").select("*").eq("case_id", case_uuid).execute()
        
        print(f"[TABS] Tax Investigation - Found {len(tax_projections_response.data)} tax projections")
        
        # Get WI summary data for wage_income_info (include all new fields)
        if tax_year_ids:
            income_docs_response = supabase.table("income_documents").select(
                "tax_year_id, document_type, gross_amount, federal_withholding, calculated_category, "
                "issuer_id, issuer_name, issuer_address, recipient_id, recipient_name, recipient_address, "
                "combined_income, fields"
            ).in_("tax_year_id", tax_year_ids).execute()
            income_docs_data = income_docs_response.data
        else:
            income_docs_data = []
        
        # Group income docs by tax_year_id
        income_by_year = {}
        for doc in income_docs_data:
            ty_id = doc.get("tax_year_id")
            if ty_id not in income_by_year:
                income_by_year[ty_id] = []
            income_by_year[ty_id].append(doc)
        
        # Get resolution options for case-level context
        resolution_response = supabase.table("resolution_options").select("*").eq("case_id", case_uuid).limit(1).execute()
        resolution_data = resolution_response.data[0] if resolution_response.data else None
        
        # Transform to TI sheet format
        ti_rows = []
        for year in tax_years_response.data:
            # Find related activity and projection
            activity = [a for a in account_activity_data if a.get("tax_year_id") == year["id"]]
            projection = next((p for p in tax_projections_response.data if str(p.get("tax_period")) == str(year["year"])), None)
            
            # Use calculated_account_balance from tax_years (this is the source of truth)
            # Fallback to summing activity if not available
            current_balance = float(year.get("calculated_account_balance", 0) or 0)
            if current_balance == 0:
                # Fallback: sum activity amounts
                current_balance = sum(float(a.get("amount", 0) or 0) for a in activity)
            
            # Check for levy/garnishment/AUR indicators in activity
            levy_codes = ["668", "669", "670", "971", "972", "973"]
            has_levy = any(
                a.get("irs_transaction_code") in levy_codes or a.get("is_levy", False)
                for a in activity
            )
            has_garnishment = any(
                a.get("irs_transaction_code") in ["668", "669", "670"] or a.get("is_garnishment", False)
                for a in activity
            )
            has_aur = any(
                "AUR" in str(a.get("irs_transaction_code", "")).upper() or 
                "AUR" in str(a.get("explanation", "")).upper() or 
                a.get("is_aur", False)
                for a in activity
            )
            
            # Compute projected balance from tax projection if available
            # This replicates the VLOOKUP formula: =IFERROR(IF(B9>0,VLOOKUP(B9,'Tax Projection'!$A$43:$B$57,2,FALSE),"")
            projected_balance = 0
            if projection:
                # Use projected_refund_or_owed from tax projection (this is the "2" column in VLOOKUP)
                projected_balance = float(projection.get("projected_refund_or_owed", 0) or 0)
            elif year.get("projected_balance"):
                # Fallback to stored value
                projected_balance = float(year.get("projected_balance", 0) or 0)
            
            # Also get Q:T values from tax projection (WI to TI transfer results)
            # Q = TP Income, R = TP Withholding, S = Spouse Income, T = Spouse Withholding
            tp_income = float(projection.get("tp_income", 0) or 0) if projection else 0
            tp_withholding = float(projection.get("tp_withholding", 0) or 0) if projection else 0
            spouse_income = float(projection.get("spouse_income", 0) or 0) if projection else 0
            spouse_withholding = float(projection.get("spouse_withholding", 0) or 0) if projection else 0
            
            # Compute reason based on data
            reason = year.get("reason") or ""
            if not reason:
                if has_levy:
                    reason = "Levy/Garnishment"
                elif has_aur:
                    reason = "AUR Analysis"
                elif not year.get("return_filed"):
                    reason = "Unfiled Return"
                elif current_balance > 0:
                    reason = "Outstanding Balance"
            
            # Compute status based on data
            status = year.get("status") or ""
            if not status:
                if has_levy:
                    status = "Active Collection"
                elif current_balance <= 0:
                    status = "Resolved"
                elif year.get("return_filed"):
                    status = "Filed"
                else:
                    status = "Pending"
            
            # Compute levy_status
            levy_status = year.get("levy_status") or ""
            if not levy_status:
                if has_levy:
                    levy_status = "Active"
                elif has_garnishment:
                    levy_status = "Garnishment"
                else:
                    levy_status = "None"
            
            # Build wage income info summary
            year_income = income_by_year.get(year["id"], [])
            wage_income_summary = {}
            for doc in year_income:
                doc_type = doc.get("document_type", "Unknown")
                if doc_type not in wage_income_summary:
                    wage_income_summary[doc_type] = {
                        "count": 0,
                        "total_income": 0,
                        "total_withholding": 0
                    }
                wage_income_summary[doc_type]["count"] += 1
                wage_income_summary[doc_type]["total_income"] += float(doc.get("gross_amount", 0) or 0)
                wage_income_summary[doc_type]["total_withholding"] += float(doc.get("federal_withholding", 0) or 0)
            
            # Check if lien filed (from activity or tax_year)
            lien_filed = year.get("lien_filed", False)
            if not lien_filed:
                # Check for lien-related codes
                lien_codes = ["668", "669", "670", "971", "972", "973"]
                lien_filed = any(
                    a.get("irs_transaction_code") in lien_codes and 
                    ("lien" in str(a.get("explanation", "")).lower() or "filed" in str(a.get("explanation", "")).lower())
                    for a in activity
                )
            
            # AUR analysis flag
            exam_aur_analysis = year.get("exam_aur_analysis", False) or has_aur
            
            # AUR projected (calculate from AUR-related activity)
            aur_projected = year.get("aur_projected", 0) or 0
            if not aur_projected and has_aur:
                # Sum amounts from AUR-related transactions
                aur_projected = sum(
                    float(a.get("amount", 0) or 0)
                    for a in activity
                    if "AUR" in str(a.get("irs_transaction_code", "")).upper() or 
                       "AUR" in str(a.get("explanation", "")).upper() or
                       a.get("is_aur", False)
                )
            
            # Format wage income for W-2 and 1099 columns
            w2_count = wage_income_summary.get("W-2", {}).get("count", 0)
            w2_display = f"({w2_count}) W-2" if w2_count > 0 else ""
            
            ssa_count = wage_income_summary.get("1099-SSA", {}).get("count", 0)
            ssa_display = f"({ssa_count}) 1099-SSA" if ssa_count > 0 else ""
            
            # Also check for other 1099 types
            other_1099 = sum(v.get("count", 0) for k, v in wage_income_summary.items() if k.startswith("1099") and k != "1099-SSA")
            if other_1099 > 0 and ssa_count == 0:
                ssa_display = f"({other_1099}) 1099"
            
            ti_rows.append({
                "row": len(ti_rows) + 9,  # Start at row 9 like the sheet
                "taxPeriod": year.get("year"),
                "returnFiled": "Filed" if year.get("return_filed") else "Unfiled",
                "filingStatus": year.get("filing_status") or "",
                "returnFiledDate": year.get("return_filed_date"),
                "currentBalance": current_balance,
                "calculatedAccountBalance": float(year.get("calculated_account_balance", 0) or 0),
                "calculatedTaxLiability": float(year.get("calculated_tax_liability", 0) or 0),
                "calculatedAgi": float(year.get("calculated_agi", 0) or 0),
                "csedDate": year.get("base_csed_date"),
                "projectedBalance": projected_balance,
                "reason": reason,
                "status": status,
                "levyStatus": levy_status,
                "lienFiled": "Yes" if lien_filed else "No",
                "examAurAnalysis": "Yes" if exam_aur_analysis else "No",
                "aurProjected": float(aur_projected),
                "wageIncomeW2": w2_display,
                "wageIncome1099": ssa_display,
                "wageIncomeInfo": wage_income_summary,  # JSON object with summary
                "wageIncomeSummary": ", ".join([
                    f"{k}: {v['count']}" 
                    for k, v in wage_income_summary.items()
                ]) if wage_income_summary else "",
                "notes": year.get("notes") or "",
                # New AT record fields
                "owner": year.get("owner") or "",
                "sourceFile": year.get("source_file") or "",
                "taxableIncome": float(year.get("taxable_income", 0) or 0),
                "taxPerReturn": float(year.get("tax_per_return", 0) or 0),
                "accruedInterest": float(year.get("accrued_interest", 0) or 0),
                "accruedPenalty": float(year.get("accrued_penalty", 0) or 0),
                # WI to TI transfer values (Q:T columns)
                "tpIncome": tp_income,
                "tpWithholding": tp_withholding,
                "spouseIncome": spouse_income,
                "spouseWithholding": spouse_withholding,
            })
        
        print(f"[TABS] Tax Investigation - Returning {len(ti_rows)} rows")
        
        return {"data": ti_rows, "totalRows": len(ti_rows)}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in tax-investigation: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/at-raw-data/{case_id}")
async def get_at_raw_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get AT Raw Data tab
    Transforms: account_activity -> AT format
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years first to get their IDs
        tax_years_response = supabase.table("tax_years").select("id, year, filing_status").eq("case_id", case_uuid).execute()
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        tax_year_map = {ty["id"]: ty for ty in tax_years_response.data}
        
        # Get account activity for all tax years
        activity_data = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                activity_response = supabase.table("account_activity").select("*").eq("tax_year_id", ty_id).order("activity_date", desc=True).execute()
                for act in activity_response.data:
                    # Add tax year info
                    ty_info = tax_year_map.get(ty_id, {})
                    act["tax_years"] = ty_info
                    activity_data.append(act)
        
        activity_response_data = activity_data
        
        # Get case/client info
        case_info = supabase.table("cases").select("*, clients(*)").eq("id", case_uuid).single().execute()
        primary_ssn = case_info.data.get("clients", {}).get("ssn", "") if case_info.data.get("clients") else ""
        
        print(f"[TABS] AT Raw Data - Found {len(activity_response_data)} activity records")
        
        # Transform to AT format
        at_data = []
        for record in activity_response_data:
            tax_year = record.get("tax_years", {})
            at_data.append({
                "responseDate": record.get("activity_date"),
                "form": "1040",
                "period": tax_year.get("year"),
                "primary": primary_ssn or case_id,
                "secondary": "",
                "code": record.get("irs_transaction_code"),
                "explanation": record.get("description") or record.get("explanation", ""),
                "date": record.get("activity_date"),
                "amount": record.get("amount", 0),
                "isLevy": record.get("is_levy", False),
                "isGarnishment": record.get("is_garnishment", False),
                "isAur": record.get("is_aur", False),
            })
        
        print(f"[TABS] AT Raw Data - Returning {len(at_data)} rows")
        
        return {"data": at_data, "totalRows": len(at_data)}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in at-raw-data: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/wi-raw-data/{case_id}")
async def get_wi_raw_data(
    case_id: str,
    year: str = None,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get WI Raw Data tab
    Transforms: income_documents -> WI format, grouped by form type
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years first
        tax_years_response = supabase.table("tax_years").select("id, year").eq("case_id", case_uuid).execute()
        
        if year:
            # Filter by year
            year_int = int(year) if len(year) == 4 else 2000 + int(year)
            tax_year_ids = [ty["id"] for ty in tax_years_response.data if ty["year"] == year_int]
        else:
            tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        
        # Get income documents for those tax years
        wi_data = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                query = supabase.table("income_documents").select("*").eq("tax_year_id", ty_id)
                doc_response = query.order("document_type").order("gross_amount", desc=True).execute()
                wi_data.extend(doc_response.data)
        
        # Group by form type and extract data from fields JSONB
        grouped = {}
        for doc in wi_data:
            fields = doc.get("fields", {}) or {}
            payer_ein = fields.get("payer_ein") or fields.get("ein") or "Unknown"
            key = f"{doc.get('document_type', 'Unknown')}-{payer_ein}"
            if key not in grouped:
                # Get tax year from tax_year_id
                tax_year_id = doc.get("tax_year_id")
                tax_year_obj = next((ty for ty in tax_years_response.data if ty["id"] == tax_year_id), None)
                
                grouped[key] = {
                    "formType": doc.get("document_type"),
                    "payerEin": payer_ein,
                    "payerName": fields.get("payer_name") or fields.get("name") or "",
                    "ssn": fields.get("recipient_ssn") or fields.get("ssn") or "",
                    "count": 0,
                    "totalIncome": 0,
                    "totalWithholding": 0,
                    "category": doc.get("calculated_category"),
                    "partOfProjection": doc.get("include_in_projection", False),
                    "taxYear": tax_year_obj.get("year") if tax_year_obj else None,
                }
            grouped[key]["count"] += 1
            grouped[key]["totalIncome"] += float(doc.get("gross_amount", 0) or 0)
            grouped[key]["totalWithholding"] += float(doc.get("federal_withholding", 0) or 0)
        
        return {"data": list(grouped.values()), "totalRows": len(grouped)}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/tax-projection/{case_id}")
async def get_tax_projection_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Tax Projection tab
    Transforms: tax_projections + income_documents -> projection format
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get projections
        projections_response = supabase.table("tax_projections").select("*").eq("case_id", case_uuid).order("tax_period", desc=True).execute()
        
        # Get tax years first
        tax_years_response = supabase.table("tax_years").select("id, year").eq("case_id", case_uuid).execute()
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        
        # Get income documents for those tax years
        income_data = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                income_response = supabase.table("income_documents").select("*").eq("tax_year_id", ty_id).eq("include_in_projection", True).execute()
                income_data.extend(income_response.data)
        
        # Transform
        projection_data = []
        for proj in projections_response.data:
            tax_year = proj.get("tax_period")
            # Get tax_year_id for this year
            tax_year_obj = next((ty for ty in tax_years_response.data if ty["year"] == tax_year), None)
            if tax_year_obj:
                year_income = [i for i in income_data if i.get("tax_year_id") == tax_year_obj["id"]]
            else:
                year_income = []
            
            # Calculate TP vs Spouse income from fields JSONB
            tp_income = 0
            spouse_income = 0
            tp_withholding = 0
            spouse_withholding = 0
            
            for i in year_income:
                fields = i.get("fields", {}) or {}
                taxpayer_type = fields.get("taxpayer_type") or "primary"  # Default to primary
                amount = float(i.get("gross_amount", 0) or 0)
                withholding = float(i.get("federal_withholding", 0) or 0)
                
                if taxpayer_type == "spouse":
                    spouse_income += amount
                    spouse_withholding += withholding
                else:
                    tp_income += amount
                    tp_withholding += withholding
            
            projection_data.append({
                "taxPeriod": tax_year,
                "tpIncome": proj.get("tp_wages") or tp_income,
                "tpWithholding": proj.get("tp_wages_withholding") or tp_withholding,
                "spouseIncome": proj.get("spouse_wages") or spouse_income,
                "spouseWithholding": proj.get("spouse_withholding") or spouse_withholding,
                "combinedIncome": proj.get("combined_income", 0),
                "projectedTax": proj.get("projected_tax", 0),
                "projectedRefundOrOwed": proj.get("projected_refund_or_owed", 0),
            })
        
        return {"data": projection_data, "totalRows": len(projection_data)}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/levy-garnishment/{case_id}")
async def get_levy_garnishment_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Levy/Garnishment tab
    Filters: account_activity where codes indicate levy (668, 669, 670, 971, 972, 973)
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        levy_codes = ["668", "669", "670", "971", "972", "973"]
        
        # Get tax years first
        tax_years_response = supabase.table("tax_years").select("id, year").eq("case_id", case_uuid).execute()
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        tax_year_map = {ty["id"]: ty for ty in tax_years_response.data}
        
        # Get levy activity for all tax years
        levy_activities = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                levy_response = supabase.table("account_activity").select("*").eq("tax_year_id", ty_id).in_("irs_transaction_code", levy_codes).order("activity_date", desc=True).execute()
                for act in levy_response.data:
                    # Add tax year info
                    ty_info = tax_year_map.get(ty_id, {})
                    act["tax_years"] = ty_info
                    levy_activities.append(act)
        
        levy_result = []
        for activity in levy_activities:
            tax_year = activity.get("tax_years", {})
            levy_type = "Garnishment" if activity.get("irs_transaction_code") in ["668", "669", "670"] else "Levy"
            
            levy_result.append({
                "taxPeriod": tax_year.get("year"),
                "code": activity.get("irs_transaction_code"),
                "description": activity.get("description") or activity.get("explanation", ""),
                "levyType": levy_type,
                "date": activity.get("activity_date"),
                "amount": activity.get("amount", 0),
            })
        
        return {"data": levy_result, "totalRows": len(levy_result)}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/aur-analysis/{case_id}")
async def get_aur_analysis_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get AUR Analysis tab
    Filters: account_activity where codes/description indicate AUR
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years first
        tax_years_response = supabase.table("tax_years").select("id, year, filing_status, return_filed").eq("case_id", case_uuid).execute()
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        tax_year_map = {ty["id"]: ty for ty in tax_years_response.data}
        
        # Get AUR activity for all tax years
        aur_data = []
        if tax_year_ids:
            for ty_id in tax_year_ids:
                aur_response = supabase.table("account_activity").select("*").eq("tax_year_id", ty_id).order("activity_date", desc=True).execute()
                for act in aur_response.data:
                    # Add tax year info
                    ty_info = tax_year_map.get(ty_id, {})
                    act["tax_years"] = ty_info
                    aur_data.append(act)
        
        # Filter for AUR indicators
        aur_result = []
        for activity in aur_data:
            code = str(activity.get("irs_transaction_code", "")).upper()
            description = str(activity.get("description") or activity.get("explanation", "")).upper()
            
            # Check if it's AUR-related
            is_aur = (
                activity.get("is_aur", False) or
                "AUR" in code or
                "AUR" in description or
                "AUTOMATED UNDERREPORTER" in description or
                "UNDERREPORTER" in description
            )
            
            if is_aur:
                tax_year = activity.get("tax_years", {})
                aur_result.append({
                    "taxPeriod": tax_year.get("year"),
                    "filingStatus": tax_year.get("filing_status"),
                    "filedStatus": "Filed" if tax_year.get("return_filed") else "Unfiled",
                    "aurIndicator": activity.get("irs_transaction_code"),
                    "description": activity.get("description") or activity.get("explanation", ""),
                    "date": activity.get("activity_date"),
                    "action": "Review and respond",
                })
        
        return {"data": aur_result, "totalRows": len(aur_result)}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/resolution-options/{case_id}")
async def get_resolution_options_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Resolution Options tab data
    Includes ResoOptionsPatch links to Logiqs Raw Data
    
    ResoOptionsPatch macro links (from macros.gs:277-302):
    - D184: 'Logiqs Raw Data'!C61
    - D185: 'logiqs raw data'!C76
    - D186: SUM('logiqs raw data'!AL7:AL8)
    - E186: SUM('logiqs raw data'!AK7:AK8)
    - D187: 'logiqs raw data'!AL5
    - E188: 'logiqs raw data'!AL4
    - D189: 'logiqs raw data'!B79
    - D190: 'logiqs raw data'!C80
    - D194: 'logiqs raw data'!B87
    - D195: 'logiqs raw data'!B88
    - D196: 'logiqs raw data'!B90
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get resolution options
        resolution_response = supabase.table("resolution_options").select("*").eq("case_id", case_uuid).limit(1).execute()
        resolution_data = resolution_response.data[0] if resolution_response.data else {}
        
        # Get Logiqs Raw Data from database (stored from interview endpoint)
        logiqs_raw_response = supabase.table("logiqs_raw_data").select("*").eq("case_id", case_uuid).limit(1).execute()
        logiqs_raw_data = logiqs_raw_response.data[0] if logiqs_raw_response.data else {}
        
        # Fallback to case metadata if database doesn't have it yet
        if not logiqs_raw_data:
            case_full = supabase.table("cases").select("*").eq("id", case_uuid).single().execute()
            case_metadata = case_full.data.get("metadata", {}) or {}
            logiqs_raw_data = case_metadata.get("logiqs_raw_data", {}) or {}
        
        # ResoOptionsPatch field mappings
        # These replicate the cell references from the macro
        reso_patch_fields = {
            "d184": logiqs_raw_data.get("c61") or resolution_data.get("field_d184") or "",
            "d185": logiqs_raw_data.get("c76") or resolution_data.get("field_d185") or "",
            "d186": float(logiqs_raw_data.get("al7", 0) or 0) + float(logiqs_raw_data.get("al8", 0) or 0) or resolution_data.get("field_d186") or 0,
            "e186": float(logiqs_raw_data.get("ak7", 0) or 0) + float(logiqs_raw_data.get("ak8", 0) or 0) or resolution_data.get("field_e186") or 0,
            "d187": logiqs_raw_data.get("al5") or resolution_data.get("field_d187") or "",
            "e188": logiqs_raw_data.get("al4") or resolution_data.get("field_e188") or "",
            "d189": logiqs_raw_data.get("b79") or resolution_data.get("field_d189") or "",
            "d190": logiqs_raw_data.get("c80") or resolution_data.get("field_d190") or "",
            "d194": logiqs_raw_data.get("b87") or resolution_data.get("field_d194") or "",
            "d195": logiqs_raw_data.get("b88") or resolution_data.get("field_d195") or "",
            "d196": logiqs_raw_data.get("b90") or resolution_data.get("field_d196") or "",
        }
        
        # Build complete resolution options data
        resolution_options_data = {
            # Calculated resolution options
            "installmentAgreement": {
                "eligible": resolution_data.get("ia_eligible", False),
                "monthlyPayment": float(resolution_data.get("ia_monthly_payment", 0) or 0),
                "termMonths": resolution_data.get("ia_term_months"),
            },
            "offerInCompromise": {
                "eligible": resolution_data.get("oic_eligible", False),
                "offerAmount": float(resolution_data.get("oic_offer_amount", 0) or 0),
                "rcp": float(resolution_data.get("oic_rcp", 0) or 0),
            },
            "currentlyNotCollectible": {
                "eligible": resolution_data.get("cnc_eligible", False),
            },
            # ResoOptionsPatch linked fields (from Logiqs Raw Data)
            "resoPatchFields": reso_patch_fields,
            # Additional data
            "totalTaxLiability": float(resolution_data.get("total_tax_liability", 0) or 0),
            "disposableIncomeMonthly": float(resolution_data.get("disposable_income_monthly", 0) or 0),
            "assetEquity": float(resolution_data.get("asset_equity", 0) or 0),
            "filingStatus": resolution_data.get("filing_status", ""),
            "monthsRemainingCsed": resolution_data.get("months_remaining_csed"),
        }
        
        return {"data": resolution_options_data}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in resolution-options: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/logiqs-upload/{case_id}")
async def get_logiqs_upload_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Logiqs Upload tab data
    Formats data for Logiqs TPS API upload
    
    Columns:
    - TI Rep (UDF13): User input
    - Tax Liability (UDF29): From Tax Investigation tab (sum of all years)
    - Total Assigned Fees: Calculated from services
    - Upsale Pricing Agent (UDF73): User input
    - Upsale Complete Date (UDF28): User input
    - Complexity Score (UDF91): Calculated
    - Assigned SO (UDF53): User input
    - Services (ServiceID1-7): Selected services
    """
    try:
        case_response = supabase.table("cases").select("id, case_number").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id, case_number").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years to calculate total tax liability
        tax_years_response = supabase.table("tax_years").select(
            "id, year, calculated_tax_liability"
        ).eq("case_id", case_uuid).execute()
        
        # Calculate total tax liability (sum across all years)
        total_tax_liability = sum(
            float(ty.get("calculated_tax_liability", 0) or 0)
            for ty in tax_years_response.data
        )
        
        # Get resolution options for case-level data
        resolution_response = supabase.table("resolution_options").select("*").eq("case_id", case_uuid).limit(1).execute()
        resolution_data = resolution_response.data[0] if resolution_response.data else {}
        
        # Get case metadata for user input fields
        case_full = supabase.table("cases").select("*").eq("id", case_uuid).single().execute()
        case_metadata = case_full.data.get("metadata", {}) or {}
        
        # Build Logiqs Upload data structure
        logiqs_data = {
            "tiRep": case_metadata.get("ti_rep") or resolution_data.get("ti_rep") or "",
            "taxLiability": total_tax_liability,
            "totalAssignedFees": float(resolution_data.get("total_assigned_fees", 0) or 0),
            "upsalePricingAgent": case_metadata.get("upsale_pricing_agent") or resolution_data.get("upsale_pricing_agent") or "",
            "upsaleCompleteDate": case_metadata.get("upsale_complete_date") or resolution_data.get("upsale_complete_date"),
            "complexityScore": int(resolution_data.get("complexity_score", 0) or 0),
            "assignedSO": case_metadata.get("assigned_so") or resolution_data.get("assigned_so") or "",
            "services": case_metadata.get("services", []) or resolution_data.get("services", []),
            # Additional fields for API payload
            "caseId": case_id,
            "caseUuid": str(case_uuid),
        }
        
        return {"data": logiqs_data}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in logiqs-upload: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/interest-calculator/{case_id}")
async def get_interest_calculator_data(
    case_id: str,
    annual_rate: float = 0.08,
    include_schedules: bool = False,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Daily Interest Calculator and IA Payment Calculator data
    
    Returns:
    - Daily Interest Calculator (total debt, rates, daily/monthly/yearly charges)
    - IA Payment Calculator (total balance, POIC, RCP OIC, months remaining, IA potential)
    - Accumulated Interest Table by tax year (TI Sample table)
    - Monthly/Daily Schedules (if include_schedules=true)
    """
    try:
        from app.services.interest_calculator import calculate_interest_and_ia
        from decimal import Decimal
        
        result = await calculate_interest_and_ia(
            supabase,
            case_id,
            Decimal(str(annual_rate))
        )
        
        # Optionally include stored schedules from database
        if include_schedules:
            case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
            if not case_response.data:
                case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
            if case_response.data:
                case_uuid = case_response.data[0]["id"]
                
                # Get tax years
                tax_years_response = supabase.table("tax_years").select("id, year").eq(
                    "case_id", case_uuid
                ).execute()
                
                # Get monthly schedules
                monthly_schedules = {}
                daily_schedules = {}
                
                for ty in tax_years_response.data:
                    ty_id = ty["id"]
                    year = ty["year"]
                    
                    # Get monthly schedule
                    monthly_response = supabase.table("interest_penalty_monthly_schedule").select(
                        "*"
                    ).eq("tax_year_id", ty_id).order("period").execute()
                    
                    if monthly_response.data:
                        monthly_schedules[year] = monthly_response.data
                    
                    # Get daily schedule (limit to recent months to avoid huge payloads)
                    daily_response = supabase.table("interest_penalty_daily_schedule").select(
                        "*"
                    ).eq("tax_year_id", ty_id).gte(
                        "period", (datetime.now() - timedelta(days=365)).isoformat()
                    ).order("period").execute()
                    
                    if daily_response.data:
                        daily_schedules[year] = daily_response.data
                
                result["monthly_schedules"] = monthly_schedules
                result["daily_schedules"] = daily_schedules
        
        return {"data": result}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in interest-calculator: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/validate-mapping/{case_id}")
async def validate_data_mapping(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Validate that all fields from tiparser are correctly mapped to database
    
    Compares tiparser response to database records and reports:
    - Missing fields in database
    - Missing records
    - Field mismatches
    
    This helps identify mapping issues automatically.
    """
    try:
        from app.services.mapping_validator import validate_mapping
        
        result = await validate_mapping(supabase, case_id)
        
        return {"data": result}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in validate-mapping: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/logiqs-raw-data/{case_id}")
async def get_logiqs_raw_data(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get Logiqs Raw Data tab data
    Returns interview data that populates the "Logiqs Raw Data" tab
    
    This data comes from the CaseHelper interview endpoint and is stored in the logiqs_raw_data table.
    Cell mappings match the macros.gs ResoOptionsPatch references.
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get Logiqs Raw Data from database
        logiqs_response = supabase.table("logiqs_raw_data").select("*").eq("case_id", case_uuid).limit(1).execute()
        
        if not logiqs_response.data:
            # Return empty structure if no data exists
            return {
                "data": {
                    "case_id": case_uuid,
                    "cells": {
                        "c61": "",
                        "c76": "",
                        "c80": "",
                        "b79": "",
                        "b87": "",
                        "b88": "",
                        "b90": "",
                        "al4": "",
                        "al5": "",
                        "al7": 0,
                        "al8": 0,
                        "ak7": 0,
                        "ak8": 0,
                    },
                    "raw_response": {},
                    "extracted_at": None,
                }
            }
        
        logiqs_data = logiqs_response.data[0]
        
        # Return structured data matching the cell references
        return {
            "data": {
                "case_id": case_uuid,
                "cells": {
                    "c61": logiqs_data.get("c61") or "",
                    "c76": logiqs_data.get("c76") or "",
                    "c80": logiqs_data.get("c80") or "",
                    "b79": logiqs_data.get("b79") or "",
                    "b87": logiqs_data.get("b87") or "",
                    "b88": logiqs_data.get("b88") or "",
                    "b90": logiqs_data.get("b90") or "",
                    "al4": logiqs_data.get("al4") or "",
                    "al5": logiqs_data.get("al5") or "",
                    "al7": float(logiqs_data.get("al7", 0) or 0),
                    "al8": float(logiqs_data.get("al8", 0) or 0),
                    "ak7": float(logiqs_data.get("ak7", 0) or 0),
                    "ak8": float(logiqs_data.get("ak8", 0) or 0),
                },
                "raw_response": logiqs_data.get("raw_response") or {},
                "extracted_at": logiqs_data.get("extracted_at"),
            }
        }
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[TABS] ERROR in logiqs-raw-data: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/verify/{case_id}")
async def verify_data_mapping(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Verify data exists in our schema and can be mapped to tabs
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Check all tables
        tax_years = supabase.table("tax_years").select("id").eq("case_id", case_uuid).execute()
        account_activity = supabase.table("account_activity").select("id").eq("case_id", case_uuid).execute()
        income_documents = supabase.table("income_documents").select("id").eq("case_id", case_uuid).execute()
        tax_projections = supabase.table("tax_projections").select("id").eq("case_id", case_uuid).execute()
        
        # Check TRT and Logiqs Raw Data
        trt_records = supabase.table("trt_records").select("id").eq("case_id", case_uuid).execute()
        logiqs_raw_data = supabase.table("logiqs_raw_data").select("id").eq("case_id", case_uuid).execute()
        
        # Try resolution_calculations (may not exist)
        resolution_calculations = None
        try:
            resolution_calculations = supabase.table("resolution_calculations").select("id").eq("case_id", case_uuid).execute()
        except:
            pass
        
        return {
            "case_id": case_uuid,
            "has_tax_years": len(tax_years.data) > 0,
            "tax_years_count": len(tax_years.data),
            "has_at_data": len(account_activity.data) > 0,
            "at_data_count": len(account_activity.data),
            "has_wi_data": len(income_documents.data) > 0,
            "wi_data_count": len(income_documents.data),
            "has_projections": len(tax_projections.data) > 0,
            "projections_count": len(tax_projections.data),
            "has_trt_data": len(trt_records.data) > 0,
            "trt_data_count": len(trt_records.data),
            "has_logiqs_raw_data": len(logiqs_raw_data.data) > 0,
            "has_resolution": resolution_calculations and len(resolution_calculations.data) > 0,
            "resolution_count": len(resolution_calculations.data) if resolution_calculations else 0,
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

