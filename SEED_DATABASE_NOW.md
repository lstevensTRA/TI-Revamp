# 🌱 Seed the Database - Quick Guide

## ✅ Migrations are Done!

Your migrations have been pushed successfully. Now you need to **seed the database** with business rules and test data.

## 🚀 Quick Method: Use Supabase Dashboard

### Step 1: Open Supabase SQL Editor

1. Go to: https://supabase.com/dashboard
2. Select your project (egxjuewegzdctsfwuslf)
3. Click on **"SQL Editor"** in the left sidebar
4. Click **"New query"**

### Step 2: Copy and Run Seed SQL

1. Open the file: `supabase/seed.sql`
2. **Copy ALL the contents** (Cmd+A, Cmd+C)
3. **Paste** into the SQL Editor in Supabase dashboard
4. Click **"Run"** (or press Cmd+Enter)

### Step 3: Verify

You should see:
- ✅ "Success. No rows returned" (or similar success message)
- ✅ No errors

## 🧪 Test It Works

After seeding, run:

```bash
cd backend
python3 test_connection.py
```

You should now see:
- ✅ Business rules found (15+ WI rules, 25+ AT rules)
- ✅ Test cases found (CASE-001, CASE-002)
- ✅ All tests passing

## 📝 What Gets Seeded

- ✅ **15+ WI Type Rules** - Income document types
- ✅ **25+ AT Transaction Rules** - IRS transaction codes  
- ✅ **7 CSED Calculation Rules** - CSED tolling rules
- ✅ **8 Status Definitions** - Case status codes
- ✅ **3 Test Cases** - Sample data for testing

---

**That's it!** Once seeded, you can start the backend and frontend.

