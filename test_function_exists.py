#!/usr/bin/env python3
"""
Test if analyze_case_complete function exists in Supabase
"""

import os
from dotenv import load_dotenv
from supabase import create_client

load_dotenv('backend/.env')

SUPABASE_URL = os.getenv('SUPABASE_URL')
SUPABASE_KEY = os.getenv('SUPABASE_SERVICE_ROLE_KEY')

if not SUPABASE_URL or not SUPABASE_KEY:
    print("❌ Missing Supabase credentials in backend/.env")
    exit(1)

supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

# Try to call the function
print("Testing if analyze_case_complete function exists...")

try:
    # First, get a case ID
    cases = supabase.table("cases").select("id").limit(1).execute()
    
    if not cases.data:
        print("❌ No cases found in database")
        exit(1)
    
    case_uuid = cases.data[0]["id"]
    print(f"✓ Found case: {case_uuid}")
    
    # Try to call the function
    result = supabase.rpc("analyze_case_complete", {"p_case_id": case_uuid}).execute()
    
    print("✅ Function exists and works!")
    print(f"Result keys: {list(result.data.keys()) if result.data else 'No data'}")
    
except Exception as e:
    error_msg = str(e)
    print(f"❌ Error: {error_msg}")
    
    if "does not exist" in error_msg or "404" in error_msg or "function" in error_msg.lower():
        print("\n⚠️  Function does not exist in database!")
        print("\n📋 To fix this, run the migration SQL manually:")
        print("   1. Go to: https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/sql")
        print("   2. Copy the contents of: supabase/migrations/20250127000005_add_integrated_analysis.sql")
        print("   3. Paste and run it")
    else:
        print(f"\n⚠️  Unexpected error - function may exist but has issues")
    exit(1)

