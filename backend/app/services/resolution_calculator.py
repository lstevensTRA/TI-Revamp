"""
Tax Resolution Calculator
Determines best resolution strategy (OIC, CNC, IA, PPIA) based on client profile
Includes cost-of-inaction analysis
"""

from decimal import Decimal
from typing import Dict, Any, Optional
from datetime import date, datetime, timedelta
from supabase import Client


def calculate_oic(
    total_liability: Decimal,
    monthly_di: Decimal,
    asset_equity: Decimal,
    months_to_csed: int
) -> Dict[str, Any]:
    """
    Calculate Offer in Compromise (OIC) analysis
    
    RCP = Future Income (max 60 months) + Quick Sale Value (80% of assets)
    Qualifies if RCP < Total Liability
    """
    # Future income calculation (max 60 months, or 48 if CSED is closer)
    future_income_months = min(60, max(48, months_to_csed)) if months_to_csed else 60
    future_income = monthly_di * Decimal(str(future_income_months))
    
    # Quick sale value (80% of asset equity)
    quick_sale_value = asset_equity * Decimal("0.8")
    
    # Reasonable Collection Potential
    rcp = future_income + quick_sale_value
    
    # Minimum offer is $200
    offer_amount = max(rcp, Decimal("200"))
    
    # Calculate savings
    savings_amount = total_liability - offer_amount
    savings_percentage = (savings_amount / total_liability * 100) if total_liability > 0 else 0
    
    qualifies = rcp < total_liability and monthly_di >= 0
    
    return {
        "qualifies": qualifies,
        "rcp": float(rcp),
        "offer_amount": float(offer_amount),
        "savings_amount": float(savings_amount) if savings_amount > 0 else 0,
        "savings_percentage": float(savings_percentage) if savings_percentage > 0 else 0,
        "future_income_months": future_income_months,
        "future_income": float(future_income),
        "quick_sale_value": float(quick_sale_value),
        "payment_options": {
            "lump_sum": float(offer_amount),
            "periodic": float(offer_amount * Decimal("1.1")),  # 10% higher for periodic
            "down_payment": float(offer_amount * Decimal("0.2"))
        }
    }


def calculate_cnc(
    monthly_di: Decimal,
    total_liability: Decimal
) -> Dict[str, Any]:
    """
    Calculate Currently Not Collectible (CNC) analysis
    
    Qualifies if monthly DI <= 0 or < $25
    """
    qualifies = monthly_di <= 0 or monthly_di < Decimal("25")
    
    # Estimate interest accrual over 2 years
    annual_interest_rate = Decimal("0.08")
    two_year_interest = total_liability * annual_interest_rate * Decimal("2")
    
    return {
        "qualifies": qualifies,
        "protection_period": "2-3 years typical",
        "interest_accrual_2yr": float(two_year_interest),
        "review_frequency": "Annual",
        "exit_strategy": "Re-evaluate when income increases",
        "monthly_di": float(monthly_di)
    }


def calculate_ia(
    total_liability: Decimal,
    monthly_di: Decimal,
    months_to_csed: int
) -> Dict[str, Any]:
    """
    Calculate Installment Agreement (IA) analysis
    
    Streamlined IA: Liability <= $50k and can pay in 72 months
    Regular IA: Can pay by CSED
    """
    streamlined = total_liability <= Decimal("50000")
    can_pay_in_72 = (monthly_di * Decimal("72")) >= total_liability if monthly_di > 0 else False
    can_pay_by_csed = (monthly_di * Decimal(str(months_to_csed))) >= total_liability if months_to_csed and monthly_di > 0 else False
    
    qualifies = can_pay_by_csed or can_pay_in_72
    
    # Determine type
    if streamlined and can_pay_in_72:
        ia_type = "Streamlined"
        payoff_months = 72
    elif can_pay_by_csed:
        ia_type = "Regular"
        payoff_months = min(72, months_to_csed) if months_to_csed else 72
    else:
        ia_type = "Not Qualified"
        payoff_months = 0
    
    # Calculate monthly payment
    if qualifies and payoff_months > 0:
        monthly_payment = total_liability / Decimal(str(payoff_months))
        # Ensure payment doesn't exceed disposable income
        if monthly_payment > monthly_di:
            monthly_payment = monthly_di
            payoff_months = int((total_liability / monthly_payment).to_integral_value()) + 1
    else:
        monthly_payment = Decimal("0")
    
    # Estimate total interest (simplified - assumes constant balance)
    annual_rate = Decimal("0.08")
    total_interest = total_liability * annual_rate * (Decimal(str(payoff_months)) / Decimal("12"))
    
    return {
        "qualifies": qualifies,
        "type": ia_type,
        "monthly_payment": float(monthly_payment),
        "payoff_months": payoff_months,
        "total_interest": float(total_interest),
        "total_cost": float(total_liability + total_interest),
        "streamlined_eligible": streamlined and can_pay_in_72
    }


def calculate_ppia(
    total_liability: Decimal,
    monthly_di: Decimal,
    months_to_csed: int
) -> Dict[str, Any]:
    """
    Calculate Partial Payment Installment Agreement (PPIA) analysis
    
    Qualifies if cannot pay full amount by CSED but has positive DI
    """
    if not months_to_csed or monthly_di <= 0:
        return {
            "qualifies": False,
            "monthly_payment": 0,
            "total_paid": 0,
            "amount_forgiven": 0
        }
    
    cannot_pay_full = (monthly_di * Decimal(str(months_to_csed))) < total_liability
    qualifies = monthly_di > 0 and cannot_pay_full
    
    if qualifies:
        monthly_payment = monthly_di
        total_paid = monthly_di * Decimal(str(months_to_csed))
        amount_forgiven = total_liability - total_paid
    else:
        monthly_payment = Decimal("0")
        total_paid = Decimal("0")
        amount_forgiven = Decimal("0")
    
    return {
        "qualifies": qualifies,
        "monthly_payment": float(monthly_payment),
        "total_paid": float(total_paid),
        "amount_forgiven": float(amount_forgiven) if amount_forgiven > 0 else 0,
        "forgiveness_percentage": float((amount_forgiven / total_liability * 100)) if total_liability > 0 and amount_forgiven > 0 else 0,
        "review_schedule": "Every 2 years"
    }


def calculate_cost_of_inaction(
    current_balance: Decimal,
    annual_interest_rate: Decimal = Decimal("0.08"),
    months: int = 60
) -> Dict[str, Any]:
    """
    Calculate cost of not acting over time
    
    Includes:
    - Compounding interest
    - Failure to Pay penalty (0.5% per month, max 25%)
    - Failure to File penalty (if applicable)
    """
    # Monthly interest rate
    monthly_interest_rate = annual_interest_rate / Decimal("12")
    
    # Failure to Pay penalty: 0.5% per month, max 25%
    ftp_penalty_rate = Decimal("0.005")
    max_ftp_penalty = current_balance * Decimal("0.25")
    ftp_penalty = min(current_balance * ftp_penalty_rate * Decimal(str(months)), max_ftp_penalty)
    
    # Calculate compound interest
    # Simplified: balance * (1 + monthly_rate)^months
    compound_factor = (Decimal("1") + monthly_interest_rate) ** months
    future_balance_with_interest = current_balance * compound_factor
    
    # Total with penalties
    total_balance = future_balance_with_interest + ftp_penalty
    
    # Monthly cost breakdown
    monthly_interest = current_balance * monthly_interest_rate
    monthly_penalty = current_balance * ftp_penalty_rate
    total_monthly_cost = monthly_interest + monthly_penalty
    
    # Projections for different time periods
    projections = {}
    for period_months in [6, 12, 24, 60]:
        period_factor = (Decimal("1") + monthly_interest_rate) ** period_months
        period_interest = current_balance * (period_factor - Decimal("1"))
        period_penalty = min(current_balance * ftp_penalty_rate * Decimal(str(period_months)), max_ftp_penalty)
        projections[f"{period_months}_months"] = float(current_balance + period_interest + period_penalty)
    
    return {
        "current_balance": float(current_balance),
        "projected_balance": {
            "six_months": projections["6_months"],
            "one_year": projections["12_months"],
            "two_years": projections["24_months"],
            "five_years": projections["60_months"]
        },
        "breakdown": {
            "principal_debt": float(current_balance),
            "accrued_interest": float(future_balance_with_interest - current_balance),
            "failure_to_pay_penalty": float(ftp_penalty),
            "failure_to_file_penalty": 0,  # Would need filing status
            "enforced_collection_costs": 0  # Variable
        },
        "monthly_cost": {
            "interest": float(monthly_interest),
            "penalty": float(monthly_penalty),
            "total": float(total_monthly_cost)
        },
        "collection_risks": {
            "wage_garnishment": {
                "risk": "High" if current_balance > Decimal("10000") else "Medium",
                "amount": float(current_balance * Decimal("0.25"))  # Up to 25% of wages
            },
            "bank_levy": {
                "risk": "High" if current_balance > Decimal("5000") else "Medium",
                "impact": "All funds in account up to debt amount"
            },
            "federal_tax_lien": {
                "active": current_balance > Decimal("10000"),
                "credit_impact": "Severe - affects credit score significantly"
            },
            "passport_revocation": current_balance > Decimal("62000")
        }
    }


def get_recommended_strategy(
    oic_analysis: Dict[str, Any],
    cnc_analysis: Dict[str, Any],
    ia_analysis: Dict[str, Any],
    ppia_analysis: Dict[str, Any],
    total_liability: Decimal
) -> str:
    """
    Determine recommended strategy based on priority algorithm
    
    Priority:
    1. OIC (if qualifies and saves significant amount)
    2. CNC (if qualifies and DI is negative/very low)
    3. PPIA (if qualifies and forgives significant amount)
    4. IA (if qualifies)
    """
    scores = {}
    
    # OIC score
    if oic_analysis["qualifies"]:
        scores["OIC"] = oic_analysis.get("savings_percentage", 0)
    else:
        scores["OIC"] = 0
    
    # CNC score
    if cnc_analysis["qualifies"]:
        # Higher score if DI is negative
        di = cnc_analysis.get("monthly_di", 0)
        scores["CNC"] = 90 if di < 0 else 70
    else:
        scores["CNC"] = 0
    
    # PPIA score
    if ppia_analysis["qualifies"]:
        forgiveness_pct = ppia_analysis.get("forgiveness_percentage", 0)
        scores["PPIA"] = 50 + (forgiveness_pct / 100 * 50)  # 50-100 range
    else:
        scores["PPIA"] = 0
    
    # IA score
    if ia_analysis["qualifies"]:
        scores["IA"] = 40
    else:
        scores["IA"] = 0
    
    # Return highest scoring strategy
    if not scores or max(scores.values()) == 0:
        return "IA"  # Default
    
    return max(scores, key=scores.get)


async def calculate_resolution_analysis(
    supabase: Client,
    case_id: str,
    total_liability: Optional[Decimal] = None,
    monthly_di: Optional[Decimal] = None,
    asset_equity: Optional[Decimal] = None,
    csed_date: Optional[date] = None,
    months_to_csed: Optional[int] = None
) -> Dict[str, Any]:
    """
    Main function to calculate comprehensive resolution analysis
    
    If parameters not provided, fetches from database
    """
    # Get case UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    if not case_response.data:
        case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
    if not case_response.data:
        raise ValueError(f"Case {case_id} not found")
    case_uuid = case_response.data[0]["id"]
    
    # Fetch data from database if not provided
    if total_liability is None:
        # Sum tax liability from tax_years
        tax_years_response = supabase.table("tax_years").select(
            "calculated_tax_liability, calculated_account_balance"
        ).eq("case_id", case_uuid).execute()
        total_liability = sum(
            Decimal(str(ty.get("calculated_account_balance", 0) or 0))
            for ty in tax_years_response.data
        )
    
    if monthly_di is None:
        # Get from resolution_options or di_calculations
        resolution_response = supabase.table("resolution_options").select(
            "disposable_income_monthly"
        ).eq("case_id", case_uuid).limit(1).execute()
        if resolution_response.data:
            monthly_di = Decimal(str(resolution_response.data[0].get("disposable_income_monthly", 0) or 0))
        else:
            monthly_di = Decimal("0")
    
    if asset_equity is None:
        # Get from resolution_options
        resolution_response = supabase.table("resolution_options").select(
            "asset_equity"
        ).eq("case_id", case_uuid).limit(1).execute()
        if resolution_response.data:
            asset_equity = Decimal(str(resolution_response.data[0].get("asset_equity", 0) or 0))
        else:
            asset_equity = Decimal("0")
    
    if months_to_csed is None or csed_date is None:
        # Calculate from tax_years
        tax_years_response = supabase.table("tax_years").select(
            "base_csed_date"
        ).eq("case_id", case_uuid).execute()
        
        earliest_csed = None
        for ty in tax_years_response.data:
            csed = ty.get("base_csed_date")
            if csed:
                if isinstance(csed, str):
                    csed = datetime.fromisoformat(csed.replace('Z', '+00:00')).date()
                elif isinstance(csed, datetime):
                    csed = csed.date()
                
                if not earliest_csed or csed < earliest_csed:
                    earliest_csed = csed
        
        if earliest_csed:
            csed_date = earliest_csed
            today = date.today()
            if csed_date > today:
                months_to_csed = ((csed_date.year - today.year) * 12) + (csed_date.month - today.month)
            else:
                months_to_csed = 0
        else:
            months_to_csed = 60  # Default estimate
    
    # Calculate all resolution options
    oic_analysis = calculate_oic(total_liability, monthly_di, asset_equity, months_to_csed or 60)
    cnc_analysis = calculate_cnc(monthly_di, total_liability)
    ia_analysis = calculate_ia(total_liability, monthly_di, months_to_csed or 60)
    ppia_analysis = calculate_ppia(total_liability, monthly_di, months_to_csed or 60)
    
    # Get recommended strategy
    recommended = get_recommended_strategy(
        oic_analysis, cnc_analysis, ia_analysis, ppia_analysis, total_liability
    )
    
    # Calculate cost of inaction
    cost_analysis = calculate_cost_of_inaction(total_liability)
    
    # Build comprehensive result
    result = {
        "client_profile": {
            "total_liability": float(total_liability),
            "monthly_disposable_income": float(monthly_di),
            "asset_equity": float(asset_equity),
            "csed_date": csed_date.isoformat() if csed_date else None,
            "months_to_csed": months_to_csed,
            "filing_compliance": True  # Would need to check from tax_years
        },
        "qualified_resolutions": {
            "oic": oic_analysis,
            "cnc": cnc_analysis,
            "ia": ia_analysis,
            "ppia": ppia_analysis
        },
        "recommended_strategy": recommended,
        "cost_to_act": cost_analysis
    }
    
    # Save to database
    try:
        supabase.table("resolution_analyses").insert({
            "case_id": case_uuid,
            "total_liability": float(total_liability),
            "monthly_disposable_income": float(monthly_di),
            "asset_equity": float(asset_equity),
            "csed_date": csed_date.isoformat() if csed_date else None,
            "months_to_csed": months_to_csed,
            "oic_qualified": oic_analysis["qualifies"],
            "oic_offer_amount": oic_analysis.get("offer_amount"),
            "oic_rcp": oic_analysis.get("rcp"),
            "oic_savings_amount": oic_analysis.get("savings_amount"),
            "oic_savings_percentage": oic_analysis.get("savings_percentage"),
            "cnc_qualified": cnc_analysis["qualifies"],
            "cnc_protection_period": cnc_analysis.get("protection_period"),
            "ia_qualified": ia_analysis["qualifies"],
            "ia_type": ia_analysis.get("type"),
            "ia_monthly_payment": ia_analysis.get("monthly_payment"),
            "ia_payoff_months": ia_analysis.get("payoff_months"),
            "ia_total_interest": ia_analysis.get("total_interest"),
            "ppia_qualified": ppia_analysis["qualifies"],
            "ppia_monthly_payment": ppia_analysis.get("monthly_payment"),
            "ppia_total_paid": ppia_analysis.get("total_paid"),
            "ppia_amount_forgiven": ppia_analysis.get("amount_forgiven"),
            "recommended_strategy": recommended,
            "cost_of_inaction": cost_analysis
        }).execute()
    except Exception as e:
        print(f"Warning: Could not save resolution analysis to database: {e}")
    
    return result

