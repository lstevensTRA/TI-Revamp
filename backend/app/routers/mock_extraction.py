"""
Mock extraction endpoint for testing
Bypasses tiparser and creates realistic test data immediately
"""

from fastapi import APIRouter, HTTPException, Depends
from supabase import Client
from datetime import datetime
from decimal import Decimal

from app.database import get_supabase_client

router = APIRouter()


@router.post("/mock/extract/{case_id}")
async def mock_extraction(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Bypass tiparser and create realistic test data immediately
    
    This creates:
    - 3 years of tax returns (2021, 2022, 2023)
    - 10-15 AT transactions per year
    - 5-10 WI documents per year
    - Calculated projections
    - Resolution Options
    """
    
    # Import the populate function
    import sys
    import os
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    
    from populate_test_data import populate_test_case
    
    try:
        # Run the population script
        populate_test_case()
        
        return {
            "success": True,
            "case_id": case_id,
            "message": "Test data created successfully",
            "data": {
                "tax_years": 3,
                "at_transactions": 15,
                "wi_documents": 9,
                "status": "READY"
            }
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to create test data: {str(e)}")


@router.post("/mock/force-complete/{case_id}")
async def force_complete_extraction(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Mark extraction as complete and populate with test data
    """
    
    # Update case status
    supabase.table('cases').update({
        'status_code': 'READY',
        'updated_at': datetime.utcnow().isoformat()
    }).eq('case_number', case_id).execute()
    
    # Populate data
    from populate_test_data import populate_test_case
    populate_test_case()
    
    return {
        "success": True,
        "case_id": case_id,
        "status": "READY",
        "message": "Extraction marked complete and test data populated"
    }

