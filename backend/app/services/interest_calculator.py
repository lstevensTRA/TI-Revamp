"""
Daily Interest Calculator and IA Payment Calculator
Calculates accumulated interest and installment agreement payments
"""

from decimal import Decimal
from typing import Dict, Any, List
from datetime import date, datetime, timedelta
from supabase import Client


# IRS Annual Interest Rate (updated quarterly, but 8% is common)
IRS_ANNUAL_RATE = Decimal("0.08")
DAYS_PER_YEAR = 365


def calculate_daily_rate(annual_rate: Decimal = IRS_ANNUAL_RATE) -> Decimal:
    """Calculate daily interest rate from annual rate"""
    return annual_rate / Decimal(str(DAYS_PER_YEAR))


def calculate_daily_interest(total_debt: Decimal, annual_rate: Decimal = IRS_ANNUAL_RATE) -> Decimal:
    """Calculate daily interest charge"""
    daily_rate = calculate_daily_rate(annual_rate)
    return total_debt * daily_rate


def calculate_monthly_interest(total_debt: Decimal, annual_rate: Decimal = IRS_ANNUAL_RATE) -> Decimal:
    """Calculate monthly interest charge (approximately)"""
    daily_interest = calculate_daily_interest(total_debt, annual_rate)
    return daily_interest * Decimal("30.44")  # Average days per month


def calculate_yearly_interest(total_debt: Decimal, annual_rate: Decimal = IRS_ANNUAL_RATE) -> Decimal:
    """Calculate yearly interest charge"""
    return total_debt * annual_rate


def calculate_accumulated_interest(
    total_debt: Decimal,
    start_date: date,
    end_date: date,
    annual_rate: Decimal = IRS_ANNUAL_RATE
) -> Decimal:
    """
    Calculate accumulated interest over a date range
    
    Args:
        total_debt: Starting debt amount
        start_date: Start date for interest calculation
        end_date: End date for interest calculation
        annual_rate: Annual interest rate (default 8%)
    
    Returns:
        Total accumulated interest
    """
    if end_date <= start_date:
        return Decimal("0")
    
    days = (end_date - start_date).days
    daily_rate = calculate_daily_rate(annual_rate)
    
    # Simple calculation: debt * daily_rate * days
    # Note: In reality, interest compounds, but this is a simplified estimate
    accumulated = total_debt * daily_rate * Decimal(str(days))
    
    return accumulated


def calculate_ia_payment(
    total_balance: Decimal,
    months_remaining: int,
    disposable_income_monthly: Decimal,
    minimum_payment: Decimal = None
) -> Dict[str, Any]:
    """
    Calculate Installment Agreement (IA) payment options
    
    Args:
        total_balance: Total tax debt
        months_remaining: Months until CSED
        disposable_income_monthly: Monthly disposable income
        minimum_payment: Minimum required payment (if any)
    
    Returns:
        Dictionary with IA payment calculations
    """
    # Calculate minimum payment needed to pay off in months_remaining
    if months_remaining and months_remaining > 0:
        principal_payment = total_balance / Decimal(str(months_remaining))
    else:
        principal_payment = total_balance  # Pay all at once
    
    # Estimate monthly interest (simplified)
    monthly_interest_est = calculate_monthly_interest(total_balance)
    
    # Total monthly payment needed (principal + interest)
    total_monthly_payment = principal_payment + monthly_interest_est
    
    # Check if disposable income can cover it
    can_afford = disposable_income_monthly >= total_monthly_payment if disposable_income_monthly else False
    
    # If minimum payment is set, use the higher of the two
    if minimum_payment:
        total_monthly_payment = max(total_monthly_payment, minimum_payment)
    
    return {
        "principal_payment": float(principal_payment),
        "monthly_interest_est": float(monthly_interest_est),
        "total_monthly_payment": float(total_monthly_payment),
        "can_afford": can_afford,
        "months_remaining": months_remaining,
        "total_balance": float(total_balance),
        "disposable_income_monthly": float(disposable_income_monthly) if disposable_income_monthly else 0,
    }


def calculate_monthly_breakdown(
    principal: Decimal,
    return_filed_date: date = None,
    end_date: date = None,
    tax_year: int = None,
    annual_rate: Decimal = IRS_ANNUAL_RATE,
    late_filing_penalty: bool = True,
    late_payment_penalty: bool = True,
    payments: List[Dict[str, Any]] = None
) -> List[Dict[str, Any]]:
    """
    Calculate month-by-month breakdown of principal, penalties, and interest
    Replicates the "Engine" sheet from Excel
    
    Args:
        principal: Initial principal amount
        return_filed_date: Date return was filed (for late filing penalty)
        end_date: End date for calculation (usually today)
        annual_rate: Annual interest rate
        late_filing_penalty: Whether late filing penalty applies
        late_payment_penalty: Whether late payment penalty applies
        payments: List of payments with date and amount
    
    Returns:
        List of monthly breakdown records
    """
    from datetime import datetime
    
    if payments is None:
        payments = []
    
    # Penalty rates (from Excel Tables sheet)
    LATE_PAYMENT_RATE = Decimal("0.005")  # 0.5% per month, max 50 months
    LATE_FILING_RATE = Decimal("0.045")  # 4.5% per month, max 5 months
    MAX_LATE_PAYMENT_MONTHS = 50
    MAX_LATE_FILING_MONTHS = 5
    
    # Start from return filed date (or due date if not filed)
    # Tax returns are due April 15, so if return_filed_date is None, use April 15 of tax year
    current_principal = principal
    current_late_payment_penalty = Decimal("0")
    current_late_filing_penalty = Decimal("0")
    current_misc_penalties = Decimal("0")
    
    breakdown = []
    # Start from return filed date, or tax due date (April 15 of year+1) if not filed
    if return_filed_date:
        current_date = return_filed_date
    else:
        # If not filed, use April 15 of the year after the tax year
        if tax_year:
            current_date = date(tax_year + 1, 4, 15)
        else:
            # Fallback: use April 15, 2021
            current_date = date(2021, 4, 15)
    
    # Track penalty months
    late_payment_months = 0
    late_filing_months = 0
    
    # Process month by month until end_date
    while current_date <= end_date:
        # Check for payments in this month
        month_payments = sum(
            Decimal(str(p["amount"])) 
            for p in payments 
            if p["date"].year == current_date.year and p["date"].month == current_date.month
        )
        
        # Apply payment to principal first
        if month_payments > 0:
            current_principal = max(Decimal("0"), current_principal - month_payments)
        
        # Calculate penalties (only if principal > 0)
        if current_principal > 0:
            # Late payment penalty: 0.5% of principal per month, max 50 months
            if late_payment_penalty and late_payment_months < MAX_LATE_PAYMENT_MONTHS:
                current_late_payment_penalty += current_principal * LATE_PAYMENT_RATE
                late_payment_months += 1
            
            # Late filing penalty: 4.5% of principal per month, max 5 months
            if late_filing_penalty and late_filing_months < MAX_LATE_FILING_MONTHS:
                current_late_filing_penalty += current_principal * LATE_FILING_RATE
                late_filing_months += 1
        
        # Total balance subject to interest
        total_balance = current_principal + current_late_payment_penalty + current_late_filing_penalty + current_misc_penalties
        
        # Monthly interest (annual rate / 12)
        monthly_interest = total_balance * (annual_rate / Decimal("12"))
        
        # Add to breakdown
        breakdown.append({
            "date": current_date.isoformat(),
            "principal": float(current_principal),
            "late_payment_penalty": float(current_late_payment_penalty),
            "late_filing_penalty": float(current_late_filing_penalty),
            "misc_penalties": float(current_misc_penalties),
            "total_balance_subject_to_interest": float(total_balance),
            "interest": float(monthly_interest),
            "payments": float(month_payments),
            "filed_unfiled": "Filed" if return_filed_date else "Unfiled",
            "triggers": ""  # For notes/triggers
        })
        
        # Move to next month (16th of each month, like Excel)
        if current_date.month == 12:
            current_date = date(current_date.year + 1, 1, 16)
        else:
            current_date = date(current_date.year, current_date.month + 1, 16)
    
    return breakdown


async def calculate_interest_and_ia(
    supabase: Client,
    case_id: str,
    annual_rate: Decimal = IRS_ANNUAL_RATE
) -> Dict[str, Any]:
    """
    Calculate daily interest and IA payment estimates for a case
    
    This combines:
    1. Daily Interest Calculator
    2. IA Payment Calculator
    3. Accumulated Interest Table by tax year
    """
    # Get case UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    if not case_response.data:
        case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
    if not case_response.data:
        raise ValueError(f"Case {case_id} not found")
    case_uuid = case_response.data[0]["id"]
    
    # Get all tax years with balances
    tax_years_response = supabase.table("tax_years").select(
        "id, year, calculated_account_balance, calculated_tax_liability, "
        "base_csed_date, return_filed_date, return_filed"
    ).eq("case_id", case_uuid).order("year", desc=True).execute()
    
    # Get account activity for payments
    account_activity_response = supabase.table("account_activity").select(
        "tax_year_id, activity_date, amount, irs_transaction_code"
    ).in_("tax_year_id", [ty["id"] for ty in tax_years_response.data]).execute()
    
    # Group payments by tax year
    payments_by_year = {}
    for activity in account_activity_response.data:
        ty_id = activity["tax_year_id"]
        code = activity.get("irs_transaction_code", "")
        # Payment codes typically start with 6 or 8
        if code and (code.startswith("6") or code.startswith("8")):
            if ty_id not in payments_by_year:
                payments_by_year[ty_id] = []
            activity_date = activity.get("activity_date")
            if activity_date:
                if isinstance(activity_date, str):
                    activity_date = datetime.fromisoformat(activity_date.replace('Z', '+00:00')).date()
                elif isinstance(activity_date, datetime):
                    activity_date = activity_date.date()
            payments_by_year[ty_id].append({
                "date": activity_date,
                "amount": abs(Decimal(str(activity.get("amount", 0) or 0)))  # Payments are negative, make positive
            })
    
    # Calculate total debt (sum of all account balances)
    total_debt = Decimal("0")
    tax_year_data = []
    monthly_breakdowns = {}  # Per tax year monthly breakdowns
    
    today = date.today()
    
    for ty in tax_years_response.data:
        balance = Decimal(str(ty.get("calculated_account_balance", 0) or 0))
        tax_liability = Decimal(str(ty.get("calculated_tax_liability", 0) or 0))
        total_debt += balance
        
        # Calculate months to CSED
        csed_date = ty.get("base_csed_date")
        months_to_csed = None
        if csed_date:
            if isinstance(csed_date, str):
                csed_date = datetime.fromisoformat(csed_date.replace('Z', '+00:00')).date()
            elif isinstance(csed_date, datetime):
                csed_date = csed_date.date()
            
            if csed_date > today:
                months_to_csed = ((csed_date.year - today.year) * 12) + (csed_date.month - today.month)
            else:
                months_to_csed = 0
        
        # Calculate accumulated interest from return filed date to today
        accumulated_interest = Decimal("0")
        return_filed = ty.get("return_filed_date")
        return_filed_bool = ty.get("return_filed", False)
        
        if return_filed and balance > 0:
            if isinstance(return_filed, str):
                return_filed_date_obj = datetime.fromisoformat(return_filed.replace('Z', '+00:00')).date()
            elif isinstance(return_filed, datetime):
                return_filed_date_obj = return_filed.date()
            else:
                return_filed_date_obj = None
            
            if return_filed_date_obj:
                accumulated_interest = calculate_accumulated_interest(
                    balance,
                    return_filed_date_obj,
                    today,
                    annual_rate
                )
                
                # Generate monthly breakdown for this tax year (like Excel Engine sheet)
                payments = payments_by_year.get(ty["id"], [])
                monthly_breakdown = calculate_monthly_breakdown(
                    principal=tax_liability,  # Start with tax liability as principal
                    return_filed_date=return_filed_date_obj,
                    end_date=today,
                    tax_year=ty.get("year"),
                    annual_rate=annual_rate,
                    late_filing_penalty=not return_filed_bool,  # Penalty if not filed on time
                    late_payment_penalty=True,
                    payments=payments
                )
                monthly_breakdowns[ty.get("year")] = monthly_breakdown
        else:
            # If not filed, use tax due date (April 15 of year+1)
            tax_due_date = date(ty.get("year") + 1, 4, 15)
            if tax_due_date < today:
                accumulated_interest = calculate_accumulated_interest(
                    balance,
                    tax_due_date,
                    today,
                    annual_rate
                )
        
        tax_year_data.append({
            "year": ty.get("year"),
            "balance": float(balance),
            "csed_date": csed_date.isoformat() if csed_date else None,
            "months_to_csed": months_to_csed,
            "accumulated_interest": float(accumulated_interest),
            "return_filed_date": return_filed.isoformat() if return_filed else None,
        })
    
    # Daily Interest Calculator
    daily_rate = calculate_daily_rate(annual_rate)
    daily_charge = calculate_daily_interest(total_debt, annual_rate)
    monthly_charge = calculate_monthly_interest(total_debt, annual_rate)
    yearly_charge = calculate_yearly_interest(total_debt, annual_rate)
    
    # Get resolution options for IA calculations
    resolution_response = supabase.table("resolution_options").select(
        "*"
    ).eq("case_id", case_uuid).limit(1).execute()
    resolution_data = resolution_response.data[0] if resolution_response.data else {}
    
    disposable_income = Decimal(str(resolution_data.get("disposable_income_monthly", 0) or 0))
    
    # Calculate minimum months remaining (earliest CSED)
    months_remaining = None
    earliest_csed = None
    for ty_data in tax_year_data:
        if ty_data["csed_date"]:
            csed = datetime.fromisoformat(ty_data["csed_date"]).date()
            if not earliest_csed or csed < earliest_csed:
                earliest_csed = csed
                months_remaining = ty_data["months_to_csed"]
    
    # IA Payment Calculator
    ia_calculation = calculate_ia_payment(
        total_debt,
        months_remaining or 0,
        disposable_income
    )
    
    # Get OIC data if available
    poic = resolution_data.get("oic_offer_amount", 0) or 0
    rcp_oic = resolution_data.get("oic_rcp", 0) or 0
    
    return {
        # Daily Interest Calculator
        "daily_interest_calculator": {
            "total_debt": float(total_debt),
            "annual_irs_rate": float(annual_rate),
            "daily_rate": float(daily_rate),
            "daily_charge_est": float(daily_charge),
            "monthly_charge_est": float(monthly_charge),
            "yearly_charge_est": float(yearly_charge),
        },
        # IA Payment Calculator
        "ia_calculator": {
            "total_balance": float(total_debt),
            "poic": float(poic),
            "rcp_oic": float(rcp_oic) if rcp_oic else None,
            "months_remaining": months_remaining,
            "ia_potential": ia_calculation,
            "rcp_met": rcp_oic > 0 if rcp_oic else False,
        },
        # Accumulated Interest Table by Tax Year
        "tax_year_interest_table": tax_year_data,
        # Monthly Breakdown (Engine sheet replication) - per tax year
        "monthly_breakdowns": monthly_breakdowns,
        # Summary
        "summary": {
            "total_debt": float(total_debt),
            "total_accumulated_interest": sum(ty["accumulated_interest"] for ty in tax_year_data),
            "earliest_csed_date": earliest_csed.isoformat() if earliest_csed else None,
            "months_to_earliest_csed": months_remaining,
        }
    }

