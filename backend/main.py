"""
FastAPI Backend for Tax Processing System
Handles Supabase operations and calculations
"""

from fastapi import FastAPI, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
import os
import logging
from dotenv import load_dotenv

from app.routers import (
    analysis,
    calculations,
    cases,
    extraction,
    mock_extraction,
    processing,
    resolution_calculator,
    schedules,
    tabs,
)
from app.database import get_supabase_client

load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# CORS configuration
origins = [
    "http://localhost:3000",
    "http://localhost:5173",
    os.getenv("FRONTEND_URL", "http://localhost:3000"),
]


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Startup and shutdown events"""
    # Startup
    print("Starting Tax Processing System API...")
    yield
    # Shutdown
    print("Shutting down Tax Processing System API...")


app = FastAPI(
    title="Tax Processing System API",
    description="Backend API for tax processing system - Supabase operations and calculations",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include routers
app.include_router(calculations.router, prefix="/api/calculations", tags=["Calculations"])
app.include_router(cases.router, prefix="/api/cases", tags=["Cases"])
app.include_router(extraction.router, prefix="/api/extraction", tags=["Extraction"])
app.include_router(processing.router, prefix="/api/process", tags=["Processing"])
app.include_router(analysis.router, prefix="/api/analyze", tags=["Analysis"])
app.include_router(tabs.router, prefix="/api/tabs", tags=["Tabs"])
app.include_router(schedules.router, prefix="/api/schedules", tags=["Schedules"])
app.include_router(resolution_calculator.router, prefix="/api/resolution", tags=["Resolution Calculator"])
app.include_router(mock_extraction.router, prefix="/api", tags=["Mock/Testing"])


@app.get("/")
async def root():
    """Root endpoint"""
    return {
        "message": "Tax Processing System API",
        "version": "1.0.0",
        "docs": "/docs",
    }


@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {"status": "healthy"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)

