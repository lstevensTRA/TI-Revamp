# Quick Start Testing Guide

**Status**: ✅ **READY TO TEST**

---

## ⚡ Quick Test (5 minutes)

### Step 1: Run Migrations

```bash
# Using Supabase CLI
cd supabase
supabase db reset  # This will run ALL migrations in order

# OR manually via Supabase Dashboard
# Go to SQL Editor → Run each migration file in order:
# 1. 20250127000014_normalized_schema_v2.sql
# 2. 20250127000015_phase2_improvements.sql
```

### Step 2: Verify Schema

```sql
-- Run the verification script
\i test_schema_setup.sql

-- OR copy/paste the contents of test_schema_setup.sql into SQL editor
```

**Expected**: All checks show ✅ PASS

### Step 3: Quick Smoke Test

```sql
-- Create a test case
INSERT INTO cases (case_id, client_name, status)
VALUES ('TEST-001', 'Test Client', 'NEW')
RETURNING id;

-- Save the returned UUID, then:

-- Insert test employment
INSERT INTO employment_information (
    case_id, person_type, employer_name, gross_monthly_income
)
VALUES (
    'PASTE_UUID_HERE',  -- Replace with UUID from above
    'taxpayer',
    'Test Employer',
    5000.00
);

-- Test the function
SELECT * FROM calculate_total_monthly_income('PASTE_UUID_HERE');

-- Expected: Should return taxpayer_income = 5000.00
```

**If this works**: ✅ Schema is ready!

---

## 🎯 What to Test

### ✅ Must Test (Critical)
1. **Migrations run without errors**
2. **Tables created successfully**
3. **Functions work** (`calculate_total_monthly_income`, `calculate_disposable_income`)
4. **Views return data** (at least one view works)

### ⚠️ Should Test (Important)
5. **Audit columns populate** (created_by, updated_by)
6. **Soft delete works** (deleted_at)
7. **RLS policies** (if you have auth set up)

### 📋 Nice to Test (Optional)
8. **Migration function** (if you have old `logiqs_raw_data` table)
9. **All views** (v_tax_investigation, v_resolution_options, etc.)
10. **Performance** (with larger datasets)

---

## 🐛 If Something Fails

### Migration Errors
- **Check**: Are you running migrations in order?
- **Fix**: Run `20250127000014` first, then `20250127000015`

### Function Errors
- **Check**: Do the tables exist?
- **Fix**: Run the table creation migration first

### View Errors
- **Check**: Do underlying tables have data?
- **Fix**: Insert test data first, then query views

---

## ✅ Success Criteria

**You're good to go if**:
- ✅ Migrations run without errors
- ✅ Verification script shows all ✅ PASS
- ✅ At least one function works
- ✅ At least one view returns data

**Then proceed to**:
- Full testing with real data
- Frontend integration
- Performance testing

---

## 📞 Need Help?

1. Check `TESTING_GUIDE.md` for detailed test plan
2. Check migration files for any error messages
3. Verify Supabase connection is working
4. Check that `cases` table exists (required for foreign keys)

---

**Ready?** Run the Quick Test above! 🚀

