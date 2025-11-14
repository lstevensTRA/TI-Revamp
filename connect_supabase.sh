#!/bin/bash
# Supabase CLI Connection Commands

echo "=== SUPABASE CLI CONNECTION ==="
echo ""
echo "1. Link project:"
echo "   supabase link --project-ref egxjuewegzdctsfwuslf"
echo ""
echo "2. If that hangs, try with database password:"
echo "   supabase link --project-ref egxjuewegzdctsfwuslf --password YOUR_PASSWORD"
echo ""
echo "3. Or use direct psql connection:"
echo "   psql 'postgresql://postgres.egxjuewegzdctsfwuslf:[PASSWORD]@aws-0-us-east-2.pooler.supabase.com:6543/postgres'"
echo ""
echo "4. Get password from:"
echo "   https://supabase.com/dashboard/project/egxjuewegzdctsfwuslf/settings/database"
echo ""

