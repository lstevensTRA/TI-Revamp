# Field Inventory vs Database Schema Comparison

## Summary

**Status**: ❌ **MANY FIELDS MISSING** - The `logiqs_raw_data` table only has 13 cell references, but the inventory shows ~100+ fields from the interview endpoint.

---

## ✅ **Fields in Database**

### 1. AT Sheets (Account Transcript) - ✅ COMPLETE
All 9 columns are in `account_activity` and `tax_years` tables:
- ✅ Response Date → `account_activity` (via tax_year)
- ✅ Form → `tax_years.source_file`
- ✅ Period → `tax_years.year`
- ✅ Primary → `tax_years` (via case → client)
- ✅ Secondary → `tax_years` (via case → client)
- ✅ Code → `account_activity.irs_transaction_code`
- ✅ Explanation → `account_activity.explanation`
- ✅ Date → `account_activity.activity_date`
- ✅ Data → `account_activity.amount`

### 2. WI Sheets (Wage & Income) - ✅ COMPLETE
All 15 columns are in `income_documents` table:
- ✅ Period → `tax_years.year`
- ✅ ID → `income_documents.fields` (JSONB)
- ✅ Request Date → `income_documents.fields` (JSONB)
- ✅ Response Date → `income_documents.fields` (JSONB)
- ✅ Tracking Number → `income_documents.fields` (JSONB)
- ✅ Form Type → `income_documents.document_type`
- ✅ Issuer ID → `income_documents.issuer_id`
- ✅ Issuer Detail → `income_documents.fields` (JSONB)
- ✅ Issuer Info → `income_documents.issuer_name`, `issuer_address`
- ✅ Recipient ID → `income_documents.recipient_id`
- ✅ Recipient Detail → `income_documents.fields` (JSONB)
- ✅ Recipient Info → `income_documents.recipient_name`, `recipient_address`
- ✅ Code → `income_documents.fields` (JSONB)
- ✅ Description → `income_documents.fields` (JSONB)
- ✅ Amount → `income_documents.gross_amount`, `federal_withholding`

### 3. TRT Sheets - ✅ COMPLETE
All 9 columns are in `trt_records` table:
- ✅ Response Date → `trt_records.response_date`
- ✅ Form Number → `trt_records.form_number`
- ✅ Tax Period Ending → `trt_records.tax_period_ending`
- ✅ Primary SSN → `trt_records.primary_ssn`
- ✅ Spouse SSN → `trt_records.spouse_ssn`
- ✅ Type → `trt_records.type`
- ✅ Category → `trt_records.category`
- ✅ Sub Category → `trt_records.sub_category`
- ✅ Data → `trt_records.data`, `trt_records.numeric_value`

### 4. Tax Projection Tab - ✅ COMPLETE
All 8 columns are in `tax_projections` table:
- ✅ Tax Period → `tax_projections.tax_period`
- ✅ TP Income → `tax_projections.tp_income`
- ✅ TP Withholding → `tax_projections.tp_withholding`
- ✅ Spouse Income → `tax_projections.spouse_income`
- ✅ Spouse Withholding → `tax_projections.spouse_withholding`
- ✅ Combined Income → `tax_projections.combined_income`
- ✅ Combined Withholding → `tax_projections.combined_withholding`
- ✅ Projected Tax → `tax_projections.projected_tax`

---

## ❌ **MISSING FIELDS**

### 1. Logiqs Raw Data Tab - ❌ **MAJOR GAPS**

**Current Database**: Only 13 cell references stored:
- c61, c76, c80, b79, b87, b88, b90, al4, al5, al7, al8, ak7, ak8
- Plus `raw_response` JSONB (stores full response)

**Missing from Database** (from COMPLETE_FIELD_INVENTORY.md):

#### Employment Section (Taxpayer - Column B)
- ❌ B3: `employment.clientEmployer` (currently only C61 mapped)
- ❌ B4: `employment.clientStartWorkingDate`
- ❌ B5: `employment.clientGrossIncome`
- ❌ B6: `employment.clientNetIncome`
- ❌ B7: `employment.clientFrequentlyPaid`

#### Employment Section (Spouse - Column C)
- ❌ C3: `employment.spouseEmployer` (currently only C76 mapped)
- ❌ C4: `employment.spouseStartWorkingDate`
- ❌ C5: `employment.spouseGrossIncome`
- ❌ C6: `employment.spouseNetIncome`
- ❌ C7: `employment.spouseFrequentlyPaid`

#### Household Section
- ❌ B10-C14: Household size, dependents, residency, occupancy status

#### Assets Section
- ❌ B18-B29: Bank accounts, cash, investments, life insurance, retirement, real estate, vehicles, personal effects, other assets
- ❌ D20-D29: Loans for investments, insurance, retirement, real estate, vehicles, personal effects, other assets
- ❌ I-P: Vehicles grid table (year, make, model, value, mileage, payment, loan balance, final payment date)
- ❌ S-Y: Real property grid table (address, value, purchased date/price, monthly payment, loan balance, final payment date)
- ❌ AB-AD: Bank accounts grid table (type, full name, balance)

#### Income Section
- ❌ B33-B38: Taxpayer and spouse wages, social security, pension
- ❌ B39-B47: Other income (dividends, rental, distributions, alimony, child support, additional income)

#### Expenses Section
- ❌ B50-B53: Family size, state, county
- ❌ B56-B60: Food, housekeeping, apparel, personal care, misc
- ❌ B64-B75: Housing expenses (mortgage, rent, insurance, property tax, utilities)
- ❌ B79-B81: Healthcare (health insurance, prescriptions, copays)
- ❌ B84: Total taxes
- ❌ B87-B90: Court payments, child care, life insurance
- ❌ AK2-AK8: Transportation (vehicle count, public transport, auto expenses)
- ❌ Starting row 91: Other expenses grid table

#### IRS Standards Data
- ❌ C56-C61: Food, housekeeping, apparel, personal care, misc, total
- ❌ AL4-AL8: Public transport, operating cost, ownership costs

**Total Missing**: ~90+ individual fields + 4 grid tables

---

## 🔧 **Recommended Solution**

### Option 1: Expand `logiqs_raw_data` Table (Recommended)
Add columns for all cell references from the inventory:

```sql
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b3 TEXT; -- employment.clientEmployer
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b4 DATE; -- employment.clientStartWorkingDate
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b5 DECIMAL(15,2); -- employment.clientGrossIncome
-- ... (add all ~100+ cell references)
```

**Pros**: Direct cell reference mapping, easy to query
**Cons**: Very wide table (~100+ columns)

### Option 2: Use JSONB Structure (Current Approach - Needs Enhancement)
Store all fields in `raw_response` JSONB and add computed columns for commonly used fields:

```sql
-- Keep raw_response JSONB for full data
-- Add computed columns for key fields used in formulas
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS employment_data JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS assets_data JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS income_data JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS expenses_data JSONB;
```

**Pros**: Flexible, can store all data
**Cons**: Harder to query specific cells, requires JSON path queries

### Option 3: Hybrid Approach (BEST)
- Keep the 13 cell references that are used in formulas (current columns)
- Add structured JSONB columns for major sections (employment, assets, income, expenses)
- Create a separate `logiqs_raw_data_cells` table for dynamic cell references

```sql
-- Add structured sections
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS employment JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS household JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS assets JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS income JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS expenses JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS irs_standards JSONB;

-- Create grid tables
CREATE TABLE IF NOT EXISTS logiqs_raw_data_vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    year TEXT,
    make TEXT,
    model TEXT,
    current_value DECIMAL(15,2),
    mileage TEXT,
    monthly_payment DECIMAL(15,2),
    loan_balance DECIMAL(15,2),
    final_payment_date DATE
);

CREATE TABLE IF NOT EXISTS logiqs_raw_data_real_property (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    property_address TEXT,
    current_value DECIMAL(15,2),
    purchased_date DATE,
    purchased_price DECIMAL(15,2),
    monthly_payment DECIMAL(15,2),
    loan_balance DECIMAL(15,2),
    final_payment_date DATE
);

CREATE TABLE IF NOT EXISTS logiqs_raw_data_bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    type TEXT,
    full_name TEXT,
    balance DECIMAL(15,2)
);

CREATE TABLE IF NOT EXISTS logiqs_raw_data_other_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    name TEXT,
    amount DECIMAL(15,2)
);
```

---

## 📊 **Missing Fields Count**

| Category | Fields in Inventory | Fields in Database | Missing |
|----------|-------------------|-------------------|---------|
| Logiqs Raw Data | ~100+ | 13 | ~90+ |
| AT Sheets | 9 | 9 | 0 ✅ |
| WI Sheets | 15 | 15 | 0 ✅ |
| TRT Sheets | 9 | 9 | 0 ✅ |
| Tax Projection | 8 | 8 | 0 ✅ |
| **TOTAL** | **~150+** | **54** | **~90+** |

---

## ✅ **Action Items**

1. **URGENT**: Expand `logiqs_raw_data` table to include all interview data fields
2. Create grid tables for vehicles, real property, bank accounts, other expenses
3. Update `save_logiqs_raw_data()` function to map all fields from interview response
4. Update frontend Field Mapping page to show all fields
5. Test with actual interview data to verify all fields are captured

---

**Last Updated**: 2025-01-27

