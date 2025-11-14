"""
Resolution Calculator API Endpoints
Provides comprehensive resolution strategy analysis
"""

from fastapi import APIRouter, HTTPException, Depends, Query
from typing import Dict, Any, Optional
from decimal import Decimal
from supabase import Client

from app.database import get_supabase_client

router = APIRouter()


@router.get("/analyze/{case_id}")
async def analyze_resolution_strategies(
    case_id: str,
    total_liability: Optional[float] = Query(None),
    monthly_di: Optional[float] = Query(None),
    asset_equity: Optional[float] = Query(None),
    supabase: Client = Depends(get_supabase_client)
):
    """
    Calculate comprehensive resolution strategy analysis
    
    If parameters not provided, fetches from database
    """
    try:
        from app.services.resolution_calculator import calculate_resolution_analysis
        
        result = await calculate_resolution_analysis(
            supabase,
            case_id,
            Decimal(str(total_liability)) if total_liability else None,
            Decimal(str(monthly_di)) if monthly_di else None,
            Decimal(str(asset_equity)) if asset_equity else None
        )
        
        return {"data": result}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[RESOLUTION] ERROR in analyze: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/scenario/{case_id}")
async def create_what_if_scenario(
    case_id: str,
    scenario_name: str,
    adjusted_di: Optional[float] = None,
    adjusted_asset_equity: Optional[float] = None,
    adjusted_liability: Optional[float] = None,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Create a what-if scenario with adjusted parameters
    """
    try:
        from app.services.resolution_calculator import calculate_resolution_analysis
        
        # Get case UUID
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Calculate with adjusted parameters
        result = await calculate_resolution_analysis(
            supabase,
            case_id,
            Decimal(str(adjusted_liability)) if adjusted_liability else None,
            Decimal(str(adjusted_di)) if adjusted_di else None,
            Decimal(str(adjusted_asset_equity)) if adjusted_asset_equity else None
        )
        
        # Save scenario
        scenario_data = {
            "case_id": case_uuid,
            "scenario_name": scenario_name,
            "adjusted_disposable_income": float(adjusted_di) if adjusted_di else None,
            "adjusted_asset_equity": float(adjusted_asset_equity) if adjusted_asset_equity else None,
            "adjusted_liability": float(adjusted_liability) if adjusted_liability else None
        }
        
        # Get the analysis ID (most recent)
        analysis_response = supabase.table("resolution_analyses").select("id").eq(
            "case_id", case_uuid
        ).order("analysis_date", desc=True).limit(1).execute()
        
        if analysis_response.data:
            scenario_data["resolution_analysis_id"] = analysis_response.data[0]["id"]
        
        supabase.table("resolution_scenarios").insert(scenario_data).execute()
        
        return {
            "scenario": scenario_data,
            "analysis": result
        }
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[RESOLUTION] ERROR creating scenario: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/scenarios/{case_id}")
async def get_scenarios(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get all what-if scenarios for a case
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        scenarios_response = supabase.table("resolution_scenarios").select(
            "*, resolution_analyses(*)"
        ).eq("case_id", case_uuid).order("created_at", desc=True).execute()
        
        return {"data": scenarios_response.data}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[RESOLUTION] ERROR getting scenarios: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/history/{case_id}")
async def get_analysis_history(
    case_id: str,
    limit: int = Query(10, ge=1, le=100),
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get historical resolution analyses for a case
    """
    try:
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        analyses_response = supabase.table("resolution_analyses").select("*").eq(
            "case_id", case_uuid
        ).order("analysis_date", desc=True).limit(limit).execute()
        
        return {"data": analyses_response.data}
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[RESOLUTION] ERROR getting history: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))

