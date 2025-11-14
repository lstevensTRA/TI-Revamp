"""
Interest and Penalty Schedule Calculator
Generates daily and monthly schedules matching the CSV format from temp/
"""

from decimal import Decimal
from typing import Dict, Any, List, Optional
from datetime import date, datetime, timedelta
from supabase import Client


def get_quarter_for_date(d: date) -> int:
    """Get quarter (1-4) for a given date"""
    return (d.month - 1) // 3 + 1


def get_quarter_tag(d: date) -> str:
    """Get quarter tag (e.g., '2021-Q2') for a given date"""
    return f"{d.year}-Q{get_quarter_for_date(d)}"


async def get_interest_rate_for_date(
    supabase: Client,
    target_date: date
) -> Decimal:
    """
    Get IRS interest rate for a given date
    Falls back to database function or default 8%
    """
    try:
        year = target_date.year
        quarter = get_quarter_for_date(target_date)
        
        response = supabase.table("irs_interest_rates").select(
            "rate_annual"
        ).eq("year", year).eq("quarter", quarter).limit(1).execute()
        
        if response.data:
            return Decimal(str(response.data[0]["rate_annual"]))
    except Exception as e:
        print(f"Error fetching interest rate: {e}")
    
    # Default to 8% if not found
    return Decimal("0.08")


async def get_penalty_config(
    supabase: Client,
    penalty_type: str = "late_payment"
) -> Dict[str, Any]:
    """Get penalty configuration from database"""
    try:
        response = supabase.table("penalty_configuration").select(
            "*"
        ).eq("penalty_type", penalty_type).limit(1).execute()
        
        if response.data:
            config = response.data[0]
            return {
                "rate_monthly": Decimal(str(config["rate_monthly"])),
                "max_months": config.get("max_months"),
            }
    except Exception as e:
        print(f"Error fetching penalty config: {e}")
    
    # Defaults
    defaults = {
        "late_filing": {"rate_monthly": Decimal("0.045"), "max_months": 5},
        "late_payment": {"rate_monthly": Decimal("0.005"), "max_months": 50},
    }
    return defaults.get(penalty_type, {"rate_monthly": Decimal("0.005"), "max_months": None})


async def calculate_monthly_schedule(
    supabase: Client,
    tax_year_id: str,
    principal: Decimal,
    start_date: date,
    end_date: date,
    payments: List[Dict[str, Any]] = None,
    late_filing_penalty: bool = True,
    late_payment_penalty: bool = True
) -> List[Dict[str, Any]]:
    """
    Calculate monthly interest/penalty schedule
    Returns data matching monthly_schedule.csv format
    """
    if payments is None:
        payments = []
    
    # Get penalty configs
    lfp_config = await get_penalty_config(supabase, "late_filing")
    lpp_config = await get_penalty_config(supabase, "late_payment")
    
    schedule = []
    current_principal = principal
    current_lfp = Decimal("0")
    current_lpp = Decimal("0")
    current_balance_end = principal
    
    # Track penalty months
    lfp_months = 0
    lpp_months = 0
    
    # Start from first day of start_date's month
    current_date = date(start_date.year, start_date.month, 1)
    
    while current_date <= end_date:
        # Get payments for this month
        month_payments = sum(
            Decimal(str(p["amount"]))
            for p in payments
            if p["date"].year == current_date.year and p["date"].month == current_date.month
        )
        
        # Apply payments to principal
        if month_payments > 0:
            current_principal = max(Decimal("0"), current_principal - month_payments)
        
        # Calculate penalties (only if principal > 0)
        if current_principal > 0:
            # Late filing penalty
            if late_filing_penalty and lfp_months < (lfp_config["max_months"] or 999):
                lfp_increment = current_principal * lfp_config["rate_monthly"]
                current_lfp += lfp_increment
                lfp_months += 1
            
            # Late payment penalty
            if late_payment_penalty and lpp_months < (lpp_config["max_months"] or 999):
                lpp_increment = current_principal * lpp_config["rate_monthly"]
                current_lpp += lpp_increment
                lpp_months += 1
        
        # Balance subject to interest
        balance_subject_to_interest = current_principal + current_lfp + current_lpp
        
        # Get interest rate for this month
        rate_annual = await get_interest_rate_for_date(supabase, current_date)
        rate_quarter_tag = get_quarter_tag(current_date)
        
        # Calculate monthly interest (annual rate / 12)
        monthly_interest = balance_subject_to_interest * (rate_annual / Decimal("12"))
        
        # Update ending balance
        current_balance_end = balance_subject_to_interest + monthly_interest
        
        # Add to schedule
        schedule.append({
            "period": current_date.strftime("%Y-%m"),
            "principal_balance": float(current_principal),
            "balance_subject_to_interest": float(balance_subject_to_interest),
            "lfp_posted": float(current_lfp),
            "lpp_posted": float(current_lpp),
            "interest": float(monthly_interest),
            "current_balance_end": float(current_balance_end),
            "rate_annual_applied": float(rate_annual),
            "rate_quarter_tag": rate_quarter_tag,
        })
        
        # Move to next month
        if current_date.month == 12:
            current_date = date(current_date.year + 1, 1, 1)
        else:
            current_date = date(current_date.year, current_date.month + 1, 1)
    
    return schedule


async def calculate_daily_schedule(
    supabase: Client,
    tax_year_id: str,
    principal: Decimal,
    start_date: date,
    end_date: date,
    payments: List[Dict[str, Any]] = None,
    late_filing_penalty: bool = True,
    late_payment_penalty: bool = True
) -> List[Dict[str, Any]]:
    """
    Calculate daily interest/penalty schedule
    Returns data matching daily_schedule.csv format
    """
    if payments is None:
        payments = []
    
    # Get penalty configs
    lfp_config = await get_penalty_config(supabase, "late_filing")
    lpp_config = await get_penalty_config(supabase, "late_payment")
    
    schedule = []
    current_principal = principal
    current_lfp = Decimal("0")
    current_lpp = Decimal("0")
    current_balance_end = principal
    
    # Track penalty months (penalties are applied monthly, not daily)
    lfp_months = 0
    lpp_months = 0
    last_penalty_date = None
    
    current_date = start_date
    
    while current_date <= end_date:
        # Check if we need to apply monthly penalties (on the 16th, like Excel)
        if current_date.day == 16 or (last_penalty_date and (current_date - last_penalty_date).days >= 30):
            # Apply payments first
            day_payments = sum(
                Decimal(str(p["amount"]))
                for p in payments
                if p["date"] == current_date
            )
            
            if day_payments > 0:
                current_principal = max(Decimal("0"), current_principal - day_payments)
            
            # Calculate penalties (only if principal > 0)
            if current_principal > 0:
                # Late filing penalty (applied monthly on 16th)
                if late_filing_penalty and lfp_months < (lfp_config["max_months"] or 999):
                    lfp_increment = current_principal * lfp_config["rate_monthly"]
                    current_lfp += lfp_increment
                    lfp_months += 1
                
                # Late payment penalty (applied monthly on 16th)
                if late_payment_penalty and lpp_months < (lpp_config["max_months"] or 999):
                    lpp_increment = current_principal * lpp_config["rate_monthly"]
                    current_lpp += lpp_increment
                    lpp_months += 1
            
            last_penalty_date = current_date
        
        # Balance subject to interest
        balance_subject_to_interest = current_principal + current_lfp + current_lpp
        
        # Get interest rate for this date
        rate_annual = await get_interest_rate_for_date(supabase, current_date)
        rate_quarter_tag = get_quarter_tag(current_date)
        
        # Calculate daily interest (annual rate / 365)
        daily_interest = balance_subject_to_interest * (rate_annual / Decimal("365"))
        
        # Update ending balance
        current_balance_end = balance_subject_to_interest + daily_interest
        
        # Add to schedule
        schedule.append({
            "period": current_date.strftime("%Y-%m-%d"),
            "principal_balance": float(current_principal),
            "balance_subject_to_interest": float(balance_subject_to_interest),
            "lfp_posted": float(current_lfp),
            "lpp_posted": float(current_lpp),
            "interest": float(daily_interest),
            "current_balance_end": float(current_balance_end),
            "rate_annual_applied": float(rate_annual),
            "rate_quarter_tag": rate_quarter_tag,
        })
        
        # Move to next day
        current_date += timedelta(days=1)
    
    return schedule


async def save_schedules_to_database(
    supabase: Client,
    tax_year_id: str,
    monthly_schedule: List[Dict[str, Any]],
    daily_schedule: List[Dict[str, Any]] = None
) -> Dict[str, int]:
    """
    Save calculated schedules to database
    Returns counts of records saved
    """
    monthly_count = 0
    daily_count = 0
    
    # Save monthly schedule
    if monthly_schedule:
        monthly_records = []
        for record in monthly_schedule:
            # Convert period string to date (first day of month)
            period_str = record["period"]
            period_date = datetime.strptime(period_str, "%Y-%m").date()
            
            monthly_records.append({
                "tax_year_id": tax_year_id,
                "period": period_date.isoformat(),
                "principal_balance": record["principal_balance"],
                "balance_subject_to_interest": record["balance_subject_to_interest"],
                "lfp_posted": record["lfp_posted"],
                "lpp_posted": record["lpp_posted"],
                "interest": record["interest"],
                "current_balance_end": record["current_balance_end"],
                "rate_annual_applied": record["rate_annual_applied"],
                "rate_quarter_tag": record["rate_quarter_tag"],
            })
        
        # Batch insert monthly records
        if monthly_records:
            try:
                # Delete existing records for this tax year
                supabase.table("interest_penalty_monthly_schedule").delete().eq(
                    "tax_year_id", tax_year_id
                ).execute()
                
                # Insert new records
                for record in monthly_records:
                    supabase.table("interest_penalty_monthly_schedule").insert(record).execute()
                    monthly_count += 1
            except Exception as e:
                print(f"Error saving monthly schedule: {e}")
    
    # Save daily schedule (optional, can be large)
    if daily_schedule:
        daily_records = []
        for record in daily_schedule:
            period_str = record["period"]
            period_date = datetime.strptime(period_str, "%Y-%m-%d").date()
            
            daily_records.append({
                "tax_year_id": tax_year_id,
                "period": period_date.isoformat(),
                "principal_balance": record["principal_balance"],
                "balance_subject_to_interest": record["balance_subject_to_interest"],
                "lfp_posted": record["lfp_posted"],
                "lpp_posted": record["lpp_posted"],
                "interest": record["interest"],
                "current_balance_end": record["current_balance_end"],
                "rate_annual_applied": record["rate_annual_applied"],
                "rate_quarter_tag": record["rate_quarter_tag"],
            })
        
        # Batch insert daily records (in chunks to avoid memory issues)
        if daily_records:
            try:
                # Delete existing records
                supabase.table("interest_penalty_daily_schedule").delete().eq(
                    "tax_year_id", tax_year_id
                ).execute()
                
                # Insert in chunks of 1000
                chunk_size = 1000
                for i in range(0, len(daily_records), chunk_size):
                    chunk = daily_records[i:i + chunk_size]
                    for record in chunk:
                        supabase.table("interest_penalty_daily_schedule").insert(record).execute()
                        daily_count += 1
            except Exception as e:
                print(f"Error saving daily schedule: {e}")
    
    return {
        "monthly_count": monthly_count,
        "daily_count": daily_count
    }

