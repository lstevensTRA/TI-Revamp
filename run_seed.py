#!/usr/bin/env python3
"""
Run seed SQL directly via Supabase connection
"""

import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'backend'))

from app.database import get_supabase_client
from app.config import settings

def run_seed():
    """Read and execute seed SQL"""
    supabase = get_supabase_client()
    
    # Read seed file
    seed_file = os.path.join(os.path.dirname(__file__), 'supabase', 'seed.sql')
    
    with open(seed_file, 'r') as f:
        sql = f.read()
    
    # Split by semicolons and execute each statement
    # Note: Supabase client doesn't support raw SQL, so we'll use RPC or direct inserts
    print("⚠️  Supabase Python client doesn't support raw SQL execution")
    print("   You need to run the seed SQL manually in Supabase SQL Editor")
    print(f"\n   File: {seed_file}")
    print("\n   Or use the Supabase dashboard:")
    print("   1. Go to https://supabase.com/dashboard")
    print("   2. Select your project")
    print("   3. Go to SQL Editor")
    print("   4. Copy and paste the contents of supabase/seed.sql")
    print("   5. Click 'Run'")

if __name__ == "__main__":
    run_seed()

