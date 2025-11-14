"""
Extraction integration endpoints
Downloads transcripts from CaseHelper and processes them through parsing pipeline
Stores results in Supabase (replaces tiparser API calls)
"""

from fastapi import APIRouter, HTTPException, Depends, BackgroundTasks
from typing import Dict, Any, Optional
from pydantic import BaseModel
import httpx
from supabase import Client
from decimal import Decimal
from datetime import datetime
import json

from app.database import get_supabase_client
from app.config import settings
from app.services.transcript_pipeline import process_case_transcripts
from app.services.data_saver import save_at_data, save_wi_data
import logging

logger = logging.getLogger(__name__)

router = APIRouter()


class CheckFilesRequest(BaseModel):
    case_id: str
    email: Optional[str] = None


class TriggerExtractionRequest(BaseModel):
    types: Optional[list[str]] = None
    force: Optional[bool] = False
    user_email: Optional[str] = None  # User email for tiparser authentication

    class Config:
        # Allow empty body
        pass


def update_progress(supabase: Client, case_id: str, step: str, progress: int, message: str = "", details: Dict = None):
    """Update extraction progress in database"""
    try:
        progress_data = {
            "case_id": case_id,
            "step": step,
            "progress": progress,  # 0-100
            "message": message,
            "details": details or {},
            "updated_at": datetime.utcnow().isoformat()
        }
        
        # Update case status
        supabase.table('cases').update({
            'status_code': 'PROCESSING',
            'updated_at': datetime.utcnow().isoformat()
        }).eq('case_number', case_id).execute()
        
        # Store progress in extraction_progress table (upsert)
        try:
            # Check if progress exists
            existing = supabase.table('extraction_progress').select('id').eq('case_id', case_id).execute()
            
            if existing.data:
                # Update existing
                supabase.table('extraction_progress').update({
                    'step': step,
                    'progress': progress,
                    'message': message,
                    'details': details or {},
                    'updated_at': datetime.utcnow().isoformat()
                }).eq('case_id', case_id).execute()
            else:
                # Insert new
                supabase.table('extraction_progress').insert(progress_data).execute()
        except Exception as e:
            # If extraction_progress table doesn't exist yet, just log
            logger.warning(f"Could not update extraction_progress table: {e}")
        
        return progress_data
    except Exception as e:
        logger.error(f"Error updating progress: {e}")
        return None


# save_at_data and save_wi_data moved to app.services.data_saver to avoid circular imports


async def run_extraction_task(case_id: str, supabase: Client, types: list = None, force: bool = False, user_email: str = None):
    """Background task to run extraction"""
    import logging
    logger = logging.getLogger(__name__)
    
    if types is None:
        types = ['AT', 'WI']
    
    # Default user email if not provided
    if not user_email:
        user_email = "admin@tra.com"  # TODO: Get from auth context
    
    logger.info(f"🚀 Starting extraction task for case {case_id} with types: {types}")
    logger.info(f"   User email: {user_email}")
    
    saved_counts = {
        "at": 0,
        "wi": 0,
        "trt": 0,
        "roa": 0
    }
    
    errors = []
    processed_sheets = []
    
    total_steps = len(types)
    current_step = 0
    
    try:
        # First, ensure case exists in database
        logger.info(f"📋 Checking if case {case_id} exists...")
        case_check = supabase.table('cases').select('case_number').eq('case_number', case_id).execute()
        
        if not case_check.data:
            logger.info(f"📝 Creating case {case_id}...")
            # Create case if it doesn't exist
            supabase.table('cases').insert({
                'case_number': case_id,
                'status_code': 'NEW',
                'created_at': datetime.utcnow().isoformat(),
                'updated_at': datetime.utcnow().isoformat()
            }).execute()
            logger.info(f"✅ Case {case_id} created")
        else:
            logger.info(f"✅ Case {case_id} already exists")
        
        # Update progress: Starting
        update_progress(supabase, case_id, "starting", 0, "Starting extraction...")
        logger.info(f"📊 Progress updated: starting")
        
        async with httpx.AsyncClient(timeout=120.0) as client:
            # Process each selected type
            for extraction_type in types:
                type_lower = extraction_type.lower()
                progress_base = int((current_step / total_steps) * 85)  # Leave 15% for final steps
                progress_range = int((1 / total_steps) * 85)
                
                # Step 1: Extract (0-50% of this step)
                try:
                    logger.info(f"📞 Calling tiparser for {extraction_type}...")
                    logger.info(f"   URL: {settings.tiparser_url}/extract/{type_lower}")
                    logger.info(f"   Payload: {{'case_id': '{case_id}'}}")
                    
                    # More detailed message based on type
                    extraction_message = {
                        'AT': f"Extracting Account Transcript (AT) files for case {case_id}...",
                        'WI': f"Extracting Wage & Income (WI) files for case {case_id}...",
                        'TRT': f"Extracting Tax Return Transcript (TRT) files for case {case_id}...",
                        'ROA': f"Extracting Record of Account (ROA) files for case {case_id}...",
                        'TI': f"Calculating Tax Investigation data for case {case_id}...",
                    }.get(extraction_type, f"Extracting {extraction_type} data...")
                    
                    update_progress(
                        supabase, 
                        case_id, 
                        f"extracting_{type_lower}", 
                        progress_base,
                        extraction_message,
                        {"type": extraction_type, "step": "calling_tiparser"}
                    )
                    
                    # NEW: Use CaseHelper download pipeline instead of tiparser API
                    # Download transcripts from CaseHelper and parse them
                    if extraction_type in ['AT', 'WI']:
                        logger.info(f"📥 Downloading {extraction_type} transcripts from CaseHelper...")
                        
                        # Create progress callback for pipeline
                        def pipeline_progress_callback(msg, progress_pct):
                            update_progress(
                                supabase,
                                case_id,
                                f"processing_{type_lower}",
                                progress_base + int(progress_range * (progress_pct / 100)),
                                msg,
                                {"type": extraction_type, "step": "pipeline", "progress": progress_pct}
                            )
                        
                        try:
                            # Process transcripts using CaseHelper pipeline
                            # This downloads PDFs from CaseHelper and parses them
                            # Only process the requested type
                            results = await process_case_transcripts(
                                supabase,
                                case_id,
                                pipeline_progress_callback,
                                transcript_types=[extraction_type]
                            )
                            
                            # Filter results by type
                            if extraction_type == 'AT':
                                at_results = results.get('account_transcripts', [])
                                saved_counts["at"] = sum(r.get('transactions_saved', 0) for r in at_results)
                                logger.info(f"   ✅ Downloaded and saved {saved_counts['at']} AT transactions from CaseHelper")
                                
                                processed_sheets.append({
                                    "type": extraction_type,
                                    "status": "OK",
                                    "saved_count": saved_counts["at"],
                                    "processed_files": [f"AT file {i+1}" for i in range(len(at_results))],
                                    "skipped_files": []
                                })
                                
                            elif extraction_type == 'WI':
                                wi_results = results.get('wage_income', [])
                                saved_counts["wi"] = sum(r.get('forms_saved', 0) for r in wi_results)
                                logger.info(f"   ✅ Downloaded and saved {saved_counts['wi']} WI forms from CaseHelper")
                                
                                processed_sheets.append({
                                    "type": extraction_type,
                                    "status": "OK",
                                    "saved_count": saved_counts["wi"],
                                    "processed_files": [f"WI file {i+1}" for i in range(len(wi_results))],
                                    "skipped_files": []
                                })
                            
                            # Log any errors from pipeline
                            if results.get('errors'):
                                for error in results['errors']:
                                    error_type = error.get('type', error.get('file', 'unknown'))
                                    error_msg = error.get('error', str(error))
                                    logger.warning(f"   ⚠️  Pipeline error ({error_type}): {error_msg}")
                                    errors.append(f"{extraction_type} pipeline error: {error_msg}")
                        
                        except Exception as e:
                            error_msg = f"{extraction_type} extraction failed: {str(e)}"
                            logger.error(f"❌ {error_msg}")
                            logger.exception(e)
                            errors.append(error_msg)
                            processed_sheets.append({
                                "type": extraction_type,
                                "status": "FAILED",
                                "error": str(e)
                            })
                    
                    elif extraction_type == 'TRT':
                        # TODO: Implement TRT processing
                        logger.warning(f"   ⚠️  TRT extraction not yet implemented")
                        saved_counts["trt"] = 0
                        processed_sheets.append({
                            "type": extraction_type,
                            "status": "NOT_IMPLEMENTED",
                            "error": "TRT processing not yet implemented"
                        })
                    
                    elif extraction_type == 'ROA':
                        # TODO: Implement ROA processing
                        logger.warning(f"   ⚠️  ROA extraction not yet implemented")
                        saved_counts["roa"] = 0
                        processed_sheets.append({
                            "type": extraction_type,
                            "status": "NOT_IMPLEMENTED",
                            "error": "ROA processing not yet implemented"
                        })
                    
                    elif extraction_type == 'TI':
                        # TI is calculated from AT/WI data, not extracted
                        logger.info(f"   ℹ️  TI is calculated from AT/WI data, not extracted")
                        pass
                except httpx.TimeoutException as e:
                    error_msg = f"{extraction_type} extraction timeout: {str(e)}"
                    logger.error(f"⏱️  {error_msg}")
                    errors.append(error_msg)
                    processed_sheets.append({
                        "type": extraction_type,
                        "status": "FAILED",
                        "error": f"Timeout: {str(e)}"
                    })
                except httpx.RequestError as e:
                    error_msg = f"{extraction_type} extraction request error: {str(e)}"
                    logger.error(f"🌐 {error_msg}")
                    logger.error(f"   Error type: {type(e).__name__}")
                    errors.append(error_msg)
                    processed_sheets.append({
                        "type": extraction_type,
                        "status": "FAILED",
                        "error": f"Request error: {str(e)}"
                    })
                except Exception as e:
                    error_msg = f"{extraction_type} extraction error: {str(e)}"
                    logger.error(f"💥 {error_msg}")
                    logger.exception(f"Full exception traceback:")
                    errors.append(error_msg)
                    processed_sheets.append({
                        "type": extraction_type,
                        "status": "FAILED",
                        "error": str(e)
                    })
                
                current_step += 1
        
        # Step 5: Complete (90-100%)
        update_progress(supabase, case_id, "calculating", 90, "Running calculations and finalizing...")
        
        # If TI was selected, generate TI calculations
        if 'TI' in types:
            # TODO: Run TI calculations
            processed_sheets.append({
                "type": "TI",
                "status": "OK",
                "spreadsheet_url": None  # Would be Google Sheet URL in production
            })
        
        # Update case status
        status = "READY" if len(errors) == 0 else "PROCESSING"
        supabase.table('cases').update({
            'status_code': status,
            'updated_at': datetime.utcnow().isoformat()
        }).eq('case_number', case_id).execute()
        
        # Final progress update
        final_message = f"✅ Extraction complete! Saved {sum(saved_counts.values())} total records ({saved_counts.get('at', 0)} AT, {saved_counts.get('wi', 0)} WI)"
        if errors:
            final_message += f" ({len(errors)} errors)"
        
        update_progress(supabase, case_id, "complete", 100, final_message, {
            "saved": saved_counts,
            "errors": errors,
            "processed_sheets": processed_sheets,
            "total_saved": sum(saved_counts.values())
        })
        
        # Clean up progress after a delay (optional - keep for debugging)
        # We'll keep it for now so users can see final status
        
    except Exception as e:
        import traceback
        error_msg = f"Extraction failed: {str(e)}"
        logger.error(f"💥 FATAL ERROR: {error_msg}")
        logger.error(f"   Traceback: {traceback.format_exc()}")
        print(f"ERROR: {error_msg}")
        print(traceback.format_exc())
        update_progress(supabase, case_id, "error", 0, error_msg)
        supabase.table('cases').update({
            'status_code': 'ERROR',
            'updated_at': datetime.utcnow().isoformat()
        }).eq('case_number', case_id).execute()


@router.post("/check-files")
async def check_files(
    request: CheckFilesRequest,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Check available files for extraction and return file info
    
    This mimics the background script's checkFiles action.
    Returns file availability, existing sheets, and missing years.
    """
    case_id = request.case_id
    
    # For now, return structure that matches expected format
    # In production, this would check actual files in Google Drive or Logiqs
    return {
        "success": True,
        "data": {
            "at": {
                "new_ids": [],
                "parsed_ids": [],
                "missing_years": [],
                "spreadsheet_url": None,
                "folder_url": None
            },
            "wi": {
                "new_ids": [],
                "parsed_ids": [],
                "missing_years": [],
                "spreadsheet_url": None,
                "folder_url": None
            },
            "trt": {
                "new_ids": [],
                "parsed_ids": [],
                "missing_years": [],
                "spreadsheet_url": None,
                "folder_url": None
            },
            "roa": {
                "new_ids": [],
                "parsed_ids": [],
                "missing_years": [],
                "spreadsheet_url": None,
                "folder_url": None
            },
            "ti": {
                "spreadsheet_url": None,
                "folder_url": None
            },
            "permissions": {
                "role": "Standard",
                "ui_flags": {
                    "can_select_at": True,
                    "can_select_wi": True,
                    "can_select_trt": True,
                    "can_select_roa": True,
                    "can_select_ti": True
                }
            },
            "target_folder_id": None
        }
    }


@router.post("/trigger/{case_id}")
async def trigger_extraction(
    case_id: str,
    background_tasks: BackgroundTasks,
    request: Optional[TriggerExtractionRequest] = None,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Trigger extraction from tiparser.onrender.com and store results in Supabase
    
    Accepts types parameter to specify which extraction types to process.
    
    Request body:
    {
        "types": ["AT", "WI", "TI"],  // Optional, defaults to ["AT", "WI"]
        "force": true                 // Optional, force re-extraction
    }
    
    This starts a background task and returns immediately with status.
    Use GET /api/extraction/status/{case_id} to check progress.
    """
    import logging
    logger = logging.getLogger(__name__)
    
    logger.info(f"🎯 Trigger extraction called for case: {case_id}")
    logger.info(f"   Request body: {request}")
    
    # Get types from request body (default to AT and WI)
    if request is None:
        types = ['AT', 'WI']
        force = False
        user_email = None
    else:
        types = request.types if request.types else ['AT', 'WI']
        force = request.force if request.force else False
        user_email = request.user_email
    
    # Validate types
    valid_types = ['AT', 'WI', 'TRT', 'ROA', 'TI']
    types = [t.upper() for t in types if t.upper() in valid_types]
    
    if not types:
        types = ['AT', 'WI']  # Default
    
    logger.info(f"✅ Starting extraction with types: {types}, force: {force}")
    logger.info(f"   Tiparser URL: {settings.tiparser_url}")
    logger.info(f"   User email: {user_email or 'NOT PROVIDED'}")
    
    # Start background task with types and user email
    background_tasks.add_task(run_extraction_task, case_id, supabase, types, force, user_email)
    
    logger.info(f"✅ Background task scheduled for case {case_id}")
    
    return {
        "case_id": case_id,
        "status": "started",
        "types": types,
        "tiparser_url": settings.tiparser_url,
        "message": f"Extraction started for {', '.join(types)}. Use GET /api/extraction/status/{case_id} to check progress."
    }


@router.get("/status/{case_id}")
async def get_extraction_status(
    case_id: str,
    supabase: Client = Depends(get_supabase_client)
):
    """
    Get extraction progress status for a case
    
    Returns current step, progress percentage, and status message.
    """
    
    try:
        # Get case
        case_response = supabase.table('cases').select('*').eq('case_number', case_id).execute()
        
        if not case_response.data:
            # Case doesn't exist yet - return idle status
            return {
                "case_id": case_id,
                "status": "idle",
                "step": "not_started",
                "progress": 0,
                "message": "Case not found. Extraction has not started yet.",
                "details": {}
            }
        
        case = case_response.data[0]
        status_code = case.get('status_code', 'NEW')
        
        # Try to get progress from extraction_progress table first
        try:
            progress_response = supabase.table('extraction_progress').select('*').eq('case_id', case_id).execute()
            
            if progress_response.data and len(progress_response.data) > 0:
                progress_data = progress_response.data[0]
                return {
                    "case_id": case_id,
                    "status": status_code.lower(),
                    "step": progress_data.get('step', 'unknown'),
                    "progress": progress_data.get('progress', 0),
                    "message": progress_data.get('message', 'Processing...'),
                    "details": progress_data.get('details', {})
                }
        except Exception as e:
            # Table might not exist yet - fall back to estimation
            logger.debug(f"Could not read extraction_progress: {e}")
        
        # Fallback: Determine progress based on status and data
        progress = 0
        step = "idle"
        message = "No extraction in progress"
        details = {}
        
        # Check if case has data (indicates extraction progress)
        if status_code == "PROCESSING":
            # Check what data exists
            case_uuid = case['id']
            
            # Count saved records - get tax year IDs first, then count
            tax_years = supabase.table('tax_years').select('id').eq('case_id', case_uuid).execute()
            tax_year_ids = [ty['id'] for ty in tax_years.data] if tax_years.data else []
            
            at_num = 0
            wi_num = 0
            
            if tax_year_ids:
                # Count AT records
                at_count = supabase.table('account_activity').select('id', count='exact').in_('tax_year_id', tax_year_ids).execute()
                at_num = at_count.count if hasattr(at_count, 'count') and at_count.count is not None else len(at_count.data) if at_count.data else 0
                
                # Count WI records
                wi_count = supabase.table('income_documents').select('id', count='exact').in_('tax_year_id', tax_year_ids).execute()
                wi_num = wi_count.count if hasattr(wi_count, 'count') and wi_count.count is not None else len(wi_count.data) if wi_count.data else 0
            
            if at_num > 0 or wi_num > 0:
                # Estimate progress based on data
                if at_num > 0 and wi_num > 0:
                    progress = 80
                    step = "saving"
                    message = f"Extraction in progress... Saved {at_num} AT transactions and {wi_num} WI forms"
                elif at_num > 0:
                    progress = 40
                    step = "extracting_wi"
                    message = f"Extracting WI data... Saved {at_num} AT transactions"
                else:
                    progress = 20
                    step = "extracting_at"
                    message = "Extracting AT data..."
                
                details = {
                    "at_count": at_num,
                    "wi_count": wi_num
                }
            else:
                progress = 10
                step = "starting"
                message = "Starting extraction..."
        
        elif status_code == "READY":
            progress = 100
            step = "complete"
            message = "Extraction complete"
            # Get final counts
            case_uuid = case['id']
            tax_years = supabase.table('tax_years').select('id').eq('case_id', case_uuid).execute()
            tax_year_ids = [ty['id'] for ty in tax_years.data] if tax_years.data else []
            
            at_num = 0
            wi_num = 0
            
            if tax_year_ids:
                at_count = supabase.table('account_activity').select('id', count='exact').in_('tax_year_id', tax_year_ids).execute()
                at_num = at_count.count if hasattr(at_count, 'count') and at_count.count is not None else len(at_count.data) if at_count.data else 0
                
                wi_count = supabase.table('income_documents').select('id', count='exact').in_('tax_year_id', tax_year_ids).execute()
                wi_num = wi_count.count if hasattr(wi_count, 'count') and wi_count.count is not None else len(wi_count.data) if wi_count.data else 0
            
            details = {
                "at_count": at_num,
                "wi_count": wi_num
            }
        
        elif status_code == "ERROR":
            progress = 0
            step = "error"
            message = "Extraction failed"
        
        return {
            "case_id": case_id,
            "status": status_code.lower(),
            "step": step,
            "progress": progress,
            "message": message,
            "details": details
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error checking status: {str(e)}")

