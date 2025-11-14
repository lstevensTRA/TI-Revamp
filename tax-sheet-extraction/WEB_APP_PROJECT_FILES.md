# Web App Transformation Project - Required Files

## ✅ Core Web App Files (MUST HAVE)

These files are essential for the web app transformation:

### 1. **Business Logic & Rules**
- ✅ `business_logic_extraction.py` - ALL calculation formulas and business rules
- ✅ `macros.gs` - Macro automation logic reference
- ✅ `AI Glossary.xlsx` - Business rule definitions (needs manual extraction)

### 2. **Database Schema**
- ✅ `supabase-schema-modern.sql` - Modern relational schema (NOT sheet-like)
- ✅ `supabase-functions.sql` - Database functions for calculations

### 3. **API Endpoints**
- ✅ `api-endpoints-calculations.py` - FastAPI endpoints replicating sheet calculations

### 4. **Validation & Testing**
- ✅ `validation-tests.py` - Tests for calculation parity

### 5. **Documentation**
- ✅ `WEB_APP_TRANSFORMATION_COMPLETE.md` - Complete transformation guide

---

## 📚 Reference Files (USEFUL BUT NOT REQUIRED)

These are from the original extraction and useful for reference:

### Original Extraction Documentation
- `README.md` - Original extraction overview
- `INDEX.md` - Extraction index
- `endpoints/api-endpoints.md` - Original API documentation
- `functions/calculations/tax-calculations.md` - Tax calculation docs
- `functions/core-processing/*.md` - Processing documentation
- `integrations/*.md` - Integration documentation
- `scripts/execution-paths.md` - Execution flow documentation

### Old Schema Files (Sheet-like, NOT for web app)
- ⚠️ `supabase-schema.sql` - Old sheet-like schema (don't use)
- ⚠️ `SUPABASE_SCHEMA_COMPLETE.md` - Old schema documentation (don't use)
- ⚠️ `utils/sheet_to_supabase_migration.py` - Old migration (don't use)
- ⚠️ `utils/data_transformations.py` - Old transformations (don't use)

### Data Models (Reference Only)
- `data-models/schemas/data-structures.md` - Original data structures (reference)
- `configs/*.md` - Configuration reference

---

## 🎯 Minimum Files for Web App Project

If you want to create a separate project, copy these files:

```
web-app-transformation/
├── business_logic_extraction.py      # Core business logic
├── supabase-schema-modern.sql         # Modern database schema
├── supabase-functions.sql             # Database functions
├── api-endpoints-calculations.py     # API endpoints
├── validation-tests.py                # Tests
├── WEB_APP_TRANSFORMATION_COMPLETE.md # Documentation
├── macros.gs                          # Macro reference
└── AI Glossary.xlsx                   # Business rules (needs extraction)
```

---

## 📋 Checklist for New Project

### Files to Copy
- [ ] `business_logic_extraction.py`
- [ ] `supabase-schema-modern.sql`
- [ ] `supabase-functions.sql`
- [ ] `api-endpoints-calculations.py`
- [ ] `validation-tests.py`
- [ ] `WEB_APP_TRANSFORMATION_COMPLETE.md`
- [ ] `macros.gs` (for reference)
- [ ] `AI Glossary.xlsx` (for reference)

### Files to Extract Data From
- [ ] `AI Glossary.xlsx` → Populate business rule tables
- [ ] `macros.gs` → Verify macro logic is replicated

### Optional Reference Files
- [ ] Original extraction docs (for understanding context)
- [ ] `data-models/schemas/data-structures.md` (for reference)

---

## 🚫 Do NOT Copy (Old Sheet-like Approach)

- ❌ `supabase-schema.sql` - Old sheet-like schema
- ❌ `SUPABASE_SCHEMA_COMPLETE.md` - Old schema docs
- ❌ `utils/sheet_to_supabase_migration.py` - Old migration
- ❌ `utils/data_transformations.py` - Old transformations

These are from the initial extraction and use a sheet-like approach. The new web app uses a modern relational design instead.

---

## 📝 Notes

1. **AI Glossary Extraction**: The `AI Glossary.xlsx` file needs to be manually reviewed to populate:
   - `wi_type_rules` table
   - `at_transaction_rules` table
   - `csed_calculation_rules` table
   - `status_definitions` table

2. **Macro Reference**: The `macros.gs` file is kept for reference to verify that all macro automation logic has been replicated in the API endpoints.

3. **Original Extraction**: The original extraction documentation is useful for understanding the system but not required for the web app implementation.

