"""
Transcript Processing Pipeline
Downloads transcripts from CaseHelper and processes them through parsing pipeline
Replaces tiparser API calls with direct PDF downloads and parsing
"""

import httpx
from typing import List, Dict, Any, Optional
from datetime import datetime
from supabase import Client

from app.services.casehelper_downloader import (
    TranscriptDownloader,
    filter_transcript_files,
    get_transcript_files_for_case
)
from app.services.casehelper_auth import CaseHelperAuth
from app.services.data_saver import save_at_data, save_wi_data, save_trt_data, save_logiqs_raw_data
from app.services.interview_fetcher import InterviewFetcher
import logging

logger = logging.getLogger(__name__)


class TranscriptPipeline:
    """Main pipeline for downloading and processing transcripts"""
    
    def __init__(self):
        self.downloader = TranscriptDownloader()
        self.auth = CaseHelperAuth()
        self.interview_fetcher = InterviewFetcher()
    
    async def parse_pdf_with_tiparser(
        self,
        pdf_bytes: Optional[bytes],
        transcript_type: str,
        case_id: str
    ) -> Dict[str, Any]:
        """
        Parse transcripts using tiparser API
        
        Args:
            pdf_bytes: Not used - tiparser downloads files itself (kept for compatibility)
            transcript_type: 'AT', 'WI', or 'TRT'
            case_id: Case ID - tiparser will download and parse all files for this case
        
        Returns:
            Parsed data in tiparser format
        """
        from app.config import settings
        
        # Use tiparser's analysis endpoint with case_id
        # tiparser will download files from CaseHelper and parse them
        endpoint = f"{settings.tiparser_url}/analysis/{transcript_type.lower()}/{case_id}"
        
        async with httpx.AsyncClient(timeout=300.0) as client:  # Longer timeout for processing all files
            try:
                headers = {
                    "Content-Type": "application/json"
                }
                if settings.tiparser_api_key:
                    headers["x-api-key"] = settings.tiparser_api_key
                
                # Call tiparser with case_id - it will download and parse all files for this case
                logger.info("Calling TiParser %s analysis for case %s (%s)", transcript_type, case_id, endpoint)
                response = await client.get(  # Try GET first (some APIs use GET for analysis)
                    endpoint,
                    headers=headers
                )
                
                # If GET doesn't work, try POST
                if response.status_code == 405:
                    response = await client.post(
                        endpoint,
                        headers=headers,
                        json={}
                    )

                logger.info(
                    "TiParser %s response status for case %s: %s",
                    transcript_type,
                    case_id,
                    response.status_code,
                )

                if response.status_code != 200:
                    raise Exception(f"Parsing failed: {response.status_code} - {response.text}")
                
                payload = response.json()
                if isinstance(payload, dict):
                    record_count = len(
                        payload.get("records", [])
                        or payload.get(f"{transcript_type.lower()}_records", [])
                        or payload.get("data", [])
                    )
                    logger.info(
                        "TiParser %s returned %s records for case %s",
                        transcript_type,
                        record_count,
                        case_id,
                    )
                return payload
                
            except Exception as e:
                raise Exception(f"Error parsing with tiparser: {str(e)}")
    
    async def process_case(
        self,
        supabase: Client,
        case_id: str,
        progress_callback=None,
        transcript_types: Optional[List[str]] = None
    ) -> Dict[str, Any]:
        """
        Main processing function: Download transcripts from CaseHelper and process them
        
        Returns:
            {
                'wage_income': [...],
                'account_transcripts': [...],
                'errors': [...],
                'summary': {...}
            }
        """
        results = {
            'wage_income': [],
            'account_transcripts': [],
            'errors': [],
            'summary': {
                'total_files_found': 0,
                'total_downloaded': 0,
                'total_parsed': 0,
                'total_saved': 0
            }
        }
        
        try:
            # Step 1: Get document list from CaseHelper
            if progress_callback:
                progress_callback("Fetching document list from CaseHelper...", 5)
            
            transcript_files, all_documents = await get_transcript_files_for_case(case_id)
            
            # Filter by requested types if specified
            if transcript_types:
                transcript_files = [t for t in transcript_files if t.type in transcript_types]
                logger.info(f"Filtered to {len(transcript_files)} {transcript_types} files")
            
            results['summary']['total_files_found'] = len(transcript_files)
            
            if not transcript_files:
                logger.warning(f"No transcript files found for case {case_id}")
                return results
            
            logger.info(f"Found {len(transcript_files)} transcript files for case {case_id}")
            
            # Step 2: Call tiparser to parse all files for this case
            # tiparser will download and parse all AT/WI files for the case
            # We don't need to download files ourselves - tiparser handles it
            
            # Process AT files
            at_files = [t for t in transcript_files if t.type == 'AT']
            if at_files:
                if progress_callback:
                    progress_callback(f"Parsing {len(at_files)} AT files with tiparser...", 20)
                
                try:
                    parsed_at_data = await self.parse_pdf_with_tiparser(
                        None,  # No PDF bytes - tiparser downloads itself
                        'AT',
                        case_id
                    )
                    
                    if progress_callback:
                        progress_callback("Saving AT data to database...", 50)
                    
                    saved_count = await save_at_data(
                        supabase,
                        case_id,
                        parsed_at_data,
                        progress_callback
                    )
                    
                    results['account_transcripts'] = [{
                        'files': len(at_files),
                        'transactions_saved': saved_count
                    }]
                    results['summary']['total_saved'] += saved_count
                    results['summary']['total_parsed'] += len(at_files)
                    
                except Exception as e:
                    error_msg = f"AT pipeline error: {str(e)}"
                    logger.error(error_msg)
                    results['errors'].append({
                        'type': 'AT',
                        'error': str(e)
                    })
            
            # Process WI files
            wi_files = [t for t in transcript_files if t.type == 'WI']
            if wi_files:
                if progress_callback:
                    progress_pct = 60 if at_files else 20
                    progress_callback(f"Parsing {len(wi_files)} WI files with tiparser...", progress_pct)
                
                try:
                    parsed_wi_data = await self.parse_pdf_with_tiparser(
                        None,  # No PDF bytes - tiparser downloads itself
                        'WI',
                        case_id
                    )
                    
                    if progress_callback:
                        progress_callback("Saving WI data to database...", 80)
                    
                    saved_count = await save_wi_data(
                        supabase,
                        case_id,
                        parsed_wi_data,
                        progress_callback
                    )
                    
                    results['wage_income'] = [{
                        'files': len(wi_files),
                        'forms_saved': saved_count
                    }]
                    results['summary']['total_saved'] += saved_count
                    results['summary']['total_parsed'] += len(wi_files)
                    
                except Exception as e:
                    error_msg = f"WI pipeline error: {str(e)}"
                    logger.error(error_msg)
                    results['errors'].append({
                        'type': 'WI',
                        'error': str(e)
                    })
            
            # Process TRT files (if requested or if types includes 'TRT')
            trt_requested = transcript_types is None or 'TRT' in transcript_types
            if trt_requested:
                if progress_callback:
                    progress_callback("Fetching TRT data from tiparser...", 85)
                
                try:
                    parsed_trt_data = await self.parse_pdf_with_tiparser(
                        None,  # No PDF bytes - tiparser downloads itself
                        'TRT',
                        case_id
                    )
                    
                    if progress_callback:
                        progress_callback("Saving TRT data to database...", 90)
                    
                    saved_count = await save_trt_data(
                        supabase,
                        case_id,
                        parsed_trt_data,
                        progress_callback
                    )
                    
                    results['summary']['total_saved'] += saved_count
                    results['summary']['total_parsed'] += 1  # TRT is one call
                    
                except Exception as e:
                    # TRT might not be available for all cases, so log as warning
                    logger.warning(f"TRT pipeline error (may be expected): {str(e)}")
                    results['errors'].append({
                        'type': 'TRT',
                        'error': str(e)
                    })
            
            # Fetch and save interview data (Logiqs Raw Data)
            if progress_callback:
                progress_callback("Fetching interview data from CaseHelper...", 92)
            
            try:
                interview_data = await self.interview_fetcher.fetch_interview_data(case_id)
                
                if interview_data:
                    if progress_callback:
                        progress_callback("Saving Logiqs Raw Data to database...", 95)
                    
                    await save_logiqs_raw_data(
                        supabase,
                        case_id,
                        interview_data,
                        progress_callback
                    )
                    results['summary']['interview_data_saved'] = True
                else:
                    logger.info(f"No interview data found for case {case_id}")
                    results['summary']['interview_data_saved'] = False
                    
            except Exception as e:
                # Interview data might not be available for all cases
                logger.warning(f"Interview data fetch error (may be expected): {str(e)}")
                results['errors'].append({
                    'type': 'interview',
                    'error': str(e)
                })
            
            if progress_callback:
                progress_callback("Processing complete!", 100)
            
            return results
            
        except Exception as e:
            error_msg = f"Pipeline error: {str(e)}"
            logger.error(error_msg)
            results['errors'].append({
                'file': 'pipeline',
                'error': str(e)
            })
            raise Exception(error_msg)


async def process_case_transcripts(
    supabase: Client,
    case_id: str,
    progress_callback=None,
    transcript_types: Optional[List[str]] = None
) -> Dict[str, Any]:
    """
    Convenience function to process transcripts for a case
    
    This replaces the tiparser /analysis/at and /analysis/wi calls
    
    Args:
        supabase: Supabase client
        case_id: Case ID
        progress_callback: Optional callback for progress updates
        transcript_types: Optional list of types to process (e.g., ['AT', 'WI'])
    """
    pipeline = TranscriptPipeline()
    return await pipeline.process_case(supabase, case_id, progress_callback, transcript_types)

