"""
Calculation service functions
Replicates Google Sheets calculation logic
"""

from decimal import Decimal
from typing import Dict, Any, Optional, List
from datetime import date, timedelta
from supabase import Client


async def calculate_tax_projection(
    supabase: Client,
    case_id: str,
    year: int,
) -> Dict[str, Any]:
    """
    Calculate tax projection for a case and year
    Replicates: macros.gs:30 and new_ti_utils.py:1817
    """
    
    # Get tax year data
    tax_year_response = supabase.table("tax_years").select("*").eq("case_id", case_id).eq("year", year).execute()
    
    if not tax_year_response.data:
        raise ValueError(f"Tax year {year} not found for case {case_id}")
    
    tax_year = tax_year_response.data[0]
    
    # Get income documents for this year
    income_docs_response = supabase.table("income_documents").select("*").eq("tax_year_id", tax_year["id"]).execute()
    
    # Calculate totals
    se_income = Decimal("0")
    nonse_income = Decimal("0")
    se_withholding = Decimal("0")
    nonse_withholding = Decimal("0")
    
    for doc in income_docs_response.data:
        income = Decimal(str(doc.get("gross_amount", 0)))
        withholding = Decimal(str(doc.get("federal_withholding", 0)))
        category = doc.get("calculated_category", "")
        
        if category == "SE":
            se_income += income
            se_withholding += withholding
        elif category == "Non-SE":
            nonse_income += income
            nonse_withholding += withholding
    
    total_income = se_income + nonse_income
    total_withholding = se_withholding + nonse_withholding
    
    # Calculate Estimated AGI: Total Income - (SE Income * 0.0765)
    estimated_agi = total_income - (se_income * Decimal("0.0765"))
    
    # Calculate projected tax using actual tax brackets
    from app.services.tax_brackets import calculate_tax_from_brackets
    
    # Get filing status from tax year
    filing_status = tax_year.get("filing_status", "Single")
    projected_tax = calculate_tax_from_brackets(estimated_agi, year, filing_status)
    
    projected_refund_or_owed = projected_tax - total_withholding
    
    return {
        "total_income": total_income,
        "total_withholding": total_withholding,
        "se_income": se_income,
        "nonse_income": nonse_income,
        "projected_tax": projected_tax,
        "projected_refund_or_owed": projected_refund_or_owed,
        "estimated_agi": estimated_agi,
    }


async def calculate_wi_summary(
    supabase: Client,
    case_id: str,
    year: Optional[int] = None,
) -> List[Dict[str, Any]]:
    """
    Calculate WI summary statistics
    Replicates: wi_service.py:205
    """
    
    # Get tax years
    query = supabase.table("tax_years").select("*").eq("case_id", case_id)
    if year:
        query = query.eq("year", year)
    tax_years_response = query.execute()
    
    results = []
    
    for tax_year in tax_years_response.data:
        # Get income documents
        docs_response = supabase.table("income_documents").select("*").eq("tax_year_id", tax_year["id"]).execute()
        
        # Calculate by category
        se_income = Decimal("0")
        se_withholding = Decimal("0")
        nonse_income = Decimal("0")
        nonse_withholding = Decimal("0")
        other_income = Decimal("0")
        other_withholding = Decimal("0")
        
        for doc in docs_response.data:
            income = Decimal(str(doc.get("gross_amount", 0)))
            withholding = Decimal(str(doc.get("federal_withholding", 0)))
            category = doc.get("calculated_category", "")
            
            if category == "SE":
                se_income += income
                se_withholding += withholding
            elif category == "Non-SE":
                nonse_income += income
                nonse_withholding += withholding
            else:
                other_income += income
                other_withholding += withholding
        
        total_income = se_income + nonse_income + other_income
        total_withholding = se_withholding + nonse_withholding + other_withholding
        estimated_agi = total_income - (se_income * Decimal("0.0765"))
        
        results.append({
            "year": tax_year["year"],
            "total_forms": len(docs_response.data),
            "se_income": se_income,
            "se_withholding": se_withholding,
            "nonse_income": nonse_income,
            "nonse_withholding": nonse_withholding,
            "other_income": other_income,
            "other_withholding": other_withholding,
            "total_income": total_income,
            "total_withholding": total_withholding,
            "estimated_agi": estimated_agi,
        })
    
    return results


async def calculate_csed(
    supabase: Client,
    tax_year_id: str,
) -> Dict[str, Any]:
    """
    Calculate CSED for a tax year
    Replicates: ti_populator.py:640-692
    """
    
    # Get tax year
    tax_year_response = supabase.table("tax_years").select("*").eq("id", tax_year_id).execute()
    
    if not tax_year_response.data:
        raise ValueError(f"Tax year {tax_year_id} not found")
    
    tax_year = tax_year_response.data[0]
    
    # Base CSED: Return Filed Date + 10 years
    return_filed_date = tax_year.get("return_filed_date")
    if not return_filed_date:
        return {
            "tax_year_id": tax_year_id,
            "return_filed_date": None,
            "base_csed_date": None,
            "calculated_csed_date": None,
            "is_open": True,
            "tolling_events": [],
        }
    
    base_csed_date = return_filed_date + timedelta(days=3652)  # 10 years
    
    # Get tolling events
    tolling_response = supabase.table("csed_tolling_events").select("*").eq("tax_year_id", tax_year_id).execute()
    
    total_toll_days = 0
    tolling_events = []
    
    for event in tolling_response.data:
        toll_days = event.get("total_toll_days", 0)
        total_toll_days += toll_days
        tolling_events.append(event)
    
    calculated_csed_date = base_csed_date + timedelta(days=total_toll_days)
    
    return {
        "tax_year_id": tax_year_id,
        "return_filed_date": return_filed_date,
        "base_csed_date": base_csed_date,
        "calculated_csed_date": calculated_csed_date,
        "is_open": False,
        "tolling_events": tolling_events,
    }


async def calculate_disposable_income(
    supabase: Client,
    case_id: str,
    monthly_income: Decimal,
    monthly_expenses: Dict[str, Decimal],
    use_irs_standards: bool = True,
) -> Dict[str, Any]:
    """
    Calculate disposable income
    Replicates: disposable_income_routes.py:36
    """
    
    # Get IRS standards if requested
    if use_irs_standards:
        # TODO: Get actual IRS standards from database or API
        irs_standards = {
            "housing": Decimal("2000"),  # Placeholder
            "food": Decimal("800"),
            "transportation": Decimal("600"),
            "health": Decimal("400"),
            "personal_care": Decimal("200"),
        }
    else:
        irs_standards = {}
    
    # Calculate total allowable expenses
    # Use max(IRS Standard, Actual Expense) for each category
    total_allowable_expenses = Decimal("0")
    expense_breakdown = {}
    
    for category, actual_expense in monthly_expenses.items():
        if use_irs_standards and category in irs_standards:
            allowable = max(irs_standards[category], actual_expense)
        else:
            allowable = actual_expense
        
        total_allowable_expenses += allowable
        expense_breakdown[category] = {
            "actual": actual_expense,
            "irs_standard": irs_standards.get(category, Decimal("0")),
            "allowable": allowable,
        }
    
    disposable_income = monthly_income - total_allowable_expenses
    
    return {
        "monthly_income": monthly_income,
        "total_allowable_expenses": total_allowable_expenses,
        "disposable_income": disposable_income,
        "expense_breakdown": expense_breakdown,
        "use_irs_standards": use_irs_standards,
    }


# Import resolution options calculator
from app.services.resolution_options import calculate_resolution_options

