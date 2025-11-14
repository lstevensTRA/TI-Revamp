#!/bin/bash

# Tax Processing System - Complete Setup Script

set -e

echo "🚀 Setting up Tax Processing System..."

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Step 1: Install Supabase CLI
echo -e "${BLUE}Step 1: Installing Supabase CLI...${NC}"
if ! command -v supabase &> /dev/null; then
    npm install -g supabase
    echo -e "${GREEN}✓ Supabase CLI installed${NC}"
else
    echo -e "${GREEN}✓ Supabase CLI already installed${NC}"
fi

# Step 2: Initialize Supabase (if not already done)
if [ ! -d "supabase" ]; then
    echo -e "${BLUE}Step 2: Initializing Supabase...${NC}"
    supabase init
    echo -e "${GREEN}✓ Supabase initialized${NC}"
else
    echo -e "${GREEN}✓ Supabase already initialized${NC}"
fi

# Step 3: Check if linked to cloud project
echo -e "${BLUE}Step 3: Checking Supabase connection...${NC}"
echo -e "${YELLOW}Do you want to link to a cloud project? (y/n)${NC}"
read -r response
if [[ "$response" =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Enter your Supabase project ref:${NC}"
    read -r project_ref
    supabase link --project-ref "$project_ref"
    echo -e "${GREEN}✓ Linked to cloud project${NC}"
else
    echo -e "${YELLOW}Using local Supabase (requires Docker)${NC}"
    echo -e "${YELLOW}Starting local Supabase...${NC}"
    supabase start
fi

# Step 4: Run migrations
echo -e "${BLUE}Step 4: Running database migrations...${NC}"
supabase db reset
echo -e "${GREEN}✓ Migrations applied${NC}"

# Step 5: Seed data
echo -e "${BLUE}Step 5: Seeding test data...${NC}"
if [ -f "supabase/seed.sql" ]; then
    supabase db seed
    echo -e "${GREEN}✓ Test data seeded${NC}"
else
    echo -e "${YELLOW}⚠ No seed file found${NC}"
fi

# Step 6: Setup backend
echo -e "${BLUE}Step 6: Setting up backend...${NC}"
cd backend || exit

if [ ! -f ".env" ]; then
    echo -e "${YELLOW}Creating .env file...${NC}"
    cp .env.example .env
    echo -e "${YELLOW}⚠ Please edit backend/.env with your Supabase credentials${NC}"
else
    echo -e "${GREEN}✓ .env file exists${NC}"
fi

if [ ! -d "venv" ]; then
    echo -e "${YELLOW}Creating virtual environment...${NC}"
    python3 -m venv venv
fi

echo -e "${YELLOW}Installing Python dependencies...${NC}"
source venv/bin/activate 2>/dev/null || source venv/Scripts/activate 2>/dev/null
pip install -r requirements.txt
echo -e "${GREEN}✓ Backend dependencies installed${NC}"

cd ..

# Step 7: Setup frontend
echo -e "${BLUE}Step 7: Setting up frontend...${NC}"
if [ ! -d "frontend" ]; then
    echo -e "${YELLOW}Creating React app...${NC}"
    npx create-react-app frontend --template typescript
    echo -e "${GREEN}✓ Frontend created${NC}"
else
    echo -e "${GREEN}✓ Frontend already exists${NC}"
fi

cd frontend || exit

if [ ! -f ".env" ]; then
    echo -e "${YELLOW}Creating .env file...${NC}"
    cat > .env << EOF
REACT_APP_SUPABASE_URL=http://localhost:54321
REACT_APP_SUPABASE_ANON_KEY=your-anon-key-here
REACT_APP_API_URL=http://localhost:8000
EOF
    echo -e "${YELLOW}⚠ Please edit frontend/.env with your Supabase credentials${NC}"
else
    echo -e "${GREEN}✓ .env file exists${NC}"
fi

echo -e "${YELLOW}Installing frontend dependencies...${NC}"
npm install ag-grid-react ag-grid-community @supabase/supabase-js axios react-router-dom
npm install --save-dev @types/react-router-dom
echo -e "${GREEN}✓ Frontend dependencies installed${NC}"

cd ..

# Summary
echo ""
echo -e "${GREEN}✅ Setup complete!${NC}"
echo ""
echo -e "${BLUE}Next steps:${NC}"
echo "1. Edit backend/.env with your Supabase credentials"
echo "2. Edit frontend/.env with your Supabase credentials"
echo "3. Start backend: cd backend && source venv/bin/activate && uvicorn main:app --reload"
echo "4. Start frontend: cd frontend && npm start"
echo ""
echo -e "${YELLOW}Get your Supabase credentials from:${NC}"
echo "  - Cloud: https://supabase.com/dashboard → Project Settings → API"
echo "  - Local: Run 'supabase status' after starting local Supabase"

