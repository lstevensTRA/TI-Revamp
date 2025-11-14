"""
API Endpoints for Tax Calculations
====================================

These endpoints replicate the calculation logic from Google Sheets in a modern
web app format. They replace the sheet formulas and macro automation.

Source: business_logic_extraction.py, macros.gs, TI sheet formulas
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import Optional, List, Dict, Any
from decimal import Decimal
from datetime import date, datetime
import asyncpg
from pydantic import BaseModel

router = APIRouter(prefix="/api/calculations", tags=["Tax Calculations"])

# ============================================================================
# === REQUEST/RESPONSE MODELS ===============================================
# ============================================================================

class TaxProjectionRequest(BaseModel):
    case_id: str
    year: int

class TaxProjectionResponse(BaseModel):
    total_income: Decimal
    total_withholding: Decimal
    se_income: Decimal
    nonse_income: Decimal
    projected_tax: Decimal
    projected_refund_or_owed: Decimal
    estimated_agi: Decimal

class WISummaryRequest(BaseModel):
    case_id: str
    year: Optional[int] = None

class WISummaryResponse(BaseModel):
    year: int
    total_forms: int
    se_income: Decimal
    se_withholding: Decimal
    nonse_income: Decimal
    nonse_withholding: Decimal
    other_income: Decimal
    other_withholding: Decimal
    total_income: Decimal
    total_withholding: Decimal
    estimated_agi: Decimal

class CSEDCalculationRequest(BaseModel):
    tax_year_id: str

class CSEDCalculationResponse(BaseModel):
    tax_year_id: str
    return_filed_date: Optional[date]
    base_csed_date: Optional[date]
    calculated_csed_date: Optional[date]
    is_open: bool
    tolling_events: List[Dict[str, Any]]

# ============================================================================
# === DATABASE DEPENDENCY ===================================================
# ============================================================================

# This would be your actual database connection pool
# async def get_db():
#     async with asyncpg.create_pool(...) as pool:
#         yield pool

# For now, using placeholder
async def get_db():
    # Replace with actual Supabase/PostgreSQL connection
    pass

# ============================================================================
# === TAX PROJECTION CALCULATIONS ===========================================
# ============================================================================

@router.post("/tax_projection", response_model=TaxProjectionResponse)
async def calculate_tax_projection(
    request: TaxProjectionRequest,
    db = Depends(get_db)
):
    """
    Calculate tax projection for a case and year.
    
    Replaces the Tax Projection sheet calculations.
    Uses the EXACT formulas from TI sheet cells.
    
    Source:
    - macros.gs:30 (ProjectedBalance formula)
    - new_ti_utils.py:1817 (_calculate_tax_projections)
    - business_logic_extraction.py:TAX_CALCULATIONS
    
    Returns:
    - Total income (with SE adjustment)
    - Total withholding
    - Projected tax (using tax brackets)
    - Projected refund or amount owed
    - Estimated AGI
    """
    # Call the database function
    async with db.acquire() as conn:
        row = await conn.fetchrow(
            """
            SELECT * FROM calculate_tax_projection(
                $1::uuid,
                $2::integer
            )
            """,
            request.case_id,
            request.year
        )
    
    if not row:
        raise HTTPException(
            status_code=404,
            detail=f"No data found for case {request.case_id}, year {request.year}"
        )
    
    return TaxProjectionResponse(
        total_income=row['total_income'],
        total_withholding=row['total_withholding'],
        se_income=row['se_income'],
        nonse_income=row['nonse_income'],
        projected_tax=row['projected_tax'],
        projected_refund_or_owed=row['projected_refund_or_owed'],
        estimated_agi=row['estimated_agi']
    )

@router.post("/tax_projection/all_years")
async def calculate_tax_projection_all_years(
    case_id: str,
    db = Depends(get_db)
):
    """
    Calculate tax projections for all years in a case.
    
    Replaces the Tax Projection tab calculations for multiple years.
    """
    # Get all tax years for this case
    async with db.acquire() as conn:
        years = await conn.fetch(
            """
            SELECT year FROM tax_years
            WHERE case_id = $1::uuid
            ORDER BY year DESC
            """,
            case_id
        )
    
    results = []
    for year_row in years:
        year = year_row['year']
        projection = await calculate_tax_projection(
            TaxProjectionRequest(case_id=case_id, year=year),
            db
        )
        results.append({
            "year": year,
            **projection.dict()
        })
    
    return {"case_id": case_id, "projections": results}

# ============================================================================
# === WI SUMMARY CALCULATIONS ===============================================
# ============================================================================

@router.post("/wi_summary", response_model=List[WISummaryResponse])
async def calculate_wi_summary(
    request: WISummaryRequest,
    db = Depends(get_db)
):
    """
    Calculate WI summary statistics for a case.
    
    Replaces the WI Summary tab calculations.
    Uses the EXACT formulas from wi_service.py:205.
    
    Source:
    - backend/app/services/wi_service.py:205 (calculate_summary)
    - business_logic_extraction.py:SUMMARY_CALCULATIONS
    
    Returns:
    - By-year breakdown with SE/Non-SE/Other income and withholding
    - Total income and withholding
    - Estimated AGI (Total Income - SE Tax Adjustment)
    """
    async with db.acquire() as conn:
        rows = await conn.fetch(
            """
            SELECT * FROM calculate_wi_summary(
                $1::uuid,
                $2::integer
            )
            """,
            request.case_id,
            request.year
        )
    
    return [
        WISummaryResponse(
            year=row['year'],
            total_forms=row['total_forms'],
            se_income=row['se_income'],
            se_withholding=row['se_withholding'],
            nonse_income=row['nonse_income'],
            nonse_withholding=row['nonse_withholding'],
            other_income=row['other_income'],
            other_withholding=row['other_withholding'],
            total_income=row['total_income'],
            total_withholding=row['total_withholding'],
            estimated_agi=row['estimated_agi']
        )
        for row in rows
    ]

# ============================================================================
# === CSED CALCULATIONS =====================================================
# ============================================================================

@router.post("/csed", response_model=CSEDCalculationResponse)
async def calculate_csed(
    request: CSEDCalculationRequest,
    db = Depends(get_db)
):
    """
    Calculate CSED (Collection Statute Expiration Date) for a tax year.
    
    Replaces the CSED calculations from TI sheet.
    Uses the EXACT logic from ti_populator.py:640-692.
    
    Source:
    - backend/app/utils/ti_populator.py:640-692 (CSED calculation)
    - backend/app/utils/csed_utils.py (tolling event matching)
    - business_logic_extraction.py:CSED_CALCULATION_RULES
    
    Returns:
    - Return filed date
    - Base CSED (10 years from filed date)
    - Calculated CSED (after tolling adjustments)
    - List of tolling events
    """
    async with db.acquire() as conn:
        # Get tax year info
        tax_year = await conn.fetchrow(
            """
            SELECT id, year, return_filed_date, base_csed_date
            FROM tax_years
            WHERE id = $1::uuid
            """,
            request.tax_year_id
        )
        
        if not tax_year:
            raise HTTPException(
                status_code=404,
                detail=f"Tax year {request.tax_year_id} not found"
            )
        
        # Calculate CSED
        csed_date = await conn.fetchval(
            """
            SELECT calculate_csed($1::uuid)
            """,
            request.tax_year_id
        )
        
        # Get tolling events
        tolling_events = await conn.fetch(
            """
            SELECT 
                tolling_type,
                start_code,
                start_date,
                end_code,
                end_date,
                interval_days,
                additional_toll_days,
                total_toll_days,
                is_open
            FROM csed_tolling_events
            WHERE tax_year_id = $1::uuid
            ORDER BY start_date
            """,
            request.tax_year_id
        )
    
    return CSEDCalculationResponse(
        tax_year_id=request.tax_year_id,
        return_filed_date=tax_year['return_filed_date'],
        base_csed_date=tax_year['base_csed_date'],
        calculated_csed_date=csed_date,
        is_open=csed_date is None,  # If NULL, CSED is OPEN
        tolling_events=[dict(event) for event in tolling_events]
    )

# ============================================================================
# === INCOME DOCUMENT CATEGORIZATION =========================================
# ============================================================================

@router.get("/categorize_income_document/{doc_type}")
async def categorize_income_document_endpoint(
    doc_type: str,
    db = Depends(get_db)
):
    """
    Categorize an income document using WI type rules.
    
    Replaces the categorization logic from wi_patterns.py.
    Uses rules from AI Glossary.
    
    Source:
    - backend/app/utils/wi_patterns.py (form_patterns)
    - business_logic_extraction.py:WI_CATEGORIZATION_RULES
    
    Returns:
    - Category (SE, Non-SE, Neither)
    - Is self employment
    - Include in projection
    - Affects resolution options
    """
    async with db.acquire() as conn:
        row = await conn.fetchrow(
            """
            SELECT * FROM categorize_income_document($1)
            """,
            doc_type
        )
    
    if not row:
        raise HTTPException(
            status_code=404,
            detail=f"Document type {doc_type} not found in rules"
        )
    
    return dict(row)

# ============================================================================
# === AT TRANSACTION PROCESSING =============================================
# ============================================================================

@router.get("/process_irs_transaction/{code}")
async def process_irs_transaction_endpoint(
    code: str,
    db = Depends(get_db)
):
    """
    Process an IRS transaction code using AT transaction rules.
    
    Replaces the transaction interpretation logic from at_codes.py.
    Uses rules from AI Glossary.
    
    Source:
    - backend/app/utils/at_codes.py (AT_CODES)
    - business_logic_extraction.py:AT_TRANSACTION_RULES
    
    Returns:
    - Transaction type
    - Affects balance
    - Indicates collection action
    - Affects CSED
    - CSED toll days
    - Starts CSED
    """
    async with db.acquire() as conn:
        row = await conn.fetchrow(
            """
            SELECT * FROM process_irs_transaction($1)
            """,
            code
        )
    
    if not row:
        raise HTTPException(
            status_code=404,
            detail=f"Transaction code {code} not found in rules"
        )
    
    return dict(row)

# ============================================================================
# === BATCH PROCESSING (replaces macro automation) ==========================
# ============================================================================

@router.post("/process/wi_to_ti_transfer")
async def process_wi_to_ti_transfer(
    case_id: str,
    db = Depends(get_db)
):
    """
    Process WI to TI transfer (replaces runWITransfers macro).
    
    Replicates the logic from macros.gs:433-525.
    
    This function:
    1. Reads income documents for all years
    2. Transfers calculated data to tax projections
    3. Updates tax year calculated fields
    
    Source:
    - macros.gs:433 (runWITransfers function)
    - business_logic_extraction.py:MACRO_AUTOMATION_LOGIC
    """
    async with db.acquire() as conn:
        # Get all tax years for this case
        tax_years = await conn.fetch(
            """
            SELECT id, year FROM tax_years
            WHERE case_id = $1::uuid
            ORDER BY year DESC
            """,
            case_id
        )
        
        transferred_count = 0
        
        for tax_year in tax_years:
            # Calculate projection for this year
            projection = await calculate_tax_projection(
                TaxProjectionRequest(case_id=case_id, year=tax_year['year']),
                db
            )
            
            # Update or insert tax projection
            await conn.execute(
                """
                INSERT INTO tax_projections (
                    case_id, tax_period, tp_income, tp_withholding,
                    combined_income, combined_withholding, projected_tax,
                    projected_refund_or_owed
                ) VALUES (
                    $1::uuid, $2::text, $3::numeric, $4::numeric,
                    $5::numeric, $6::numeric, $7::numeric, $8::numeric
                )
                ON CONFLICT (case_id, tax_period) DO UPDATE SET
                    tp_income = EXCLUDED.tp_income,
                    tp_withholding = EXCLUDED.tp_withholding,
                    combined_income = EXCLUDED.combined_income,
                    combined_withholding = EXCLUDED.combined_withholding,
                    projected_tax = EXCLUDED.projected_tax,
                    projected_refund_or_owed = EXCLUDED.projected_refund_or_owed,
                    updated_at = NOW()
                """,
                case_id,
                str(tax_year['year']),
                projection.tp_income,
                projection.tp_withholding,
                projection.total_income,
                projection.total_withholding,
                projection.projected_tax,
                projection.projected_refund_or_owed
            )
            
            transferred_count += 1
    
    return {
        "case_id": case_id,
        "years_processed": transferred_count,
        "status": "success"
    }

@router.post("/process/classify_unfiled_returns")
async def classify_unfiled_returns(
    case_id: str,
    db = Depends(get_db)
):
    """
    Classify unfiled returns as 1099 or W2 (replaces NoAmendmentABC/Congrats macros).
    
    Replicates the logic from macros.gs:605-942.
    
    This function:
    1. Finds unfiled tax years
    2. Checks WI data for 1099 keywords
    3. Classifies returns as 1099 or W2
    4. Returns service codes for Logiqs
    
    Source:
    - macros.gs:605 (NoAmendmentABC function)
    - macros.gs:782 (Congrats function)
    - business_logic_extraction.py:MACRO_AUTOMATION_LOGIC
    """
    # 1099 keywords to check
    KEYWORDS = [
        '1099-K', '1099-MISC', '1099-NEC', '1099-PATR', '1099-S',
        'K-1 (Form 1041)', 'K-1 (Form 1120S)', 'K-1 (Form 1065)'
    ]
    
    async with db.acquire() as conn:
        # Get unfiled tax years
        unfiled_years = await conn.fetch(
            """
            SELECT id, year FROM tax_years
            WHERE case_id = $1::uuid
              AND return_filed = false
            ORDER BY year DESC
            """,
            case_id
        )
        
        results = []
        count_1099 = 0
        count_w2 = 0
        
        for tax_year in unfiled_years:
            year = tax_year['year']
            year_2digit = str(year)[-2:]
            
            # Check if any income documents for this year have 1099 keywords
            has_1099 = await conn.fetchval(
                """
                SELECT EXISTS(
                    SELECT 1 FROM income_documents id
                    JOIN tax_years ty ON id.tax_year_id = ty.id
                    WHERE ty.id = $1::uuid
                      AND id.document_type = ANY($2::text[])
                )
                """,
                tax_year['id'],
                KEYWORDS
            )
            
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

# ============================================================================
# === NOTES ==================================================================
# ============================================================================

"""
TODO: These endpoints need to be integrated with your actual:
1. Database connection pool (Supabase/PostgreSQL)
2. Authentication/authorization
3. Error handling and logging
4. Rate limiting
5. Request validation

The calculation logic is preserved from the Google Sheets system.
"""

