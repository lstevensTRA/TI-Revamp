# 🚀 RUN MIGRATIONS AND SETUP DATABASE

This guide will help you actually **RUN** the migrations and set up the database with real data.

## Prerequisites

1. **Supabase CLI installed**:
   ```bash
   npm install -g supabase
   ```

2. **Linked to your Supabase project**:
   ```bash
   supabase link --project-ref egxjuewegzdctsfwuslf
   ```

3. **Environment variables** - ✅ Already configured!
   - ✅ `backend/.env` - Already has your Supabase credentials
   - ✅ `frontend/.env` - Already has your Supabase credentials

## Step-by-Step Setup

### Option 1: Automated Script (Recommended)

Simply run:

```bash
./run_migrations_and_seed.sh
```

This script will:
1. Check if Supabase CLI is installed
2. Check if you're linked to a project
3. Push all migrations
4. Seed the database with business rules and test data

### Option 2: Manual Steps

#### Step 1: Push Migrations

```bash
supabase db push
```

This will run all migration files in `supabase/migrations/`:
- `20250127000001_create_tax_processing_schema.sql` - Creates all tables
- `20250127000002_create_indexes.sql` - Creates performance indexes
- `20250127000003_rls_policies.sql` - Sets up Row Level Security
- `20250127000004_create_functions.sql` - Creates calculation functions

#### Step 2: Seed the Database

```bash
supabase db seed
```

This will run `supabase/seed.sql` which includes:
- **WI Type Rules**: All income document types (W-2, 1099-NEC, 1099-MISC, etc.)
- **AT Transaction Rules**: All IRS transaction codes (150, 290, 480, etc.)
- **CSED Calculation Rules**: CSED tolling rules
- **Status Definitions**: Case status codes
- **Test Data**: 3 sample cases with realistic data

## Verify Everything Works

### Test 1: Connection Test

```bash
cd backend
python test_connection.py
```

This will:
- ✅ Test Supabase connection
- ✅ Verify business rules are seeded
- ✅ Verify seed data exists
- ✅ Create a test case
- ✅ Run calculations
- ✅ Calculate resolution options

### Test 2: End-to-End Case Processing

```bash
cd backend
python case_processing_test.py CASE-001
```

This will:
- ✅ Call `tiparser.onrender.com` to extract case data
- ✅ Save extracted data to Supabase
- ✅ Run all calculations
- ✅ Calculate resolution options
- ✅ Verify results in database

## What Gets Created

### Tables Created
- ✅ `clients` - Taxpayers
- ✅ `cases` - Tax resolution engagements
- ✅ `tax_years` - Individual tax years
- ✅ `income_documents` - Income forms (W-2, 1099s)
- ✅ `account_activity` - IRS account transcript transactions
- ✅ `tax_projections` - Calculated tax projections
- ✅ `csed_tolling_events` - CSED tolling events
- ✅ `resolution_options` - Resolution options (IA, OIC, CNC)
- ✅ `wi_type_rules` - Income document categorization rules
- ✅ `at_transaction_rules` - IRS transaction code rules
- ✅ `csed_calculation_rules` - CSED calculation rules
- ✅ `status_definitions` - Status code definitions

### Business Rules Seeded
- ✅ **15+ WI Type Rules** (W-2, 1099-NEC, 1099-MISC, 1099-K, etc.)
- ✅ **25+ AT Transaction Rules** (150, 290, 480, 520, 971, etc.)
- ✅ **7 CSED Calculation Rules** (base CSED, bankruptcy, OIC, etc.)
- ✅ **8 Status Definitions** (NEW, PROCESSING, READY, etc.)

### Test Data Seeded
- ✅ **3 Test Cases**:
  - CASE-001: W-2 only case (simple)
  - CASE-002: 1099 case with multiple years (complex)
  - TEST-CONNECTION-001: Created by test script

## Troubleshooting

### Error: "Not linked to a project"
```bash
supabase link --project-ref YOUR_PROJECT_REF
```

### Error: "Migration failed"
Check the migration files for syntax errors. You can also run migrations manually:
```bash
supabase db reset  # WARNING: This will delete all data!
```

### Error: "Connection failed" in test
1. ✅ Your `.env` files are already configured correctly
2. Make sure you've run the migrations: `./run_migrations_and_seed.sh`
3. Check Supabase dashboard to verify tables exist

### Error: "Business rules not found"
Make sure you ran `supabase db seed` after migrations.

## Next Steps

Once migrations are complete:

1. **Start the backend**:
   ```bash
   cd backend
   uvicorn main:app --reload --port 8000
   ```

2. **Start the frontend**:
   ```bash
   cd frontend
   npm start
   ```

3. **Test the full flow**:
   ```bash
   python backend/case_processing_test.py CASE-001
   ```

## Frontend Connection

The frontend is **already configured** and will automatically connect to Supabase when you start it:
- ✅ `frontend/.env` - Already has `REACT_APP_SUPABASE_URL` and `REACT_APP_SUPABASE_ANON_KEY`
- ✅ `frontend/src/lib/supabase.ts` - Uses environment variables from `.env`

The Excel-like grid will load real data from Supabase, not mock data!
