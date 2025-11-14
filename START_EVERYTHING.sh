#!/bin/bash

# Script to start everything and verify it's working

echo "🚀 Starting Tax Processing System..."
echo ""

# Check if backend .env exists
if [ ! -f "backend/.env" ]; then
    echo "❌ Error: backend/.env not found"
    echo "   Please configure your Supabase credentials first"
    exit 1
fi

# Check if frontend .env exists
if [ ! -f "frontend/.env" ]; then
    echo "❌ Error: frontend/.env not found"
    echo "   Please configure your Supabase credentials first"
    exit 1
fi

echo "✅ Environment files found"
echo ""

# Test backend connection
echo "📡 Testing backend connection..."
cd backend
source venv/bin/activate 2>/dev/null || source venv/Scripts/activate 2>/dev/null

if ! python test_connection.py 2>&1 | head -20; then
    echo "⚠️  Backend connection test had issues"
    echo "   Make sure migrations have been run in Supabase"
fi

echo ""
echo "✅ Setup complete!"
echo ""
echo "To start the system:"
echo ""
echo "Terminal 1 - Backend:"
echo "  cd backend"
echo "  source venv/bin/activate"
echo "  uvicorn main:app --reload"
echo ""
echo "Terminal 2 - Frontend:"
echo "  cd frontend"
echo "  npm start"
echo ""
echo "Then visit: http://localhost:3000"
echo "And search for case: CASE-001"

