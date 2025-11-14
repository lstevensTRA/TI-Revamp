"""
Calculation endpoints
Replicates Google Sheets calculation logic
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import List, Optional, Dict, Any
from decimal import Decimal
from datetime import date, datetime
from pydantic import BaseModel

from app.database import get_supabase_client
from app.services.calculations import (
    calculate_tax_projection,
    calculate_wi_summary,
    calculate_csed,
    calculate_disposable_income,
    calculate_resolution_options,
)
from supabase import Client

router = APIRouter()


# Request/Response Models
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


class CSEDCalculationRequest(BaseModel):
    tax_year_id: str


class DisposableIncomeRequest(BaseModel):
    case_id: str
    monthly_income: Decimal
    monthly_expenses: Dict[str, Decimal]
    use_irs_standards: bool = True


class ResolutionOptionsRequest(BaseModel):
    case_id: str
    total_tax_liability: Decimal
    disposable_income_monthly: Decimal
    asset_equity: Decimal = Decimal("0")
    filing_status: str
    months_remaining_csed: Optional[int] = None


@router.post("/tax_projection", response_model=TaxProjectionResponse)
async def calculate_tax_projection_endpoint(
    request: TaxProjectionRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """Calculate tax projection for a case and year"""
    try:
        result = await calculate_tax_projection(
            supabase, request.case_id, request.year
        )
        return TaxProjectionResponse(**result)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/wi_summary")
async def calculate_wi_summary_endpoint(
    request: WISummaryRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """Calculate WI summary statistics"""
    try:
        result = await calculate_wi_summary(
            supabase, request.case_id, request.year
        )
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/csed")
async def calculate_csed_endpoint(
    request: CSEDCalculationRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """Calculate CSED for a tax year"""
    try:
        result = await calculate_csed(supabase, request.tax_year_id)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/disposable_income")
async def calculate_disposable_income_endpoint(
    request: DisposableIncomeRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """Calculate disposable income"""
    try:
        result = await calculate_disposable_income(
            supabase,
            request.case_id,
            request.monthly_income,
            request.monthly_expenses,
            request.use_irs_standards,
        )
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/resolution_options")
async def calculate_resolution_options_endpoint(
    request: ResolutionOptionsRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Calculate Resolution Options (Installment Agreement, Offer in Compromise, CNC)
    
    This is the MISSING calculator that needs to be built.
    """
    try:
        result = await calculate_resolution_options(
            supabase,
            request.case_id,
            request.total_tax_liability,
            request.disposable_income_monthly,
            request.asset_equity,
            request.filing_status,
            request.months_remaining_csed,
        )
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

