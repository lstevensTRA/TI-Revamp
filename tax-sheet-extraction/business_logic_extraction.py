"""
Business Logic Extraction from Google Sheets Tax Processing System

This file documents ALL business logic extracted from:
1. TI Sheet formulas and calculations
2. macros.gs automation functions
3. AI Glossary Excel file (referenced, needs manual extraction)
4. Backend calculation functions
5. AT transaction code rules
6. WI form categorization rules
7. CSED calculation rules

CRITICAL: This is the source of truth for all calculation logic that must be preserved
in the modern web app database system.
"""

# ============================================================================
# === TAX CALCULATION FORMULAS (from TI Sheet) ==============================
# ============================================================================

TAX_CALCULATIONS = {
    # Projected Balance Formula (from macros.gs line 30)
    # Original: =iferror(if(B9>0,vlookup(B9,'Tax Projection'!$A$43:$B$57,2,False),"")
    "projected_balance": {
        "formula": "IFERROR(IF(year > 0, VLOOKUP(year, tax_projection_table, 2, FALSE), ''), '')",
        "source": "macros.gs:30",
        "description": "Lookup projected tax balance for a given tax year",
        "implementation": """
            def calculate_projected_balance(year: int, tax_projection_table: dict) -> Decimal:
                if year <= 0:
                    return Decimal('0')
                return tax_projection_table.get(year, Decimal('0'))
        """
    },
    
    # Estimated AGI Calculation (from wi_service.py:236)
    # Formula: Estimated AGI = Total Income - (SE Income * 0.0765)
    "estimated_agi": {
        "formula": "Total Income - (SE Income * 0.0765)",
        "source": "backend/app/services/wi_service.py:236",
        "description": "Calculate estimated Adjusted Gross Income",
        "se_tax_adjustment_factor": 0.0765,  # 7.65% SE tax adjustment
        "implementation": """
            def calculate_estimated_agi(
                total_income: Decimal,
                se_income: Decimal
            ) -> Decimal:
                se_tax_adjustment = se_income * Decimal('0.0765')
                return total_income - se_tax_adjustment
        """
    },
    
    # SE Income Adjustment (from tax-calculations.md)
    # Adjusted SE Income = SE Income * (1 - 0.0765)
    "se_income_adjusted": {
        "formula": "SE Income * (1 - 0.0765)",
        "source": "tax-calculations.md:140",
        "description": "Adjust SE income for tax calculations",
        "implementation": """
            def adjust_se_income(se_income: Decimal) -> Decimal:
                return se_income * Decimal('0.9235')  # 1 - 0.0765
        """
    },
    
    # Tax Projection Calculation (from new_ti_utils.py:1817)
    # Complex calculation handling TP/Spouse split, multiple years, SE income
    "tax_projection": {
        "source": "backend/app/utils/new_ti_utils.py:1817",
        "description": "Calculate tax projections for taxpayer and spouse",
        "components": {
            "income_calculation": "Sum income by category (No SE, SE, 1099R Gross, 1099R Taxable, SSA, etc.)",
            "withholding_calculation": "Sum federal withholding",
            "split_returns": "Handle TP vs Spouse based on SSN matching",
            "se_adjustment": "Apply 0.9235 multiplier to SE income",
            "projected_tax": "Apply tax brackets based on filing status and income"
        }
    }
}

# ============================================================================
# === WI FORM CATEGORIZATION RULES (from wi_patterns.py) ====================
# ============================================================================

WI_CATEGORIZATION_RULES = {
    # From form_patterns dict in wi_patterns.py
    # Each form type has: pattern, category, fields, calculation
    
    "W-2": {
        "category": "Non-SE",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Wages, Tips, and Other Compensation",
        "withholding_calculation": "Federal income tax withheld",
        "source": "wi_patterns.py:187"
    },
    
    "1099-NEC": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "income_calculation": "Non-Employee Compensation",
        "withholding_calculation": "Federal income tax withheld",
        "source": "wi_patterns.py:50"
    },
    
    "1099-MISC": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "income_calculation": "Sum of: Non-Employee Compensation, Medical Payments, Fishing Income, Rents, Royalties, Attorney Fees, Other Income, Substitute for Dividends",
        "withholding_calculation": "Federal income tax withheld + Tax Withheld",
        "source": "wi_patterns.py:3"
    },
    
    "1099-K": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "threshold": 600,  # From AI Glossary - needs verification
        "income_calculation": "Gross amount of payment card/third party transactions",
        "withholding_calculation": "Federal income tax withheld",
        "source": "wi_patterns.py:69"
    },
    
    "1099-B": {
        "category": "Neither",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Proceeds - Cost or Basis (Gain/Loss)",
        "withholding_calculation": "Federal income tax withheld",
        "source": "wi_patterns.py:273"
    },
    
    "1099-R": {
        "category": "Non-SE",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Taxable Amount OR Gross Distribution (if Distribution Codes 1-8 present)",
        "withholding_calculation": "Tax withheld",
        "source": "wi_patterns.py:231"
    },
    
    "SSA-1099": {
        "category": "Non-SE",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Filing status-dependent: 85% of Total Benefits Paid if income thresholds met",
        "filing_status_rules": {
            "Single/HOH": {"threshold": 25000},
            "MFS/MFJ": {"threshold": 34000}
        },
        "source": "wi_patterns.py:296"
    },
    
    "K-1 (Form 1065)": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "income_calculation": "Sum of: Royalties, Ordinary Income, Real Estate, Other Rental, Guaranteed Payments",
        "source": "wi_patterns.py:138"
    },
    
    "K-1 (Form 1041)": {
        "category": "Neither",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Net Rental Real Estate Income + Other Rental Income",
        "source": "wi_patterns.py:165"
    },
    
    # Additional forms from wi_patterns.py...
    # (1099-DIV, 1099-INT, 1099-G, 1099-S, 1099-PATR, 1042-S, etc.)
}

# ============================================================================
# === AT TRANSACTION CODE RULES (from at_codes.py) ==========================
# ============================================================================

AT_TRANSACTION_RULES = {
    # From AT_CODES list in at_codes.py
    # Each code has: code, meaning, date_note, amount_note, file_status_rules (if applicable)
    
    "150": {
        "meaning": "Return filed / tax assessed OR indicator that a return is still missing",
        "transaction_type": "return_filed",
        "starts_csed": True,
        "affects_balance": True,
        "indicates_collection_action": False,
        "file_status_rules": {
            "filed_if_text_contains": ["return filed", "tax assessed", "original return", "as filed"],
            "not_filed_if_text_contains": ["return not filed", "no return filed", "unfiled return", "missing return"]
        },
        "source": "at_codes.py:6"
    },
    
    "290": {
        "meaning": "Additional tax assessed",
        "transaction_type": "tax_assessment",
        "affects_balance": True,
        "indicates_collection_action": False,
        "source": "at_codes.py:27"
    },
    
    "291": {
        "meaning": "Tax abatement (reversal of tax)",
        "transaction_type": "tax_abatement",
        "affects_balance": True,
        "indicates_collection_action": False,
        "source": "at_codes.py:33"
    },
    
    "480": {
        "meaning": "Offer-in-Compromise (OIC) pending",
        "transaction_type": "oic_pending",
        "affects_csed": True,
        "csed_toll_days": "duration_of_oic_process",
        "indicates_collection_action": False,
        "source": "at_codes.py:82"
    },
    
    "482": {
        "meaning": "Offer-in-Compromise accepted",
        "transaction_type": "oic_accepted",
        "affects_csed": True,
        "csed_toll_days": 30,  # Extra 30 days for accepted OIC
        "source": "at_codes.py:87"
    },
    
    "520": {
        "meaning": "Litigation / CI / collection freeze",
        "transaction_type": "collection_freeze",
        "affects_csed": True,
        "csed_toll_days": "duration_of_freeze",
        "indicates_collection_action": True,
        "source": "at_codes.py:94"
    },
    
    "530": {
        "meaning": "Account classified Currently Not Collectible (CNC)",
        "transaction_type": "cnc",
        "indicates_collection_action": False,
        "source": "at_codes.py:99"
    },
    
    "780": {
        "meaning": "Account included in bankruptcy",
        "transaction_type": "bankruptcy",
        "affects_csed": True,
        "csed_toll_days": "duration_of_bankruptcy + 180",  # 6 months after bankruptcy
        "source": "at_codes.py:162"
    },
    
    "971": {
        "meaning": "Notice of levy/garnishment (CDP request)",
        "transaction_type": "levy_precursor",
        "affects_csed": True,
        "csed_toll_days": "duration_of_cdp_process",
        "indicates_collection_action": True,
        "source": "at_codes.py - needs verification"
    },
    
    # Additional codes from at_codes.py...
    # (300, 301, 306, 320, 420, 424, 430, 460, 570, 571, 599, 610, 670, etc.)
}

# ============================================================================
# === CSED CALCULATION RULES (from csed_utils.py and ti_populator.py) ======
# ============================================================================

CSED_CALCULATION_RULES = {
    # Base CSED: 10 years from return filed date (code 150)
    "base_csed": {
        "formula": "Return Filed Date + 10 years",
        "source": "ti_populator.py:646",
        "implementation": "filed_date + timedelta(days=3652)"  # 10 years
    },
    
    # Bankruptcy Tolling (from ti_populator.py:653-657)
    "bankruptcy": {
        "start_code": "520",  # Bankruptcy opened
        "end_code": "521",    # Bankruptcy closed
        "toll_days": "interval_days + 180",  # 6 months after bankruptcy
        "source": "ti_populator.py:653",
        "description": "If bankruptcy is open, CSED is OPEN. Otherwise, add interval + 6 months."
    },
    
    # OIC Tolling (from ti_populator.py:659-665)
    "oic": {
        "start_code": "480",  # OIC pending
        "end_codes": ["481", "482", "483"],  # OIC closed
        "toll_days": "interval_days + (30 if code in {481, 482} else 0)",
        "source": "ti_populator.py:659",
        "description": "Add interval days, plus 30 extra days for accepted OIC (481/482)"
    },
    
    # CDP Tolling (from ti_populator.py:670-675)
    "cdp": {
        "start_code": "971",  # CDP request
        "end_code": "971",    # CDP resolved (same code, different explanation)
        "toll_days": "interval_days",
        "source": "ti_populator.py:670",
        "description": "Add duration of CDP process"
    },
    
    # Penalty Codes (from ti_populator.py:677-686)
    "penalty_276": {
        "code": "276",
        "toll_days": 3650 + 30,  # 10 years + 1 month
        "source": "ti_populator.py:678"
    },
    
    "penalty_196": {
        "code": "196",
        "toll_days": 3650 + 30,  # 10 years + 1 month
        "source": "ti_populator.py:681"
    },
    
    "penalty_971": {
        "code": "971",
        "toll_days": 3650,  # 10 years
        "source": "ti_populator.py:684"
    }
}

# ============================================================================
# === MACRO AUTOMATION LOGIC (from macros.gs) ===============================
# ============================================================================

MACRO_AUTOMATION_LOGIC = {
    # WI to TI Transfer (from macros.gs:433-525)
    "wi_to_ti_transfer": {
        "source": "macros.gs:433",
        "description": "Transfer data from WI Raw Data sheets to Tax Investigation sheet",
        "logic": {
            "source_sheets": "WI Raw Data 25 through 00, then 99 through 90",
            "source_cells": "AR7:AR10, AR32:AR35, AR57:AR60 (based on AK3, AK28, AK53)",
            "destination": "Tax Investigation sheet, columns Q:T (rows 9-49)",
            "matching": "Match AK values (normalized) to Tax Investigation column D (normalized)",
            "overwrite_mode": "last-wins (later sheets overwrite earlier)",
            "implementation": """
                for each WI sheet in order (25->00, 99->90):
                    read AK column (AK1:AK60)
                    extract AK3, AK28, AK53 values
                    normalize these values
                    match to Tax Investigation column D (normalized)
                    if match found:
                        read AR7:AR10, AR32:AR35, AR57:AR60
                        write to corresponding Q:T row
            """
        }
    },
    
    # NoAmendmentABC / Congrats (from macros.gs:605-942)
    "classify_unfiled_returns": {
        "source": "macros.gs:605,782",
        "description": "Classify unfiled returns as 1099 or W2 based on WI data",
        "logic": {
            "find_unfiled": "Scan Tax Investigation rows 9-49, find 'Return Filed' = 'unfiled'",
            "extract_year": "Parse tax year from 'Tax Year' column",
            "check_wi_sheet": "Check corresponding 'WI Raw Data YY' sheet for 1099 keywords",
            "keywords": ["1099-K", "1099-MISC", "1099-NEC", "1099-PATR", "1099-S", "K-1 (Form 1041)", "K-1 (Form 1120S)", "K-1 (Form 1065)"],
            "classification": {
                "has_1099": "First return for that year becomes 'Tax Prep 1099', others become 'Tax Prep W2'",
                "no_1099": "All returns become 'Tax Prep W2'"
            },
            "output": {
                "D53+": "Tax Prep 1099 / Tax Prep W2 labels",
                "F53+": "Counts for each type",
                "G53/I53": "Tax Planning (General Withholdings) = 1, Federal Resolution (ABC) = 1",
                "M55+": "Service codes (COMPLIANCE, 1040 – W2, 1040 – 1099, RESO, ABC, NOTES)",
                "L55+": "Mapped values (1, 1, 2, Info)"
            }
        }
    },
    
    # AURcheck (from macros.gs:304-357)
    "aur_check": {
        "source": "macros.gs:304",
        "description": "Link tax periods from Tax Investigation to AT Raw Data",
        "logic": {
            "link_periods": "Copy Tax Investigation column D (rows 9-49) to AUR sheet column A",
            "vlookup_filing_status": "VLOOKUP from AT Raw Data column C (filing status)",
            "vlookup_filed_status": "VLOOKUP from AT Raw Data column B (filed/unfiled)",
            "vlookup_account_balance": "VLOOKUP from AT Raw Data column G (account balance)",
            "hide_bold_rows": "Hide rows in column D where text is bold (manual entries)"
        }
    },
    
    # ResoOptionsPatch (from macros.gs:277-302)
    "reso_options_patch": {
        "source": "macros.gs:277",
        "description": "Link Logiqs Raw Data to Tax Investigation Resolution Options",
        "logic": {
            "D184": "='Logiqs Raw Data'!C61",
            "D185": "='logiqs raw data'!C76",
            "D186": "=SUM('logiqs raw data'!AL7:AL8)",
            "E186": "=SUM('logiqs raw data'!AK7:AK8)",
            "D187": "='logiqs raw data'!AL5",
            "E188": "='logiqs raw data'!AL4",
            "D189": "='logiqs raw data'!B79",
            "D190": "='logiqs raw data'!C80",
            "D194": "='logiqs raw data'!B87",
            "D195": "='logiqs raw data'!B88",
            "D196": "='logiqs raw data'!B90"
        }
    }
}

# ============================================================================
# === AI GLOSSARY REFERENCE (needs manual extraction from Excel) ============
# ============================================================================

AI_GLOSSARY_REFERENCE = {
    "file_location": "tax-sheet-extraction/AI Glossary.xlsx",
    "sheets": {
        "WI Types": {
            "description": "Form categorization rules, line items, resolution options",
            "columns": [
                "Form Code", "Form Full Name", "Category", "Line Item for TI",
                "Is Self Employment", "Include in Projection", "Affects Resolution Options",
                "Resolution Income Asset", "Form 433 Line", "Additional fields..."
            ],
            "action_required": "Extract all form types and their rules from this sheet"
        },
        "LevyGarnishment": {
            "description": "AT transaction code rules, levy indicators, collection actions",
            "columns": [
                "Code", "Description", "Transaction Type", "Is Levy Indicator",
                "Is Lien Indicator", "Affects Balance", "Indicates Collection Action",
                "CSED Toll Days", "Good Code", "Bad Code", "Additional fields..."
            ],
            "action_required": "Extract all transaction codes and their rules"
        },
        "CSEDs": {
            "description": "CSED calculation rules, tolling events, start/end codes",
            "columns": [
                "Event Category", "Start Code", "Start Description",
                "End Code", "End Description", "Standard Days (3652 = 10 years)",
                "Additional Toll Days", "Additional fields..."
            ],
            "action_required": "Extract all tolling rules and CSED calculation logic"
        },
        "Column G Status": {
            "description": "Status code definitions, next actions",
            "columns": [
                "Status Code", "Description", "Next Actions", "Additional fields..."
            ],
            "action_required": "Extract all status definitions"
        }
    },
    "note": "This Excel file must be manually reviewed and extracted. The structure above is inferred from usage patterns."
}

# ============================================================================
# === SUMMARY INCOME CALCULATIONS (from wi_service.py) ======================
# ============================================================================

SUMMARY_CALCULATIONS = {
    "wi_summary": {
        "source": "backend/app/services/wi_service.py:205",
        "components": {
            "total_years": "Count of unique years in data",
            "total_forms": "Sum of form counts across all years",
            "by_year": {
                "se_income": "Sum of Income where Category = 'SE'",
                "se_withholding": "Sum of Withholding where Category = 'SE'",
                "nonse_income": "Sum of Income where Category = 'Non-SE'",
                "nonse_withholding": "Sum of Withholding where Category = 'Non-SE'",
                "other_income": "Sum of Income where Category in ('Other', 'Neither')",
                "other_withholding": "Sum of Withholding where Category in ('Other', 'Neither')",
                "total_income": "se_income + nonse_income + other_income",
                "total_withholding": "se_withholding + nonse_withholding + other_withholding",
                "estimated_agi": "total_income - (se_income * 0.0765)",
                "number_of_forms": "Count of forms for this year"
            }
        }
    }
}

# ============================================================================
# === EXPORT FUNCTIONS =======================================================
# ============================================================================

def get_all_tax_calculations():
    """Return all tax calculation formulas."""
    return TAX_CALCULATIONS

def get_all_wi_rules():
    """Return all WI form categorization rules."""
    return WI_CATEGORIZATION_RULES

def get_all_at_rules():
    """Return all AT transaction code rules."""
    return AT_TRANSACTION_RULES

def get_all_csed_rules():
    """Return all CSED calculation rules."""
    return CSED_CALCULATION_RULES

def get_all_macro_logic():
    """Return all macro automation logic."""
    return MACRO_AUTOMATION_LOGIC

def get_all_business_rules():
    """Return complete business rules dictionary."""
    return {
        "tax_calculations": TAX_CALCULATIONS,
        "wi_categorization": WI_CATEGORIZATION_RULES,
        "at_transaction_rules": AT_TRANSACTION_RULES,
        "csed_calculation": CSED_CALCULATION_RULES,
        "macro_automation": MACRO_AUTOMATION_LOGIC,
        "summary_calculations": SUMMARY_CALCULATIONS,
        "ai_glossary_reference": AI_GLOSSARY_REFERENCE
    }

