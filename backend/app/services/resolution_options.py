"""
Resolution Options Calculator
Implements Installment Agreement, Offer in Compromise, and Currently Not Collectible calculations
"""

from decimal import Decimal
from typing import Dict, Any, Optional
from supabase import Client


async def calculate_resolution_options(
    supabase: Client,
    case_id: str,
    total_tax_liability: Decimal,
    disposable_income_monthly: Decimal,
    asset_equity: Decimal,
    filing_status: str,
    months_remaining_csed: Optional[int] = None,
) -> Dict[str, Any]:
    """
    Calculate all resolution options: IA, OIC, CNC
    
    This implements the MISSING Resolution Options calculator logic.
    """
    
    results = {
        "installment_agreement": calculate_installment_agreement(
            total_tax_liability,
            disposable_income_monthly,
            asset_equity,
        ),
        "offer_in_compromise": calculate_offer_in_compromise(
            total_tax_liability,
            disposable_income_monthly,
            asset_equity,
            months_remaining_csed,
        ),
        "currently_not_collectible": calculate_cnc(
            disposable_income_monthly,
            asset_equity,
        ),
    }
    
    # Store in database
    try:
        supabase.table("resolution_options").upsert({
            "case_id": case_id,
            "total_tax_liability": float(total_tax_liability),
            "disposable_income_monthly": float(disposable_income_monthly),
            "asset_equity": float(asset_equity),
            "filing_status": filing_status,
            "months_remaining_csed": months_remaining_csed,
            "ia_eligible": results["installment_agreement"]["eligible"],
            "ia_monthly_payment": float(results["installment_agreement"]["monthly_payment"]),
            "ia_term_months": results["installment_agreement"]["term_months"],
            "oic_eligible": results["offer_in_compromise"]["eligible"],
            "oic_offer_amount": float(results["offer_in_compromise"]["offer_amount"]),
            "oic_rcp": float(results["offer_in_compromise"]["rcp"]),
            "cnc_eligible": results["currently_not_collectible"]["eligible"],
        }).execute()
    except Exception as e:
        print(f"Warning: Could not save resolution options to database: {e}")
    
    return results


def calculate_installment_agreement(
    total_tax_liability: Decimal,
    disposable_income_monthly: Decimal,
    asset_equity: Decimal,
) -> Dict[str, Any]:
    """
    Calculate Installment Agreement (IA) options
    
    Rules:
    - Maximum term: 72 months (6 years)
    - Minimum payment: Total liability / 72 (if no asset equity)
    - Payment with asset equity: (Total liability - Asset equity) / 60
    - Eligibility: Disposable income > $0 AND (Total liability < $50k OR can pay in 72 months)
    """
    
    # Maximum term is 72 months
    MAX_TERM_MONTHS = 72
    
    # Calculate monthly payment
    if asset_equity > 0:
        # If assets exist, must pay in 60 months
        term_months = 60
        monthly_payment = (total_tax_liability - asset_equity) / Decimal(str(term_months))
    else:
        # No assets, can pay in up to 72 months
        term_months = min(MAX_TERM_MONTHS, int((total_tax_liability / disposable_income_monthly).to_integral_value()) if disposable_income_monthly > 0 else MAX_TERM_MONTHS)
        monthly_payment = total_tax_liability / Decimal(str(term_months))
    
    # Ensure minimum payment is at least disposable income if income > 0
    if disposable_income_monthly > 0 and monthly_payment > disposable_income_monthly:
        # Can't pay more than disposable income
        monthly_payment = disposable_income_monthly
        term_months = int((total_tax_liability / monthly_payment).to_integral_value()) + 1
    
    # Eligibility criteria
    # 1. Must have disposable income > 0
    # 2. Must be able to pay in 72 months OR total liability < $50,000
    eligible = (
        disposable_income_monthly > 0
        and (term_months <= MAX_TERM_MONTHS or total_tax_liability < Decimal("50000"))
    )
    
    return {
        "eligible": eligible,
        "monthly_payment": monthly_payment,
        "term_months": term_months,
        "total_liability": total_tax_liability,
        "asset_equity": asset_equity,
        "disposable_income_monthly": disposable_income_monthly,
    }


def calculate_offer_in_compromise(
    total_tax_liability: Decimal,
    disposable_income_monthly: Decimal,
    asset_equity: Decimal,
    months_remaining_csed: Optional[int] = None,
) -> Dict[str, Any]:
    """
    Calculate Offer in Compromise (OIC) options
    
    Rules:
    - Reasonable Collection Potential (RCP) = Asset Equity + (Disposable Income × 12 × Months Remaining)
    - Offer Amount = RCP × 0.8 (80% of RCP) - but IRS typically accepts reasonable offers
    - Eligibility: RCP < Total liability AND months remaining > 0
    """
    
    # If months remaining not provided, estimate from CSED (assume 10 years max)
    if months_remaining_csed is None:
        months_remaining_csed = 120  # 10 years default
    
    # Calculate RCP
    # RCP = Asset Equity + (Disposable Income × 12 × Months Remaining)
    future_income_potential = disposable_income_monthly * Decimal("12") * Decimal(str(months_remaining_csed))
    rcp = asset_equity + future_income_potential
    
    # Offer amount is typically 80% of RCP, but can negotiate
    offer_amount = rcp * Decimal("0.8")
    
    # Minimum offer is $1
    if offer_amount < Decimal("1"):
        offer_amount = Decimal("1")
    
    # Eligibility: RCP < Total liability AND months remaining > 0
    eligible = (
        rcp < total_tax_liability
        and months_remaining_csed > 0
        and disposable_income_monthly >= 0  # Can have negative disposable income for OIC
    )
    
    return {
        "eligible": eligible,
        "offer_amount": offer_amount,
        "rcp": rcp,
        "asset_equity": asset_equity,
        "future_income_potential": future_income_potential,
        "disposable_income_monthly": disposable_income_monthly,
        "months_remaining_csed": months_remaining_csed,
        "total_tax_liability": total_tax_liability,
        "savings": total_tax_liability - offer_amount,
    }


def calculate_cnc(
    disposable_income_monthly: Decimal,
    asset_equity: Decimal,
) -> Dict[str, Any]:
    """
    Calculate Currently Not Collectible (CNC) eligibility
    
    Rules:
    - Disposable income ≤ $0
    - Asset equity < $10,000 (de minimis threshold)
    """
    
    # Eligibility: Disposable income ≤ $0 AND Asset equity < $10,000
    eligible = (
        disposable_income_monthly <= 0
        and asset_equity < Decimal("10000")
    )
    
    return {
        "eligible": eligible,
        "disposable_income_monthly": disposable_income_monthly,
        "asset_equity": asset_equity,
        "reason": "Insufficient disposable income and minimal assets" if eligible else "Does not meet CNC criteria",
    }

