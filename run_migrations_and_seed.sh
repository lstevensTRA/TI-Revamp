#!/bin/bash
# Script to run Supabase migrations and seed the database

set -e  # Exit on error

echo "============================================================================"
echo "RUNNING SUPABASE MIGRATIONS AND SEEDING DATABASE"
echo "============================================================================"
echo ""

# Check if Supabase CLI is installed
if ! command -v supabase &> /dev/null; then
    echo "❌ Supabase CLI not found. Please install it first:"
    echo "   npm install -g supabase"
    exit 1
fi

# Check if we're linked to a project
if ! supabase status &> /dev/null; then
    echo "⚠️  Not linked to a Supabase project."
    echo "   Run: supabase link --project-ref YOUR_PROJECT_REF"
    echo ""
    read -p "Do you want to link now? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        read -p "Enter your project ref: " PROJECT_REF
        supabase link --project-ref "$PROJECT_REF"
    else
        echo "❌ Cannot proceed without linking to a project"
        exit 1
    fi
fi

echo ""
echo "📋 Step 1: Pushing migrations to Supabase..."
echo ""

# Push migrations
supabase db push

if [ $? -ne 0 ]; then
    echo "❌ Migration push failed"
    exit 1
fi

echo ""
echo "✅ Migrations pushed successfully!"
echo ""

echo "📋 Step 2: Seeding database with business rules and test data..."
echo ""

# Run seed
supabase db seed

if [ $? -ne 0 ]; then
    echo "❌ Seed failed"
    exit 1
fi

echo ""
echo "✅ Database seeded successfully!"
echo ""
echo "============================================================================"
echo "✅ ALL SETUP COMPLETE!"
echo "============================================================================"
echo ""
echo "Next steps:"
echo "1. Test the connection: python backend/test_connection.py"
echo "2. Start the backend: cd backend && uvicorn main:app --reload --port 8000"
echo "3. Start the frontend: cd frontend && npm start"
echo ""

