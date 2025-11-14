#!/usr/bin/env python3
"""
Check if new tables and columns exist
"""

import os
from dotenv import load_dotenv
from supabase import create_client

load_dotenv('backend/.env')

SUPABASE_URL = os.getenv('SUPABASE_URL')
SUPABASE_KEY = os.getenv('SUPABASE_SERVICE_ROLE_KEY')

supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

checks = {
    'resolution_calculations table': False,
    'account_activity.is_levy column': False,
    'account_activity.is_garnishment column': False,
    'account_activity.is_aur column': False,
    'tax_years.reason column': False,
    'tax_years.status column': False,
    'analyze_case_complete function': False,
}

# Check table
try:
    supabase.table("resolution_calculations").select("id").limit(1).execute()
    checks['resolution_calculations table'] = True
except:
    pass

# Check columns by trying to select them
try:
    supabase.table("account_activity").select("is_levy, is_garnishment, is_aur").limit(1).execute()
    checks['account_activity.is_levy column'] = True
    checks['account_activity.is_garnishment column'] = True
    checks['account_activity.is_aur column'] = True
except:
    pass

try:
    supabase.table("tax_years").select("reason, status").limit(1).execute()
    checks['tax_years.reason column'] = True
    checks['tax_years.status column'] = True
except:
    pass

# Check function
try:
    cases = supabase.table("cases").select("id").limit(1).execute()
    if cases.data:
        supabase.rpc("analyze_case_complete", {"p_case_id": cases.data[0]["id"]}).execute()
        checks['analyze_case_complete function'] = True
except:
    pass

print("\n📊 Migration Status Check:\n")
for item, exists in checks.items():
    status = "✅" if exists else "❌"
    print(f"{status} {item}")

missing = [item for item, exists in checks.items() if not exists]
if missing:
    print(f"\n⚠️  Missing: {', '.join(missing)}")
    print("\n💡 Run the full migration:")
    print("   1. Go to: https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/sql")
    print("   2. Copy contents of: supabase/migrations/20250127000005_add_integrated_analysis.sql")
    print("   3. Paste and run it")
else:
    print("\n✅ All migrations applied!")

