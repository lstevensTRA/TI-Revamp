"""
CaseHelper Interview Data Fetcher
Fetches interview data from CaseHelper API for Logiqs Raw Data
"""

import os
import httpx
import logging
from typing import Dict, Any, Optional
from app.services.casehelper_auth import CaseHelperAuth

logger = logging.getLogger(__name__)


class InterviewFetcher:
    """Fetches interview data from CaseHelper API"""
    
    def __init__(self):
        self.auth = CaseHelperAuth()
        self.base_url = os.getenv("CASEHELPER_API_URL", "https://casehelper-backend.onrender.com")
    
    async def fetch_interview_data(self, case_id: str) -> Dict[str, Any]:
        """
        Fetch interview data from CaseHelper API
        
        Endpoint: GET /api/cases/{case_id}/interview
        Returns: InterviewDataResponse (structured interview data)
        
        The response includes:
        - employment.* - Employment data (taxpayer & spouse)
        - assets.* - Assets (bank accounts, vehicles, real estate, etc.)
        - expenses.* - Expenses
        - income.* - Income information
        - clientInfo.* - Client information
        """
        try:
            headers = await self.auth.get_auth_headers()
            
            # Add API key if available
            api_key = os.getenv("CASEHELPER_API_KEY")
            if api_key:
                headers["X-API-Key"] = api_key
            
            endpoint = f"{self.base_url}/api/cases/{case_id}/interview"
            
            async with httpx.AsyncClient(timeout=60.0) as client:
                response = await client.get(
                    endpoint,
                    headers=headers
                )
                
                if response.status_code == 404:
                    logger.warning(f"No interview data found for case {case_id}")
                    return {}
                
                if response.status_code != 200:
                    raise Exception(f"Failed to fetch interview data: {response.status_code} - {response.text}")
                
                return response.json()
                
        except Exception as e:
            logger.error(f"Error fetching interview data for case {case_id}: {str(e)}")
            raise Exception(f"Error fetching interview data: {str(e)}")

