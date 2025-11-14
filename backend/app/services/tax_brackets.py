"""
Tax Bracket Calculations
Replaces placeholder 15% flat rate with actual IRS tax brackets
"""

from decimal import Decimal
from typing import Dict, List, Tuple
from datetime import date


# IRS Tax Brackets by Year and Filing Status
# Source: IRS Publication 17, Tax Tables
# Format: (min_income, max_income, rate)
TAX_BRACKETS = {
    # 2024 brackets
    2024: {
        "Single": [
            (0, 11600, Decimal("0.10")),
            (11600, 47150, Decimal("0.12")),
            (47150, 100525, Decimal("0.22")),
            (100525, 191950, Decimal("0.24")),
            (191950, 243725, Decimal("0.32")),
            (243725, 609350, Decimal("0.35")),
            (609350, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Jointly": [
            (0, 23200, Decimal("0.10")),
            (23200, 94300, Decimal("0.12")),
            (94300, 201050, Decimal("0.22")),
            (201050, 383900, Decimal("0.24")),
            (383900, 487450, Decimal("0.32")),
            (487450, 731200, Decimal("0.35")),
            (731200, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Separately": [
            (0, 11600, Decimal("0.10")),
            (11600, 47150, Decimal("0.12")),
            (47150, 100525, Decimal("0.22")),
            (100525, 191950, Decimal("0.24")),
            (191950, 243725, Decimal("0.32")),
            (243725, 365600, Decimal("0.35")),
            (365600, float("inf"), Decimal("0.37")),
        ],
        "Head of Household": [
            (0, 16550, Decimal("0.10")),
            (16550, 63100, Decimal("0.12")),
            (63100, 100500, Decimal("0.22")),
            (100500, 191950, Decimal("0.24")),
            (191950, 243700, Decimal("0.32")),
            (243700, 609350, Decimal("0.35")),
            (609350, float("inf"), Decimal("0.37")),
        ],
    },
    # 2023 brackets
    2023: {
        "Single": [
            (0, 11000, Decimal("0.10")),
            (11000, 44725, Decimal("0.12")),
            (44725, 95350, Decimal("0.22")),
            (95350, 190750, Decimal("0.24")),
            (190750, 364200, Decimal("0.32")),
            (364200, 462500, Decimal("0.35")),
            (462500, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Jointly": [
            (0, 22000, Decimal("0.10")),
            (22000, 89450, Decimal("0.12")),
            (89450, 190750, Decimal("0.22")),
            (190750, 364200, Decimal("0.24")),
            (364200, 462500, Decimal("0.32")),
            (462500, 693750, Decimal("0.35")),
            (693750, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Separately": [
            (0, 11000, Decimal("0.10")),
            (11000, 44725, Decimal("0.12")),
            (44725, 95350, Decimal("0.22")),
            (95350, 190750, Decimal("0.24")),
            (190750, 231250, Decimal("0.32")),
            (231250, 346875, Decimal("0.35")),
            (346875, float("inf"), Decimal("0.37")),
        ],
        "Head of Household": [
            (0, 15700, Decimal("0.10")),
            (15700, 59850, Decimal("0.12")),
            (59850, 95350, Decimal("0.22")),
            (95350, 190750, Decimal("0.24")),
            (190750, 364200, Decimal("0.32")),
            (364200, 462500, Decimal("0.35")),
            (462500, float("inf"), Decimal("0.37")),
        ],
    },
    # 2022 brackets
    2022: {
        "Single": [
            (0, 10275, Decimal("0.10")),
            (10275, 41775, Decimal("0.12")),
            (41775, 89450, Decimal("0.22")),
            (89450, 190750, Decimal("0.24")),
            (190750, 364200, Decimal("0.32")),
            (364200, 462500, Decimal("0.35")),
            (462500, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Jointly": [
            (0, 20550, Decimal("0.10")),
            (20550, 83550, Decimal("0.12")),
            (83550, 178150, Decimal("0.22")),
            (178150, 340100, Decimal("0.24")),
            (340100, 431900, Decimal("0.32")),
            (431900, 647850, Decimal("0.35")),
            (647850, float("inf"), Decimal("0.37")),
        ],
        "Married Filing Separately": [
            (0, 10275, Decimal("0.10")),
            (10275, 41775, Decimal("0.12")),
            (41775, 89450, Decimal("0.22")),
            (89450, 170050, Decimal("0.24")),
            (170050, 215950, Decimal("0.32")),
            (215950, 323925, Decimal("0.35")),
            (323925, float("inf"), Decimal("0.37")),
        ],
        "Head of Household": [
            (0, 14650, Decimal("0.10")),
            (14650, 55900, Decimal("0.12")),
            (55900, 89450, Decimal("0.22")),
            (89450, 190750, Decimal("0.24")),
            (190750, 364200, Decimal("0.32")),
            (364200, 462500, Decimal("0.35")),
            (462500, float("inf"), Decimal("0.37")),
        ],
    },
}


def get_tax_brackets(year: int, filing_status: str) -> List[Tuple[float, float, Decimal]]:
    """
    Get tax brackets for a given year and filing status
    
    Args:
        year: Tax year
        filing_status: Filing status (Single, Married Filing Jointly, etc.)
    
    Returns:
        List of (min_income, max_income, rate) tuples
    """
    # Normalize filing status
    filing_status = filing_status or "Single"
    
    # Use most recent brackets if year not found
    if year not in TAX_BRACKETS:
        # Use 2024 brackets for future years, 2022 for older years
        if year >= 2024:
            year = 2024
        else:
            year = 2022
    
    brackets = TAX_BRACKETS.get(year, {}).get(filing_status)
    
    # Fallback to Single if filing status not found
    if not brackets:
        brackets = TAX_BRACKETS.get(year, {}).get("Single", TAX_BRACKETS[2024]["Single"])
    
    return brackets


def calculate_tax_from_brackets(agi: Decimal, year: int, filing_status: str) -> Decimal:
    """
    Calculate tax liability using actual tax brackets
    
    Args:
        agi: Adjusted Gross Income
        year: Tax year
        filing_status: Filing status
    
    Returns:
        Calculated tax liability
    """
    brackets = get_tax_brackets(year, filing_status)
    
    if not brackets:
        # Fallback to 15% if no brackets found
        return agi * Decimal("0.15")
    
    total_tax = Decimal("0")
    remaining_income = agi
    
    for min_income, max_income, rate in brackets:
        if remaining_income <= 0:
            break
        
        # Calculate taxable amount in this bracket
        bracket_min = Decimal(str(min_income))
        bracket_max = Decimal(str(max_income)) if max_income != float("inf") else Decimal("999999999")
        
        if remaining_income <= bracket_min:
            # Income is below this bracket
            continue
        
        # Amount in this bracket
        taxable_in_bracket = min(remaining_income - bracket_min, bracket_max - bracket_min)
        
        if taxable_in_bracket > 0:
            tax_in_bracket = taxable_in_bracket * rate
            total_tax += tax_in_bracket
    
    return total_tax

