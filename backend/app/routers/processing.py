"""
Processing endpoints
Replaces macro automation functions
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import Dict, Any
from supabase import Client

from app.database import get_supabase_client
from app.services.processing import (
    process_wi_to_ti_transfer,
    classify_unfiled_returns,
)

router = APIRouter()


@router.post("/wi_to_ti_transfer")
async def process_wi_to_ti_transfer_endpoint(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Process WI to TI transfer (replaces runWITransfers macro)
    Replicates: macros.gs:433-525
    """
    try:
        result = await process_wi_to_ti_transfer(supabase, case_id)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/classify_unfiled_returns")
async def classify_unfiled_returns_endpoint(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Classify unfiled returns as 1099 or W2 (replaces NoAmendmentABC/Congrats macros)
    Replicates: macros.gs:605-942
    """
    try:
        result = await classify_unfiled_returns(supabase, case_id)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

