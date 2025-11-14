"""
Complete case analysis endpoints
Returns integrated analysis for smart dashboard
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import Dict, Any
from pydantic import BaseModel
from supabase import Client

from app.database import get_supabase_client

router = APIRouter()


def build_analysis_manually(supabase: Client, case_uuid: str) -> Dict[str, Any]:
    """Build analysis response manually when function doesn't exist"""
    # Get tax years
    tax_years_response = supabase.table("tax_years").select("*").eq("case_id", case_uuid).execute()
    tax_years = []
    
    for ty in tax_years_response.data:
        # Check for levy/garnishment/AUR
        account_activity = supabase.table("account_activity").select("irs_transaction_code, explanation").eq("tax_year_id", ty["id"]).execute()
        
        has_levy = any(
            code in ["668", "669", "670", "971", "972", "973"] 
            for code in [a.get("irs_transaction_code", "") for a in account_activity.data]
        )
        has_garnishment = any(
            code in ["668", "669", "670"] 
            for code in [a.get("irs_transaction_code", "") for a in account_activity.data]
        )
        has_aur = any(
            "AUR" in str(a.get("irs_transaction_code", "")) or "AUR" in str(a.get("explanation", ""))
            for a in account_activity.data
        )
        
        # Get income documents summary
        income_docs = supabase.table("income_documents").select("document_type, gross_amount, federal_withholding").eq("tax_year_id", ty["id"]).execute()
        
        wage_summary = {}
        for doc in income_docs.data:
            doc_type = doc.get("document_type", "Unknown")
            if doc_type not in wage_summary:
                wage_summary[doc_type] = {"document_type": doc_type, "count": 0, "total_income": 0, "total_withholding": 0}
            wage_summary[doc_type]["count"] += 1
            wage_summary[doc_type]["total_income"] += float(doc.get("gross_amount", 0) or 0)
            wage_summary[doc_type]["total_withholding"] += float(doc.get("federal_withholding", 0) or 0)
        
        tax_years.append({
            "year": ty.get("year"),
            "return_filed": ty.get("return_filed"),
            "filing_status": ty.get("filing_status"),
            "balance": ty.get("calculated_account_balance", 0),
            "tax_liability": ty.get("calculated_tax_liability", 0),
            "agi": ty.get("calculated_agi", 0),
            "csed_date": ty.get("base_csed_date"),
            "reason": ty.get("reason"),
            "status": ty.get("status"),
            "levy_status": ty.get("levy_status"),
            "lien_filed": ty.get("lien_filed", False),
            "projected_balance": ty.get("projected_balance", 0),
            "exam_aur_analysis": ty.get("exam_aur_analysis", False),
            "aur_projected": ty.get("aur_projected", 0),
            "notes": ty.get("notes"),
            "has_levy": has_levy,
            "has_garnishment": has_garnishment,
            "has_aur": has_aur,
            "wage_income_summary": list(wage_summary.values()) if wage_summary else []
        })
    
    # Get total liability
    total_liability = sum(float(ty.get("calculated_account_balance", 0) or 0) for ty in tax_years_response.data)
    
    # Get projections
    projections_response = supabase.table("tax_projections").select("*").eq("case_id", case_uuid).execute()
    projections = [
        {
            "tax_period": p.get("tax_period"),
            "combined_income": p.get("combined_income", 0),
            "projected_tax": p.get("projected_tax", 0),
            "projected_refund_or_owed": p.get("projected_refund_or_owed", 0)
        }
        for p in projections_response.data
    ]
    
    # Get resolution options (table may not exist yet)
    resolution_options = None
    try:
        resolution_response = supabase.table("resolution_calculations").select("*").eq("case_id", case_uuid).limit(1).execute()
        if resolution_response.data:
            rc = resolution_response.data[0]
            resolution_options = {
                "ia_monthly_payment": rc.get("ia_monthly_payment"),
                "ia_term_months": rc.get("ia_term_months"),
                "ia_qualifies": rc.get("ia_qualifies", False),
                "ia_total_cost": rc.get("ia_total_cost"),
                "oic_offer_amount": rc.get("oic_offer_amount"),
                "oic_savings": rc.get("oic_savings"),
                "oic_qualifies": rc.get("oic_qualifies", False),
                "cnc_qualifies": rc.get("cnc_qualifies", False),
                "recommended_option": rc.get("recommended_option"),
                "recommendation_reason": rc.get("recommendation_reason")
            }
    except Exception:
        # Table doesn't exist yet - that's okay
        pass
    
    # Get issues
    issues = []
    for ty in tax_years_response.data:
        account_activity = supabase.table("account_activity").select("irs_transaction_code").eq("tax_year_id", ty["id"]).execute()
        has_levy = any(
            code in ["668", "669", "670", "971", "972", "973"] 
            for code in [a.get("irs_transaction_code", "") for a in account_activity.data]
        )
        if has_levy:
            issues.append({
                "type": "LEVY",
                "severity": "HIGH",
                "year": ty.get("year"),
                "action": "Release needed before resolution"
            })
    
    return {
        "case_id": case_uuid,
        "taxYears": sorted(tax_years, key=lambda x: x.get("year", 0), reverse=True),
        "total_liability": total_liability,
        "projections": projections,
        "resolution_options": resolution_options,
        "issues": issues
    }


class RecalculateRequest(BaseModel):
    monthly_income: float
    monthly_expenses: float
    asset_equity: float = 0


@router.get("/complete/{case_id}")
async def get_complete_analysis(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get complete case analysis - everything in one call
    Returns: tax years, projections, resolution options, issues
    """
    try:
        # First, get case UUID if case_id is a case_number
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        
        if not case_response.data:
            # Try as UUID
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        
        case_uuid = case_response.data[0]["id"]
        
        # Try to call the Supabase function, fallback to manual query if it doesn't exist
        try:
            result = supabase.rpc("analyze_case_complete", {"p_case_id": case_uuid}).execute()
            
            if result.data and "error" in result.data:
                raise HTTPException(status_code=404, detail=result.data["error"])
            
            return result.data or {}
        except Exception as e:
            error_str = str(e)
            # If function doesn't exist, build response manually
            if "does not exist" in error_str or "404" in error_str or "PGRST202" in error_str:
                # Fallback: Build the response manually
                return build_analysis_manually(supabase, case_uuid)
            else:
                raise HTTPException(status_code=500, detail=str(e))
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/recalculate/{case_id}")
async def recalculate_resolution_options(
    case_id: str,
    request: RecalculateRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Recalculate resolution options with new financial inputs
    Returns updated resolution calculations
    """
    try:
        # Get case UUID
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        
        case_uuid = case_response.data[0]["id"]
        
        # Get total liability
        tax_years_response = supabase.table("tax_years").select("calculated_account_balance").eq("case_id", case_uuid).execute()
        total_liability = sum(float(ty.get("calculated_account_balance", 0) or 0) for ty in tax_years_response.data)
        
        # Calculate disposable income
        disposable_income = request.monthly_income - request.monthly_expenses
        
        # Calculate IA (Installment Agreement)
        # IA payment = disposable income or minimum payment (whichever is higher)
        # Minimum payment is typically total liability / 72 months (6 years max)
        min_payment = total_liability / 72 if total_liability > 0 else 0
        ia_monthly_payment = max(disposable_income * 0.5, min_payment)  # Can't exceed 50% of disposable
        ia_term_months = int(total_liability / ia_monthly_payment) if ia_monthly_payment > 0 else 0
        ia_qualifies = disposable_income > 0 and ia_term_months <= 72
        ia_total_cost = ia_monthly_payment * ia_term_months if ia_qualifies else total_liability
        
        # Calculate OIC (Offer in Compromise)
        # OIC = Asset Equity + (Disposable Income * 12 months) + Future Income Potential
        future_income_potential = disposable_income * 12  # 12 months of disposable income
        oic_rcp = request.asset_equity + future_income_potential
        oic_offer_amount = oic_rcp if oic_rcp > 0 else 0
        oic_savings = total_liability - oic_offer_amount if oic_offer_amount < total_liability else 0
        oic_qualifies = oic_offer_amount < total_liability * 0.5  # Must be less than 50% of liability
        
        # Calculate CNC (Currently Not Collectible)
        cnc_monthly_disposable = disposable_income
        cnc_qualifies = disposable_income <= 0  # No disposable income means CNC
        cnc_revisit_date = None  # Would be calculated based on when income might change
        
        # Determine best recommendation
        recommended_option = None
        recommendation_reason = ""
        
        if cnc_qualifies:
            recommended_option = "CNC"
            recommendation_reason = "No disposable income - currently not collectible"
        elif oic_qualifies and oic_savings > ia_total_cost:
            recommended_option = "OIC"
            recommendation_reason = f"OIC saves ${oic_savings:,.2f} compared to IA"
        elif ia_qualifies:
            recommended_option = "IA"
            recommendation_reason = f"Installment agreement at ${ia_monthly_payment:,.2f}/month for {ia_term_months} months"
        else:
            recommendation_reason = "Review all options with client"
        
        # Upsert resolution calculations
        calc_data = {
            "case_id": case_uuid,
            "monthly_income": request.monthly_income,
            "monthly_expenses": request.monthly_expenses,
            "asset_equity": request.asset_equity,
            "ia_monthly_payment": ia_monthly_payment,
            "ia_term_months": ia_term_months,
            "ia_qualifies": ia_qualifies,
            "ia_total_cost": ia_total_cost,
            "oic_rcp": oic_rcp,
            "oic_offer_amount": oic_offer_amount,
            "oic_savings": oic_savings,
            "oic_qualifies": oic_qualifies,
            "cnc_monthly_disposable": cnc_monthly_disposable,
            "cnc_qualifies": cnc_qualifies,
            "recommended_option": recommended_option,
            "recommendation_reason": recommendation_reason,
        }
        
        # Check if exists
        existing = supabase.table("resolution_calculations").select("id").eq("case_id", case_uuid).execute()
        
        if existing.data:
            result = supabase.table("resolution_calculations").update(calc_data).eq("case_id", case_uuid).execute()
        else:
            result = supabase.table("resolution_calculations").insert(calc_data).execute()
        
        return result.data[0] if result.data else calc_data
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

