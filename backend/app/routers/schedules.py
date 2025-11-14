"""
Schedule generation endpoints
Generate and save interest/penalty schedules to database
"""

from fastapi import APIRouter, HTTPException, Depends
from typing import Dict, Any
from supabase import Client
from datetime import date, datetime

from app.database import get_supabase_client

router = APIRouter()


@router.post("/generate-schedules/{case_id}")
async def generate_schedules(
    case_id: str,
    tax_year: int = None,
    include_daily: bool = False,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Generate and save interest/penalty schedules for a case
    
    Args:
        case_id: Case ID
        tax_year: Specific tax year to generate (if None, generates for all years)
        include_daily: Whether to generate daily schedule (can be large)
    
    Returns:
        Summary of schedules generated
    """
    try:
        from app.services.schedule_calculator import (
            calculate_monthly_schedule,
            calculate_daily_schedule,
            save_schedules_to_database
        )
        from app.services.interest_calculator import calculate_interest_and_ia
        from decimal import Decimal
        
        # Get case UUID
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years
        query = supabase.table("tax_years").select(
            "id, year, calculated_tax_liability, return_filed_date, return_filed"
        ).eq("case_id", case_uuid)
        
        if tax_year:
            query = query.eq("year", tax_year)
        
        tax_years_response = query.execute()
        
        if not tax_years_response.data:
            raise HTTPException(status_code=404, detail="No tax years found for this case")
        
        # Get account activity for payments
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        account_activity_response = supabase.table("account_activity").select(
            "tax_year_id, activity_date, amount, irs_transaction_code"
        ).in_("tax_year_id", tax_year_ids).execute()
        
        # Group payments by tax year
        payments_by_year = {}
        for activity in account_activity_response.data:
            ty_id = activity["tax_year_id"]
            code = activity.get("irs_transaction_code", "")
            # Payment codes typically start with 6 or 8
            if code and (code.startswith("6") or code.startswith("8")):
                if ty_id not in payments_by_year:
                    payments_by_year[ty_id] = []
                activity_date = activity.get("activity_date")
                if activity_date:
                    if isinstance(activity_date, str):
                        activity_date = datetime.fromisoformat(activity_date.replace('Z', '+00:00')).date()
                    elif isinstance(activity_date, datetime):
                        activity_date = activity_date.date()
                payments_by_year[ty_id].append({
                    "date": activity_date,
                    "amount": abs(float(activity.get("amount", 0) or 0))
                })
        
        results = []
        today = date.today()
        
        for ty in tax_years_response.data:
            ty_id = ty["id"]
            year = ty["year"]
            tax_liability = Decimal(str(ty.get("calculated_tax_liability", 0) or 0))
            return_filed = ty.get("return_filed_date")
            return_filed_bool = ty.get("return_filed", False)
            
            if not return_filed:
                # If not filed, use tax due date (April 15 of year+1)
                start_date = date(year + 1, 4, 15)
            else:
                if isinstance(return_filed, str):
                    start_date = datetime.fromisoformat(return_filed.replace('Z', '+00:00')).date()
                elif isinstance(return_filed, datetime):
                    start_date = return_filed.date()
                else:
                    start_date = date(year + 1, 4, 15)
            
            payments = payments_by_year.get(ty_id, [])
            
            # Generate monthly schedule
            monthly_schedule = await calculate_monthly_schedule(
                supabase,
                ty_id,
                tax_liability,
                start_date,
                today,
                payments,
                late_filing_penalty=not return_filed_bool,
                late_payment_penalty=True
            )
            
            # Generate daily schedule if requested
            daily_schedule = None
            if include_daily:
                daily_schedule = await calculate_daily_schedule(
                    supabase,
                    ty_id,
                    tax_liability,
                    start_date,
                    today,
                    payments,
                    late_filing_penalty=not return_filed_bool,
                    late_payment_penalty=True
                )
            
            # Save to database
            save_result = await save_schedules_to_database(
                supabase,
                ty_id,
                monthly_schedule,
                daily_schedule
            )
            
            results.append({
                "tax_year": year,
                "tax_year_id": ty_id,
                "monthly_records": save_result["monthly_count"],
                "daily_records": save_result["daily_count"],
                "start_date": start_date.isoformat(),
                "end_date": today.isoformat(),
            })
        
        return {
            "case_id": case_id,
            "schedules_generated": results,
            "summary": {
                "total_tax_years": len(results),
                "total_monthly_records": sum(r["monthly_records"] for r in results),
                "total_daily_records": sum(r["daily_records"] for r in results),
            }
        }
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[SCHEDULES] ERROR generating schedules: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/schedules/{case_id}")
async def get_schedules(
    case_id: str,
    tax_year: int = None,
    schedule_type: str = "monthly",  # "monthly" or "daily"
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get stored schedules from database
    
    Args:
        case_id: Case ID
        tax_year: Specific tax year (optional)
        schedule_type: "monthly" or "daily"
    """
    try:
        # Get case UUID
        case_response = supabase.table("cases").select("id").eq("case_number", case_id).execute()
        if not case_response.data:
            case_response = supabase.table("cases").select("id").eq("id", case_id).execute()
        if not case_response.data:
            raise HTTPException(status_code=404, detail=f"Case {case_id} not found")
        case_uuid = case_response.data[0]["id"]
        
        # Get tax years
        query = supabase.table("tax_years").select("id, year").eq("case_id", case_uuid)
        if tax_year:
            query = query.eq("year", tax_year)
        tax_years_response = query.execute()
        
        tax_year_ids = [ty["id"] for ty in tax_years_response.data]
        
        # Get schedules
        table_name = "interest_penalty_monthly_schedule" if schedule_type == "monthly" else "interest_penalty_daily_schedule"
        
        schedules_response = supabase.table(table_name).select(
            "*, tax_years!inner(year)"
        ).in_("tax_year_id", tax_year_ids).order("period").execute()
        
        # Group by tax year
        schedules_by_year = {}
        for record in schedules_response.data:
            year = record["tax_years"]["year"]
            if year not in schedules_by_year:
                schedules_by_year[year] = []
            schedules_by_year[year].append(record)
        
        return {
            "case_id": case_id,
            "schedule_type": schedule_type,
            "schedules": schedules_by_year,
            "summary": {
                "total_years": len(schedules_by_year),
                "total_records": len(schedules_response.data),
            }
        }
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print(f"[SCHEDULES] ERROR getting schedules: {str(e)}")
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=str(e))

