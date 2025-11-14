#!/usr/bin/env python3
"""
Directly apply the migration by executing SQL via Supabase connection
"""

import os
import sys
from dotenv import load_dotenv
import psycopg2
from psycopg2.extensions import ISOLATION_LEVEL_AUTOCOMMIT

load_dotenv('backend/.env')

SUPABASE_URL = os.getenv('SUPABASE_URL', '')

if not SUPABASE_URL:
    print("❌ SUPABASE_URL not found in backend/.env")
    sys.exit(1)

# Extract database connection info from Supabase URL
# Format: https://xxxxx.supabase.co
# We need to connect to: xxxxx.supabase.co:5432

# Get connection string from environment or construct it
# Supabase connection string format: postgresql://postgres:[PASSWORD]@[HOST]:5432/postgres

# Try to get password from env
DB_PASSWORD = os.getenv('SUPABASE_DB_PASSWORD') or os.getenv('DATABASE_PASSWORD')

if not DB_PASSWORD:
    print("⚠️  Database password not found in environment variables")
    print("\n📋 To get your database password:")
    print("   1. Go to: https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/settings/database")
    print("   2. Copy the 'Connection string' (under 'Connection string' or 'Connection pooling')")
    print("   3. Set it as SUPABASE_DB_PASSWORD in backend/.env")
    print("\n   OR run the SQL manually:")
    print("   1. Go to: https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/sql")
    print("   2. Copy contents of: supabase/migrations/20250127000005_add_integrated_analysis.sql")
    print("   3. Paste and run")
    sys.exit(1)

# Extract host from URL
host = SUPABASE_URL.replace('https://', '').replace('http://', '').replace('.supabase.co', '')

# Construct connection string
conn_string = f"postgresql://postgres.{host}:{DB_PASSWORD}@aws-0-us-west-1.pooler.supabase.com:6543/postgres"

print("🔌 Attempting to connect to database...")

try:
    # Connect to database
    conn = psycopg2.connect(conn_string)
    conn.set_isolation_level(ISOLATION_LEVEL_AUTOCOMMIT)
    cursor = conn.cursor()
    
    print("✅ Connected to database")
    
    # Read migration file
    migration_file = "supabase/migrations/20250127000005_add_integrated_analysis.sql"
    print(f"📖 Reading migration file: {migration_file}")
    
    with open(migration_file, 'r') as f:
        sql = f.read()
    
    print("🚀 Executing migration...")
    
    # Execute SQL
    cursor.execute(sql)
    
    print("✅ Migration executed successfully!")
    
    # Verify function exists
    cursor.execute("""
        SELECT EXISTS (
            SELECT 1 FROM pg_proc 
            WHERE proname = 'analyze_case_complete'
        );
    """)
    
    exists = cursor.fetchone()[0]
    
    if exists:
        print("✅ Function 'analyze_case_complete' verified!")
    else:
        print("⚠️  Function may not have been created - check for errors above")
    
    cursor.close()
    conn.close()
    
    print("\n🎉 Migration complete!")
    print("   Test it with: python3 test_function_exists.py")
    
except psycopg2.OperationalError as e:
    print(f"❌ Connection error: {e}")
    print("\n💡 Alternative: Run SQL manually via Supabase Dashboard")
    print("   1. Go to: https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/sql")
    print("   2. Copy contents of: supabase/migrations/20250127000005_add_integrated_analysis.sql")
    print("   3. Paste and run")
    sys.exit(1)
    
except Exception as e:
    print(f"❌ Error: {e}")
    import traceback
    traceback.print_exc()
    sys.exit(1)

