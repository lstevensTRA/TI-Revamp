"""
CaseHelper Transcript Downloader
Downloads WI and AT transcript files from CaseHelper blob storage
"""

import os
import httpx
import re
from typing import List, Dict, Any, Optional, Tuple
from datetime import datetime
from app.services.casehelper_auth import CaseHelperAuth


class TranscriptFile:
    """Represents a transcript file with metadata"""
    def __init__(self, type: str, year: str, suffix: Optional[str], document_entry: Dict[str, Any]):
        self.type = type  # 'WI', 'AT', or 'ROA'
        self.year = year
        self.suffix = suffix
        self.document_entry = document_entry
        self.file_name = document_entry.get("file_name", "")
        self.case_document_id = document_entry.get("case_document_id", "")
    
    def __repr__(self):
        return f"TranscriptFile(type={self.type}, year={self.year}, suffix={self.suffix}, file={self.file_name})"


def filter_transcript_files(documents: List[Dict[str, Any]]) -> List[TranscriptFile]:
    """
    Filter documents to find transcript files (WI, AT only - no ROA)
    
    Pattern matches: "WI 15.pdf", "AT 21 E.pdf"
    Only includes files with "AT" or "WI" in the filename
    """
    transcript_pattern = re.compile(r'^(WI|AT)\s+(\d{2,4})(\s+(\w+))?\.pdf$', re.IGNORECASE)
    
    transcript_files = []
    
    for doc in documents:
        file_name = doc.get("file_name", "")
        match = transcript_pattern.match(file_name)
        
        if match:
            file_type = match.group(1).upper()
            # Only process AT and WI files
            if file_type not in ["AT", "WI"]:
                continue
                
            year_str = match.group(2)
            suffix = match.group(4) if match.group(4) else None
            
            # Convert 2-digit year to 4-digit
            if len(year_str) == 2:
                year = f"20{year_str}"
            else:
                year = year_str
            
            transcript_files.append(TranscriptFile(
                type=file_type,
                year=year,
                suffix=suffix,
                document_entry=doc
            ))
    
    # Sort by type (AT first, then WI), then by year (descending)
    type_order = {"AT": 0, "WI": 1}
    transcript_files.sort(key=lambda x: (
        type_order.get(x.type, 99),
        -int(x.year)  # Negative for descending
    ))
    
    return transcript_files


class TranscriptDownloader:
    """Downloads transcript files from CaseHelper API"""
    
    def __init__(self):
        self.auth = CaseHelperAuth()
        self.base_url = os.getenv("CASEHELPER_API_URL", "https://casehelper-backend.onrender.com")
        self.max_concurrent = int(os.getenv("MAX_CONCURRENT_DOWNLOADS", "3"))
        self.retry_attempts = int(os.getenv("RETRY_ATTEMPTS", "3"))
    
    async def fetch_document_list(self, case_id: str) -> List[Dict[str, Any]]:
        """
        Fetch list of documents for a case from CaseHelper API
        
        Returns list of DocumentEntry objects
        """
        headers = await self.auth.get_auth_headers()
        
        async with httpx.AsyncClient(timeout=60.0) as client:
            try:
                response = await client.get(
                    f"{self.base_url}/v2/blobs/{case_id}/walk",
                    headers=headers
                )
                
                if response.status_code == 401:
                    # Cookies expired, refresh and retry
                    await self.auth.authenticate()
                    headers = await self.auth.get_auth_headers()
                    response = await client.get(
                        f"{self.base_url}/v2/blobs/{case_id}/walk",
                        headers=headers
                    )
                
                if response.status_code != 200:
                    raise Exception(f"Failed to fetch document list: {response.status_code} - {response.text}")
                
                data = response.json()
                return data.get("data", [])
                
            except Exception as e:
                raise Exception(f"Error fetching document list: {str(e)}")
    
    async def download_transcript(
        self,
        case_id: str,
        document_entry: Dict[str, Any]
    ) -> bytes:
        """
        Download a single transcript file using CaseHelper download endpoint
        
        The endpoint expects POST with document list in body, returns PDF as bytes
        
        Args:
            case_id: Case ID
            document_entry: Full document entry from walk endpoint
        
        Returns PDF file as bytes
        """
        url = f"{self.base_url}/v2/blobs/{case_id}/download"
        
        # CaseHelper expects the document list in the request body
        request_body = {
            "status": 200,
            "data": [document_entry]
        }
        
        for attempt in range(1, self.retry_attempts + 1):
            try:
                headers = await self.auth.get_auth_headers()
                headers["accept"] = "application/pdf"
                
                async with httpx.AsyncClient(timeout=120.0) as client:
                    response = await client.post(url, headers=headers, json=request_body)
                    
                    if response.status_code == 401:
                        # Cookies expired, refresh and retry
                        await self.auth.authenticate()
                        headers = await self.auth.get_auth_headers()
                        headers["accept"] = "application/pdf"
                        response = await client.post(url, headers=headers, json=request_body)
                    
                    if response.status_code != 200:
                        raise Exception(f"Download failed: {response.status_code} - {response.text}")
                    
                    return response.content
                    
            except Exception as e:
                if attempt == self.retry_attempts:
                    raise Exception(f"Download failed after {self.retry_attempts} attempts: {str(e)}")
                
                # Exponential backoff
                import asyncio
                await asyncio.sleep(1 * attempt)
        
        raise Exception("Download failed after max retries")
    
    async def download_batch(
        self,
        case_id: str,
        transcript_files: List[TranscriptFile]
    ) -> Dict[str, bytes]:
        """
        Download multiple transcript files in batches
        
        Returns dict mapping file_name -> PDF bytes
        """
        downloaded_files = {}
        
        # Process in batches to avoid overwhelming the server
        for i in range(0, len(transcript_files), self.max_concurrent):
            batch = transcript_files[i:i + self.max_concurrent]
            
            import asyncio
            tasks = []
            for transcript in batch:
                task = self._download_with_logging(
                    case_id,
                    transcript,
                    downloaded_files
                )
                tasks.append(task)
            
            await asyncio.gather(*tasks, return_exceptions=True)
        
        return downloaded_files
    
    async def _download_with_logging(
        self,
        case_id: str,
        transcript: TranscriptFile,
        downloaded_files: Dict[str, bytes]
    ):
        """Download a single file with error handling"""
        try:
            buffer = await self.download_transcript(
                case_id,
                transcript.document_entry
            )
            downloaded_files[transcript.file_name] = buffer
            print(f"✓ Downloaded: {transcript.file_name}")
        except Exception as e:
            print(f"✗ Failed to download: {transcript.file_name} - {str(e)}")
            raise


async def get_transcript_files_for_case(case_id: str) -> Tuple[List[TranscriptFile], List[Dict[str, Any]]]:
    """
    Get all transcript files for a case
    
    Returns:
        (transcript_files, all_documents)
    """
    downloader = TranscriptDownloader()
    documents = await downloader.fetch_document_list(case_id)
    transcript_files = filter_transcript_files(documents)
    
    return transcript_files, documents

