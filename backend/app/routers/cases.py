"""
Case data endpoints
CRUD operations for cases, tax years, income documents, etc.
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import List, Optional
from pydantic import BaseModel
from supabase import Client

from app.database import get_supabase_client

router = APIRouter()


class CaseResponse(BaseModel):
    id: str
    case_number: str
    status_code: Optional[str] = None
    client_id: Optional[str] = None


@router.get("/{case_id}")
async def get_case(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """Get case by ID"""
    response = supabase.table("cases").select("*").eq("id", case_id).execute()
    
    if not response.data:
        raise HTTPException(status_code=404, detail="Case not found")
    
    return response.data[0]


@router.get("/{case_id}/tax_years")
async def get_tax_years(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """Get all tax years for a case"""
    # First, get the case by case_number to get the UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    
    if not case_response.data:
        raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
    
    case_uuid = case_response.data[0]["id"]
    
    # Now get tax years using the case UUID
    response = supabase.table("tax_years").select("*").eq("case_id", case_uuid).order("year", desc=True).execute()
    return response.data


@router.get("/{case_id}/income_documents")
async def get_income_documents(
    case_id: str,
    tax_year_id: Optional[str] = None,
    supabase: Client = Depends(get_supabase_client)
):
    """Get income documents for a case"""
    # First, get the case by case_number to get the UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    
    if not case_response.data:
        raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
    
    case_uuid = case_response.data[0]["id"]
    
    # Get tax year IDs for this case
    tax_years_response = supabase.table("tax_years").select("id").eq("case_id", case_uuid).execute()
    tax_year_ids = [ty["id"] for ty in tax_years_response.data] if tax_years_response.data else []
    
    if not tax_year_ids:
        return []
    
    # Query income documents
    query = supabase.table("income_documents").select("*, tax_years(*)")
    
    if tax_year_id:
        query = query.eq("tax_year_id", tax_year_id)
    else:
        query = query.in_("tax_year_id", tax_year_ids)
    
    response = query.execute()
    return response.data


@router.get("/{case_id}/account_activity")
async def get_account_activity(
    case_id: str,
    tax_year_id: Optional[str] = None,
    supabase: Client = Depends(get_supabase_client)
):
    """Get account activity (AT transactions) for a case"""
    # First, get the case by case_number to get the UUID
    case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
    
    if not case_response.data:
        raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
    
    case_uuid = case_response.data[0]["id"]
    
    # Get tax year IDs for this case
    tax_years_response = supabase.table("tax_years").select("id").eq("case_id", case_uuid).execute()
    tax_year_ids = [ty["id"] for ty in tax_years_response.data] if tax_years_response.data else []
    
    if not tax_year_ids:
        return []
    
    # Query account activity
    query = supabase.table("account_activity").select("*, tax_years(*)")
    
    if tax_year_id:
        query = query.eq("tax_year_id", tax_year_id)
    else:
        query = query.in_("tax_year_id", tax_year_ids)
    
    response = query.execute()
    return response.data

