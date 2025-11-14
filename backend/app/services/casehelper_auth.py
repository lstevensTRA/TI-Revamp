"""
CaseHelper Authentication Service
Handles authentication with CaseHelper backend API
Uses cookie-based authentication
"""

import os
import httpx
from datetime import datetime, timedelta
from typing import Optional
from app.config import settings


class CaseHelperAuth:
    """Manages authentication with CaseHelper API using cookies"""
    
    def __init__(self):
        self.cookies: Optional[dict] = None
        self.cookie_expiry: Optional[datetime] = None
        self.base_url = os.getenv("CASEHELPER_API_URL", "https://casehelper-backend.onrender.com")
        self.client: Optional[httpx.AsyncClient] = None
        
        # Get credentials from environment
        self.credentials = {
            "username": os.getenv("CASEHELPER_USERNAME", "lindsey.stevens@tra.com"),
            "password": os.getenv("CASEHELPER_PASSWORD", "Secret#5986"),
            "appType": os.getenv("CASEHELPER_APP_TYPE", "transcript_pipeline")
        }
    
    async def authenticate(self) -> dict:
        """
        Authenticate with CaseHelper and get cookies
        Returns cached cookies if still valid, otherwise fetches new ones
        """
        # Check if cookies exist and are still valid (with 5 minute buffer)
        if self.cookies and self.cookie_expiry:
            if datetime.now() < (self.cookie_expiry - timedelta(minutes=5)):
                return self.cookies
        
        # Get new cookies
        async with httpx.AsyncClient(timeout=30.0) as client:
            try:
                response = await client.post(
                    f"{self.base_url}/v2/auth/login",
                    headers={
                        "accept": "application/json",
                        "Content-Type": "application/json"
                    },
                    json={"credentials": self.credentials}
                )
                
                if response.status_code != 200:
                    raise Exception(f"Authentication failed: {response.status_code} - {response.text}")
                
                data = response.json()
                
                # Extract cookies from response
                cookies_data = data.get("cookies", {})
                if not cookies_data:
                    raise Exception("No cookies in authentication response")
                
                # Store cookies
                self.cookies = cookies_data
                
                # Set expiry (default to 1 hour if not provided)
                # Cookies typically last for the session
                self.cookie_expiry = datetime.now() + timedelta(hours=1)
                
                return self.cookies
                
            except Exception as e:
                raise Exception(f"Failed to authenticate with CaseHelper: {str(e)}")
    
    async def get_auth_headers(self) -> dict:
        """Get headers with authentication cookies"""
        cookies = await self.authenticate()
        
        # Build Cookie header string
        cookie_parts = []
        for key, value in cookies.items():
            if value:  # Only include non-null cookies
                cookie_parts.append(f"{key}={value}")
        
        cookie_header = "; ".join(cookie_parts)
        
        return {
            "Cookie": cookie_header,
            "accept": "application/json",
            "Content-Type": "application/json"
        }

