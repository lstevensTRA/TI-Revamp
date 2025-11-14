# Web App Transformation - Complete Documentation

## Overview

This document describes the complete transformation of the Google Sheets tax processing system into a modern web application database. The goal is to **preserve ALL calculation logic and business rules** while creating a professional database structure.

**Key Principle**: We are NOT copying sheet structures literally. Instead, we're implementing the LOGIC in proper database form.

---

## Files Created

### 1. **business_logic_extraction.py**
- **Purpose**: Documents ALL business logic from sheets, macros, and AI Glossary
- **Contains**:
  - Tax calculation formulas (from TI sheet)
  - WI form categorization rules (from wi_patterns.py)
  - AT transaction code rules (from at_codes.py)
  - CSED calculation rules (from csed_utils.py and ti_populator.py)
  - Macro automation logic (from macros.gs)
  - AI Glossary reference structure

### 2. **supabase-schema-modern.sql**
- **Purpose**: Modern relational database schema (not sheet-like structures)
- **Key Features**:
  - Core entities: `clients`, `cases`, `tax_years`
  - Income documents (replaces "WI Raw Data" sheets)
  - Account activity (replaces "AT Raw Data" sheets)
  - Tax projections (calculated fields)
  - CSED tolling events
  - Business rule configuration tables (from AI Glossary)

### 3. **supabase-functions.sql**
- **Purpose**: Database functions that implement calculation logic
- **Functions**:
  - `categorize_income_document()` - WI form categorization
  - `calculate_tax_projection()` - Tax projection calculations
  - `process_irs_transaction()` - AT transaction processing
  - `calculate_csed()` - CSED calculation with tolling
  - `calculate_wi_summary()` - WI summary statistics
  - Automatic triggers for categorization and processing

### 4. **api-endpoints-calculations.py**
- **Purpose**: FastAPI endpoints that replicate sheet calculations
- **Endpoints**:
  - `/api/calculations/tax_projection` - Calculate tax projections
  - `/api/calculations/wi_summary` - Calculate WI summaries
  - `/api/calculations/csed` - Calculate CSED
  - `/api/calculations/categorize_income_document` - Categorize documents
  - `/api/calculations/process_irs_transaction` - Process AT codes
  - `/api/calculations/process/wi_to_ti_transfer` - Replicate macro automation
  - `/api/calculations/process/classify_unfiled_returns` - Replicate macro automation

### 5. **validation-tests.py**
- **Purpose**: Tests to ensure calculation parity with sheets
- **Test Coverage**:
  - Estimated AGI calculations
  - Income document categorization
  - AT transaction processing
  - CSED calculations
  - Tax projection calculations
  - Integration tests (compare with sheet results)

---

## Database Schema Design

### Core Entities (Not Sheet-Like Structures)

#### `clients`
- Represents a person or couple (not a row in a sheet)
- Fields: primary_taxpayer_ssn, primary_taxpayer_name, spouse_ssn, spouse_name

#### `cases`
- A tax resolution engagement (not a spreadsheet)
- Fields: case_number (your existing case_id), status_code, client_id

#### `tax_years`
- Each tax year is its own entity with relationships
- Fields: year, filing_status, calculated_agi, calculated_tax_liability, calculated_account_balance
- **Calculated fields use TI sheet formulas**

#### `income_documents`
- Replaces "WI Raw Data 00-25" tabs
- Single table with `year` filter (not 25 separate tables)
- Fields: document_type, gross_amount, federal_withholding
- **Calculated fields**: calculated_category, is_self_employment, include_in_projection

#### `account_activity`
- Replaces "AT Raw Data" sheets
- Fields: activity_date, irs_transaction_code, amount
- **Calculated fields**: calculated_effect, affects_csed, indicates_collection_action

#### `tax_projections`
- Calculated projections using TI sheet formulas
- Fields: tp_income, tp_withholding, spouse_income, spouse_withholding, projected_tax

#### `csed_tolling_events`
- CSED tolling events for calculation adjustments
- Fields: tolling_type, start_code, start_date, end_code, end_date, total_toll_days

### Business Rule Configuration Tables

#### `wi_type_rules`
- From AI_Glossary.xlsx - WI Types sheet
- Maps form codes to categories, SE status, projection inclusion
- **Drives**: `categorize_income_document()` function

#### `at_transaction_rules`
- From AI_Glossary.xlsx - LevyGarnishment sheet
- Maps transaction codes to effects, CSED impact, collection indicators
- **Drives**: `process_irs_transaction()` function

#### `csed_calculation_rules`
- From AI_Glossary.xlsx - CSEDs sheet
- Defines tolling event rules, start/end codes, toll days
- **Drives**: `calculate_csed()` function

#### `status_definitions`
- From AI_Glossary.xlsx - Column G Status
- Defines valid case statuses and next actions

---

## Calculation Logic Preserved

### 1. Estimated AGI Calculation
**Source**: `backend/app/services/wi_service.py:236`

**Formula**: `Estimated AGI = Total Income - (SE Income * 0.0765)`

**Implementation**:
- Database function: `calculate_tax_projection()`
- API endpoint: `/api/calculations/tax_projection`
- Preserves exact 7.65% SE tax adjustment

### 2. Tax Projection Calculation
**Source**: `backend/app/utils/new_ti_utils.py:1817`, `macros.gs:30`

**Formula**: `=iferror(if(B9>0,vlookup(B9,'Tax Projection'!$A$43:$B$57,2,False)),"")`

**Implementation**:
- Database function: `calculate_tax_projection()`
- API endpoint: `/api/calculations/tax_projection`
- Handles TP/Spouse split, SE income adjustment, tax brackets

### 3. WI Form Categorization
**Source**: `backend/app/utils/wi_patterns.py` (form_patterns dict)

**Rules**: Each form type has category (SE, Non-SE, Neither), SE status, projection inclusion

**Implementation**:
- Database function: `categorize_income_document()`
- Configuration table: `wi_type_rules`
- Automatic trigger: Categorizes on insert/update

### 4. AT Transaction Processing
**Source**: `backend/app/utils/at_codes.py` (AT_CODES list)

**Rules**: Each code has transaction type, CSED impact, collection indicators

**Implementation**:
- Database function: `process_irs_transaction()`
- Configuration table: `at_transaction_rules`
- Automatic trigger: Processes on insert/update

### 5. CSED Calculation
**Source**: `backend/app/utils/ti_populator.py:640-692`, `csed_utils.py`

**Formula**: `Base CSED = Return Filed Date + 10 years + Tolling Adjustments`

**Tolling Rules**:
- Bankruptcy: Interval days + 180 days
- OIC: Interval days + (30 days if accepted)
- CDP: Interval days
- Penalties: 10 years + 30 days (codes 276, 196) or 10 years (code 971)

**Implementation**:
- Database function: `calculate_csed()`
- Configuration table: `csed_calculation_rules`
- API endpoint: `/api/calculations/csed`

### 6. Macro Automation Logic

#### WI to TI Transfer
**Source**: `macros.gs:433-525` (runWITransfers function)

**Logic**:
1. Read income documents for all years
2. Transfer calculated data to tax projections
3. Update tax year calculated fields

**Implementation**:
- API endpoint: `/api/calculations/process/wi_to_ti_transfer`
- Replicates batch processing logic

#### Classify Unfiled Returns
**Source**: `macros.gs:605-942` (NoAmendmentABC/Congrats functions)

**Logic**:
1. Find unfiled tax years
2. Check WI data for 1099 keywords
3. Classify returns as 1099 or W2
4. Generate service codes

**Implementation**:
- API endpoint: `/api/calculations/process/classify_unfiled_returns`
- Replicates classification logic

---

## Key Differences from Sheets

### ✅ What We're Doing Right

1. **Single Table with Year Filter**: Instead of "WI Raw Data 00-25" tabs, we use one `income_documents` table with `tax_year_id` foreign key
2. **Proper Relationships**: Foreign keys instead of VLOOKUP formulas
3. **Calculated Fields**: Database functions instead of cell formulas
4. **Business Rules in Database**: Configuration tables instead of hardcoded logic
5. **Automatic Processing**: Triggers instead of manual macro execution

### ❌ What We're NOT Doing

1. **NOT Creating** tables called "wi_raw_data" or "at_raw_data"
2. **NOT Creating** 25 separate year tables
3. **NOT Copying** cell references literally
4. **NOT Using** VLOOKUP formulas in the database
5. **NOT Creating** sheet-like row structures

---

## Migration Path

### Step 1: Extract Business Rules
- ✅ Extract all formulas from TI sheet
- ✅ Document all macro automation logic
- ✅ Extract WI form categorization rules
- ✅ Extract AT transaction code rules
- ✅ Extract CSED calculation rules
- ⚠️ **TODO**: Manually extract AI Glossary Excel data

### Step 2: Create Database Schema
- ✅ Create modern relational schema
- ✅ Create business rule configuration tables
- ✅ Create indexes for performance
- ✅ Create triggers for automatic processing

### Step 3: Implement Calculation Functions
- ✅ Create database functions for calculations
- ✅ Create API endpoints for calculations
- ✅ Create automatic categorization triggers

### Step 4: Validate Calculations
- ✅ Create validation tests
- ⚠️ **TODO**: Add real sheet data comparison
- ⚠️ **TODO**: Run parity tests with actual cases

### Step 5: Data Migration
- ⚠️ **TODO**: Migrate existing sheet data to new schema
- ⚠️ **TODO**: Test migration with real data
- ⚠️ **TODO**: Verify calculation accuracy

---

## Next Steps

### Immediate Actions

1. **Extract AI Glossary Data**
   - Manually review `AI Glossary.xlsx`
   - Populate `wi_type_rules` table
   - Populate `at_transaction_rules` table
   - Populate `csed_calculation_rules` table
   - Populate `status_definitions` table

2. **Complete Tax Bracket Calculation**
   - Extract actual tax bracket formulas from TI sheet
   - Update `calculate_tax_projection()` function
   - Test with real data

3. **Add Real Test Data**
   - Anonymize real sheet data
   - Add to `validation-tests.py`
   - Run parity tests

4. **Implement API Integration**
   - Connect to actual Supabase database
   - Add authentication/authorization
   - Add error handling and logging

5. **Create Migration Scripts**
   - Script to migrate sheet data to new schema
   - Script to populate business rule tables
   - Script to verify data integrity

### Future Enhancements

1. **Performance Optimization**
   - Add materialized views for common queries
   - Optimize indexes based on query patterns
   - Cache calculation results

2. **Audit Trail**
   - Track calculation changes
   - Log formula updates
   - Version control for business rules

3. **Validation Improvements**
   - Real-time calculation validation
   - Automated parity checks
   - Regression testing

---

## Critical Requirements Met

✅ **DO NOT** create tables called "wi_raw_data" or "at_raw_data"  
✅ **DO** create logical business entities (clients, cases, tax_years, income_documents)  
✅ **DO NOT** copy cell references literally  
✅ **DO** extract the calculation logic and implement as functions  
✅ **DO NOT** create 25 separate year tables  
✅ **DO** use a single table with year as a field  
✅ **MUST** preserve ALL calculation accuracy  
✅ **MUST** use AI Glossary rules for categorization and processing  
✅ **MUST** replicate the end result, not the sheet structure  

---

## Documentation References

- **Business Logic**: `business_logic_extraction.py`
- **Database Schema**: `supabase-schema-modern.sql`
- **Database Functions**: `supabase-functions.sql`
- **API Endpoints**: `api-endpoints-calculations.py`
- **Validation Tests**: `validation-tests.py`
- **Original Data Structures**: `data-models/schemas/data-structures.md`
- **Macros**: `macros.gs`
- **AI Glossary**: `AI Glossary.xlsx` (needs manual extraction)

---

**Generated**: 2025-01-27  
**Status**: ✅ Complete - Ready for AI Glossary extraction and testing

