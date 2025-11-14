# Mapping, Macros, Tabs, and Calculations - Current State Assessment

## 📋 DATA_MAPPING_GUIDE.md Review

**Status: ✅ VERY HELPFUL**

The guide provides:
- Complete data flow: PDFs → Sheets → TI Sheet → Logiqs
- Detailed AT, WI, TRT column mappings
- TI sheet structure with all tabs
- WI → TI transfer logic (macros.gs:433-525)
- All macro functions that need replication
- Field reference tables

---

## 🗺️ MAPPING STATUS

### ✅ **Fully Mapped**

#### AT (Account Transcript) Data
- ✅ All 9 columns mapped: Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data
- ✅ Saved to: `tax_years` + `account_activity` tables
- ✅ New fields added: `owner`, `source_file`, `taxable_income`, `tax_per_return`, `accrued_interest`, `accrued_penalty`
- ✅ Displayed in: Tax Investigation tab, AT Raw Data tab

#### WI (Wage & Income) Data
- ✅ All 15 columns mapped: Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID/Detail/Info, Recipient ID/Detail/Info, Code, Description, Amount
- ✅ Saved to: `income_documents` table
- ✅ New fields added: `issuer_id`, `issuer_name`, `issuer_address`, `recipient_id`, `recipient_name`, `recipient_address`, `combined_income`, `fields` (JSONB)
- ✅ Displayed in: Tax Investigation tab, WI Raw Data tab

### ⚠️ **Partially Mapped / Needs Verification**

#### TRT (Tax Return Transcript) Data
- ⚠️ Schema exists but extraction not fully implemented
- ⚠️ 9 columns defined but need to verify all are saved
- ⚠️ No TRT-specific tab endpoint yet

#### TI Sheet Structure
- ✅ Tax Investigation tab - **IMPLEMENTED**
- ✅ AT Raw Data tab - **IMPLEMENTED**
- ⚠️ WI Raw Data tabs - **PARTIAL** (single tab, not per-year tabs like "WI Raw Data 00-25, 99-90")
- ✅ Tax Projection tab - **IMPLEMENTED**
- ⚠️ Logiqs Upload tab - **NOT IMPLEMENTED** (no endpoint)

---

## 🔧 MACROS STATUS

### ✅ **Implemented**

1. **`runWITransfers` (WI to TI Transfer)**
   - ✅ Function exists: `backend/app/services/processing.py::process_wi_to_ti_transfer()`
   - ⚠️ **BUT**: Logic doesn't match macro exactly
   - **Macro Logic** (macros.gs:433-525):
     - Reads from "WI Raw Data 25" → "WI Raw Data 00" → "WI Raw Data 99" → "WI Raw Data 90"
     - Matches AK3/AK28/AK53 values to Tax Investigation column D
     - Transfers AR7:AR10, AR32:AR35, AR57:AR60 to Q:T columns
     - Overwrite mode: last-wins
   - **Current Implementation**: Simplified - just calculates totals, doesn't do the exact matching/transfer

2. **`NoAmendmentABC` / `Congrats` (Classify Unfiled Returns)**
   - ✅ Function exists: `backend/app/services/processing.py::classify_unfiled_returns()`
   - ✅ Logic matches: Checks for 1099 keywords, classifies as 1099 or W2
   - ✅ Generates service codes

### ❌ **NOT Implemented**

3. **`ProjectedBalance`**
   - ❌ Auto-fills J9:J23 with VLOOKUP to Tax Projection sheet
   - ⚠️ Calculation exists but not auto-applied to Tax Investigation tab
   - **Location**: Should be in `backend/app/routers/tabs.py::get_tax_investigation_data()`

4. **`ResoOptionsPatch`**
   - ❌ Links Logiqs Raw Data to Resolution Options section
   - ❌ Critical formulas: D184-D196 linking to 'Logiqs Raw Data' sheet
   - **Status**: Resolution Options tab exists but doesn't have these links

5. **`AURcheck`**
   - ❌ Links tax periods from Tax Investigation to AUR sheet
   - ❌ VLOOKUP filing status, filed status, account balance
   - **Status**: AUR Analysis tab exists but doesn't have these lookups

6. **`DupeCheck`**
   - ❌ Scans all WI Raw Data sheets for "duplicate(s) found" in column D
   - ❌ Reports sheet name, count, matching A-values
   - **Status**: No duplicate detection implemented

7. **`Blurb` / `Blurbs` / `UntitledMacro`**
   - ❌ Copies values from U52/U150 to J53:S57/J53:S63
   - **Status**: Not implemented (may be UI-specific)

8. **`Quick Set` (`QS1`-`QS30`)**
   - ❌ Copies values from AC87:AC116 to J87:U116
   - **Status**: Not implemented (may be UI-specific)

9. **`Mass Clear` / `MassClear2`**
   - ❌ Clears ranges H70:S70 and K50:M65
   - **Status**: Not implemented (may be UI-specific)

---

## 📊 CALCULATIONS STATUS

### ✅ **Implemented**

1. **Tax Projection Calculations**
   - ✅ Function: `calculate_tax_projection()` in `backend/app/services/calculations.py`
   - ✅ Database function: `calculate_tax_projection()` in `supabase/migrations/20250127000004_create_functions.sql`
   - ✅ Formula: `Estimated AGI = Total Income - (SE Income * 0.0765)`
   - ⚠️ **BUT**: Projected tax uses placeholder (15% flat rate) - needs actual tax brackets

2. **WI Summary Calculations**
   - ✅ Function: `calculate_wi_summary()` in `backend/app/services/calculations.py`
   - ✅ Database function: `calculate_wi_summary()` in migrations
   - ✅ Calculates: SE/Non-SE/Other income and withholding by year

3. **CSED Calculations**
   - ✅ Function: `calculate_csed()` in `backend/app/services/calculations.py`
   - ✅ Base CSED: Return Filed Date + 10 years (3652 days)
   - ✅ Tolling events: Bankruptcy, OIC, CDP, etc.
   - ✅ Stored in: `csed_tolling_events` table

4. **Disposable Income Calculations**
   - ✅ Function: `calculate_disposable_income()` in `backend/app/services/calculations.py`
   - ✅ Formula: `Monthly Income - Total Allowable Expenses`
   - ✅ Uses IRS Standards OR actual expenses (whichever is higher)
   - ⚠️ **BUT**: IRS standards are placeholders - need real values

5. **Resolution Options Calculations**
   - ✅ Function: `calculate_resolution_options()` in `backend/app/services/resolution_options.py`
   - ✅ Calculates: IA, OIC, CNC
   - ✅ Stored in: `resolution_options` table

### ⚠️ **Partially Implemented / Needs Work**

6. **Projected Balance (VLOOKUP)**
   - ⚠️ Calculation exists but not auto-applied
   - **Macro**: `=IFERROR(IF(B9>0,VLOOKUP(B9,'Tax Projection'!$A$43:$B$57,2,FALSE),"")`
   - **Status**: Should be computed in `get_tax_investigation_data()` but currently uses `projected_balance` from `tax_years` table

7. **Tax Bracket Calculations**
   - ❌ Currently uses 15% flat rate placeholder
   - **Needs**: Actual tax bracket lookup by year and filing status
   - **Source**: Should use IRS tax brackets table

8. **IRS Standards for Disposable Income**
   - ❌ Currently uses placeholder values
   - **Needs**: Real IRS National Standards and Local Standards tables
   - **Source**: IRS publishes these annually

---

## 🗂️ TABS STATUS

### ✅ **Fully Implemented**

1. **Tax Investigation** (`/api/tabs/tax-investigation/{case_id}`)
   - ✅ Displays all tax years with calculated fields
   - ✅ Shows: reason, status, levy_status, projected_balance, lien_filed, exam_aur_analysis, aur_projected
   - ✅ Includes new AT fields: owner, sourceFile, taxableIncome, taxPerReturn, accruedInterest, accruedPenalty
   - ✅ Includes WI summary data

2. **AT Raw Data** (`/api/tabs/at-raw-data/{case_id}`)
   - ✅ Displays all account activity
   - ✅ Shows: responseDate, form, period, primary, secondary, code, explanation, date, amount
   - ✅ Includes: isLevy, isGarnishment, isAur flags

3. **WI Raw Data** (`/api/tabs/wi-raw-data/{case_id}`)
   - ✅ Displays income documents grouped by form type
   - ⚠️ **BUT**: Single tab, not per-year tabs like original ("WI Raw Data 00-25, 99-90")

4. **Tax Projection** (`/api/tabs/tax-projection/{case_id}`)
   - ✅ Displays tax projections
   - ✅ Shows: taxPeriod, tpIncome, tpWithholding, spouseIncome, spouseWithholding, combinedIncome, projectedTax, projectedRefundOrOwed

5. **Levy/Garnishment** (`/api/tabs/levy-garnishment/{case_id}`)
   - ✅ Filters account activity for levy codes (668, 669, 670, 971, 972, 973)

6. **AUR Analysis** (`/api/tabs/aur-analysis/{case_id}`)
   - ✅ Filters account activity for AUR indicators

### ⚠️ **Partially Implemented**

7. **Resolution Options** (`/api/tabs/resolution-options/{case_id}`)
   - ✅ Tab exists and displays resolution options
   - ❌ Missing: `ResoOptionsPatch` macro links to "Logiqs Raw Data" sheet
   - ❌ Missing: Formulas D184-D196 that link to Logiqs data

### ❌ **NOT Implemented**

8. **Logiqs Upload Tab**
   - ❌ No endpoint exists
   - **Needs**: Tab that formats data for Logiqs TPS API upload
   - **Columns**: TI Rep, Tax Liability, Total Assigned Fees, Upsale Pricing Agent, Upsale Complete Date, Complexity Score, Assigned SO, Services

---

## 🔄 TRIGGER & EXTRACTION STATUS

### ✅ **Fully Implemented**

1. **Extraction Trigger**
   - ✅ Endpoint: `POST /api/extraction/trigger/{case_id}`
   - ✅ Accepts: `types` parameter (AT, WI, TRT, ROA, TI)
   - ✅ Background task: `run_extraction_task()`
   - ✅ Progress tracking: `extraction_progress` table with detailed messages

2. **Document Pulling**
   - ✅ Calls: `tiparser.onrender.com/analysis/at/{case_id}` and `/analysis/wi/{case_id}`
   - ✅ Returns: JSON data (not Google Sheets)
   - ✅ Parses: AT records and WI forms

3. **Data Saving**
   - ✅ `save_at_data()`: Saves AT records to `tax_years` + `account_activity`
   - ✅ `save_wi_data()`: Saves WI forms to `income_documents`
   - ✅ Maps all fields from tiparser responses

4. **Status Monitoring**
   - ✅ Endpoint: `GET /api/extraction/status/{case_id}`
   - ✅ Returns: step, progress (0-100), message, details
   - ✅ Real-time progress updates

---

## ❓ QUESTIONS FOR YOU

### 1. **WI Raw Data Tabs Structure**
   - **Question**: Do you need per-year tabs like the original ("WI Raw Data 00", "WI Raw Data 01", ..., "WI Raw Data 25", "WI Raw Data 99", ..., "WI Raw Data 90")?
   - **Current**: Single tab with all years
   - **Impact**: Affects WI to TI transfer logic (needs to match AK3/AK28/AK53 lookup pattern)

### 2. **WI to TI Transfer Implementation**
   - **Question**: Should the WI to TI transfer match the exact macro logic (AK3/AK28/AK53 → AR7:AR10/AR32:AR35/AR57:AR60 → Q:T columns)?
   - **Current**: Simplified version that just calculates totals
   - **Impact**: Need to implement the exact matching/transfer logic from macros.gs:433-525

### 3. **Tax Bracket Calculations**
   - **Question**: Do you have tax bracket tables by year and filing status, or should I implement a lookup system?
   - **Current**: Uses 15% placeholder
   - **Impact**: Projected tax calculations will be inaccurate without real brackets

### 4. **IRS Standards for Disposable Income**
   - **Question**: Do you have IRS National Standards and Local Standards tables, or should I implement a lookup system?
   - **Current**: Uses placeholder values
   - **Impact**: Disposable income calculations will be inaccurate

### 5. **Logiqs Raw Data Sheet**
   - **Question**: What is the "Logiqs Raw Data" sheet that `ResoOptionsPatch` links to? Is this data from Logiqs TPS API?
   - **Current**: Not implemented
   - **Impact**: Resolution Options tab missing critical formulas

### 6. **Projected Balance Auto-Fill**
   - **Question**: Should `projected_balance` in Tax Investigation tab be auto-calculated from Tax Projection tab (like the VLOOKUP formula)?
   - **Current**: Uses stored value from `tax_years.projected_balance`
   - **Impact**: May not match if Tax Projection is updated

### 7. **UI-Specific Macros**
   - **Question**: Are `Blurb`, `Quick Set`, and `Mass Clear` macros needed in the web app, or were they just for Google Sheets UI?
   - **Current**: Not implemented
   - **Impact**: May not be needed if UI is different

### 8. **Duplicate Detection**
   - **Question**: How important is the `DupeCheck` macro? Should it be a background process or manual trigger?
   - **Current**: Not implemented
   - **Impact**: May miss duplicate WI forms

### 9. **TRT Processing**
   - **Question**: Is TRT (Tax Return Transcript) processing a priority, or can we focus on AT/WI first?
   - **Current**: Schema exists but extraction not fully implemented
   - **Impact**: TRT data won't be available

### 10. **Calculated Columns in Database**
   - **Question**: Should calculated fields (reason, status, levy_status, projected_balance) be:
     - **Option A**: Stored in database (current approach)
     - **Option B**: Calculated on-the-fly via database functions/views
     - **Option C**: Calculated in backend and cached
   - **Current**: Mix of stored and computed
   - **Impact**: Performance vs. accuracy trade-off

---

## 🎯 PRIORITY RECOMMENDATIONS

### **High Priority** (Complete Core Functionality)
1. ✅ Fix WI to TI transfer to match macro logic exactly
2. ✅ Implement tax bracket calculations (replace placeholder)
3. ✅ Add Logiqs Upload tab endpoint
4. ✅ Implement `ResoOptionsPatch` links to Logiqs Raw Data
5. ✅ Verify all AT/WI fields are mapped (seems complete, but double-check)

### **Medium Priority** (Enhance Accuracy)
6. ⚠️ Implement IRS Standards lookup for disposable income
7. ⚠️ Add duplicate detection (`DupeCheck`)
8. ⚠️ Implement per-year WI Raw Data tabs (if needed)
9. ⚠️ Auto-calculate projected balance from Tax Projection

### **Low Priority** (Nice to Have)
10. ⚠️ Implement TRT processing
11. ⚠️ Add `AURcheck` VLOOKUP formulas
12. ⚠️ UI-specific macros (if needed)

---

## 📝 SUMMARY

**What's Working:**
- ✅ Extraction trigger and document pulling
- ✅ AT/WI data mapping and saving (all fields)
- ✅ Tax Investigation, AT Raw Data, WI Raw Data, Tax Projection tabs
- ✅ Basic calculations (tax projection, CSED, disposable income, resolution options)
- ✅ Progress tracking with detailed messages

**What Needs Work:**
- ⚠️ WI to TI transfer doesn't match macro logic exactly
- ⚠️ Tax bracket calculations use placeholder
- ⚠️ IRS Standards use placeholders
- ⚠️ Logiqs Upload tab not implemented
- ⚠️ `ResoOptionsPatch` links missing
- ⚠️ Per-year WI Raw Data tabs (if needed)

**What's Missing:**
- ❌ Duplicate detection
- ❌ AURcheck VLOOKUP formulas
- ❌ TRT processing (if priority)
- ❌ UI-specific macros (if needed)

---

**Next Steps**: Please answer the questions above so I can prioritize and implement the missing pieces!

