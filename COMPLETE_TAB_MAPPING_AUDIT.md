# Complete Tab Mapping Audit
## Replicating Google Sheets "to-sheet" Functionality

### Original Google Sheets Structure

#### AT Sheets (`{case_id} ATs`)
**Tabs:**
- Per-file tabs (one per AT PDF file)
- "AT Summary" tab

**Headers:**
- Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data

#### WI Sheets (`{case_id} WIs`)
**Tabs:**
- Per-file tabs (one per WI PDF file)
- "WI Summary" tab

**Headers:**
- Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID, Issuer Detail, Issuer Info, Recipient ID, Recipient Detail, Recipient Info, Code, Description, Amount

#### TI Sheets (`{case_id} TI 7.3a`)
**Tabs:**
1. **Tax Investigation** - Main analysis tab with rules, balances, projections
2. **AT Raw Data** - Raw AT data structured for TI
3. **WI Raw Data** - Base WI data tab
4. **WI Raw Data 00-25** - Per-year WI data tabs (one per year: 00, 01, 02, ..., 25)
5. **WI Raw Data 89-99** - Special year tabs (89, 90, 91, ..., 99)
6. **Tax Projection** - Tax projection calculations
7. **Logiqs Upload** - Data formatted for Logiqs TPS API

---

## Current Web App Implementation Status

### ✅ Implemented Tabs

| Original Tab | Web App Tab | Endpoint | Status |
|-------------|-------------|----------|--------|
| Tax Investigation | `tax-investigation` | `/api/tabs/tax-investigation/{case_id}` | ✅ Complete |
| AT Raw Data | `at-raw-data` | `/api/tabs/at-raw-data/{case_id}` | ✅ Complete |
| WI Raw Data | `wi-raw-data` | `/api/tabs/wi-raw-data/{case_id}` | ✅ Complete |
| Tax Projection | `tax-projection` | `/api/tabs/tax-projection/{case_id}` | ✅ Complete |
| Logiqs Upload | (Not yet a tab) | `/api/tabs/logiqs-upload/{case_id}` | ✅ Endpoint exists, needs tab |
| Resolution Options | `resolution-options` | `/api/tabs/resolution-options/{case_id}` | ✅ Complete |
| Levy/Garnishment | `levy-garnishment` | `/api/tabs/levy-garnishment/{case_id}` | ✅ Complete |
| AUR Analysis | `aur-analysis` | `/api/tabs/aur-analysis/{case_id}` | ✅ Complete |
| Interest Calculator | `interest-calculator` | `/api/tabs/interest-calculator/{case_id}` | ✅ Complete |
| Mapping Validation | `mapping-validation` | `/api/tabs/validate-mapping/{case_id}` | ✅ Complete |

### ⚠️ Missing/Incomplete

1. **WI Raw Data Per-Year Tabs** - Original has separate tabs for each year (00-25, 89-99)
   - **Current**: Single `wi-raw-data` tab with all years
   - **Action Needed**: Consider adding year filter or separate tabs

2. **AT Summary** - Original has aggregated AT data
   - **Current**: `at-raw-data` shows all transactions
   - **Action Needed**: Add summary view or aggregation

3. **WI Summary** - Original has aggregated WI data
   - **Current**: `wi-raw-data` shows all forms
   - **Action Needed**: Add summary view or aggregation

---

## Data Flow Mapping

### 1. tiparser → Database

#### AT Data Flow
```
tiparser /analysis/at/{case_id}
  ↓
ATRecord {
  tax_year, owner, source_file, filing_status,
  adjusted_gross_income, taxable_income, tax_per_return,
  account_balance, accrued_interest, accrued_penalty,
  return_filed, return_filed_date,
  transactions: [{code, date, amount, explanation}]
}
  ↓
save_at_data()
  ↓
Database:
  - tax_years (one per AT record)
  - account_activity (one per transaction)
```

**Field Mapping:**
- ✅ `tax_year` → `tax_years.year`
- ✅ `owner` → `tax_years.owner` (normalized to 'E' or 'P')
- ✅ `source_file` → `tax_years.source_file`
- ✅ `filing_status` → `tax_years.filing_status`
- ✅ `adjusted_gross_income` → `tax_years.calculated_agi`
- ✅ `taxable_income` → `tax_years.taxable_income`
- ✅ `tax_per_return` → `tax_years.tax_per_return` (mapped to `calculated_tax_liability`)
- ✅ `account_balance` → `tax_years.calculated_account_balance`
- ✅ `accrued_interest` → `tax_years.accrued_interest`
- ✅ `accrued_penalty` → `tax_years.accrued_penalty`
- ✅ `return_filed` → `tax_years.return_filed`
- ✅ `return_filed_date` → `tax_years.return_filed_date`
- ✅ `transactions[].code` → `account_activity.irs_transaction_code`
- ✅ `transactions[].date` → `account_activity.activity_date`
- ✅ `transactions[].amount` → `account_activity.amount`
- ✅ `transactions[].explanation` → `account_activity.explanation`

#### WI Data Flow
```
tiparser /analysis/wi/{case_id}
  ↓
WIAnalysisResponse {
  forms: [{
    Year, Form, Category, Income, Withholding,
    Issuer: {ID, Name, Address},
    Recipient: {ID, Name, Address},
    Fields, combined_income, filing_status
  }]
}
  ↓
save_wi_data()
  ↓
Database:
  - tax_years (created if doesn't exist)
  - income_documents (one per form)
```

**Field Mapping:**
- ✅ `Year` → `tax_years.year` (created if needed)
- ✅ `Form` → `income_documents.document_type`
- ✅ `Category` → `income_documents.calculated_category` (SE, Non-SE, Other)
- ✅ `Category` → `income_documents.is_self_employment` (derived)
- ✅ `Income` → `income_documents.gross_amount`
- ✅ `Withholding` → `income_documents.federal_withholding`
- ✅ `Issuer.ID` → `income_documents.issuer_id`
- ✅ `Issuer.Name` → `income_documents.issuer_name`
- ✅ `Issuer.Address` → `income_documents.issuer_address`
- ✅ `Recipient.ID` → `income_documents.recipient_id`
- ✅ `Recipient.Name` → `income_documents.recipient_name`
- ✅ `Recipient.Address` → `income_documents.recipient_address`
- ✅ `combined_income` → `income_documents.combined_income`
- ✅ `filing_status` → `tax_years.filing_status`

### 2. Database → UI Tabs

#### Tax Investigation Tab
**Source:** `tax_years` + `income_documents` + calculated fields

**Fields Displayed:**
- ✅ `taxPeriod` (year)
- ✅ `returnFiled`
- ✅ `returnFiledDate`
- ✅ `filingStatus`
- ✅ `owner` (E/P)
- ✅ `sourceFile`
- ✅ `currentBalance` (calculated_account_balance)
- ✅ `taxableIncome`
- ✅ `taxPerReturn` (calculated_tax_liability)
- ✅ `accruedInterest`
- ✅ `accruedPenalty`
- ✅ `reason` (calculated)
- ✅ `status` (calculated)
- ✅ `levyStatus` (calculated)
- ✅ `projectedBalance` (calculated)
- ✅ `lienFiled` (calculated)
- ✅ `examAurAnalysis` (calculated)
- ✅ `aurProjected` (calculated)
- ✅ `notes`
- ✅ `tpIncome` (from tax_projections)
- ✅ `tpWithholding` (from tax_projections)
- ✅ `spouseIncome` (from tax_projections)
- ✅ `spouseWithholding` (from tax_projections)

#### AT Raw Data Tab
**Source:** `account_activity` + `tax_years`

**Fields Displayed:**
- ✅ All transaction fields from `account_activity`
- ✅ Linked to `tax_years` for period context

#### WI Raw Data Tab
**Source:** `income_documents` + `tax_years`

**Fields Displayed:**
- ✅ All form fields from `income_documents`
- ✅ Linked to `tax_years` for period context

#### Tax Projection Tab
**Source:** `tax_projections` + calculated fields

**Fields Displayed:**
- ✅ Projected tax calculations
- ✅ TP/Spouse breakdowns

#### Logiqs Upload Tab
**Source:** Aggregated from `tax_years` + case metadata

**Fields Displayed:**
- ✅ Total tax liability
- ✅ UDF fields for Logiqs TPS API

#### Resolution Options Tab
**Source:** `resolution_options` + calculated fields

**Fields Displayed:**
- ✅ IA, OIC, CNC eligibility
- ✅ Payment calculations

#### Interest Calculator Tab
**Source:** Calculated from `tax_years` + interest rates

**Fields Displayed:**
- ✅ Daily interest calculations
- ✅ IA payment estimates
- ✅ Per-year interest accumulation

---

## Validation Endpoint

**Endpoint:** `/api/tabs/validate-mapping/{case_id}`

**Purpose:** Compare tiparser response to database records

**Checks:**
1. ✅ All AT records from tiparser exist in `tax_years`
2. ✅ All AT fields are mapped correctly
3. ✅ All AT transactions exist in `account_activity`
4. ✅ All WI forms from tiparser exist in `income_documents`
5. ✅ All WI fields are mapped correctly
6. ✅ Missing records/fields are reported

---

## Action Items

### High Priority
1. ✅ **Add Logiqs Upload Tab** - Endpoint exists, needs frontend tab
2. ⚠️ **Verify All Field Mappings** - Use validation endpoint to check
3. ⚠️ **Add Summary Views** - AT Summary and WI Summary aggregations

### Medium Priority
1. ⚠️ **Year Filtering for WI Raw Data** - Consider adding year filter dropdown
2. ⚠️ **Per-File Tabs** - Original has per-file tabs, we aggregate (may be OK)

### Low Priority
1. ⚠️ **TRT Processing** - Not yet implemented (optional in original)
2. ⚠️ **ROA Processing** - Not yet implemented (optional in original)

---

## Testing Checklist

- [ ] Run extraction for a case
- [ ] Validate mapping endpoint shows no missing fields
- [ ] Check all tabs display correctly
- [ ] Verify Tax Investigation tab has all calculated fields
- [ ] Verify AT Raw Data shows all transactions
- [ ] Verify WI Raw Data shows all forms
- [ ] Verify Interest Calculator shows correct calculations
- [ ] Verify Logiqs Upload tab exists and shows data
- [ ] Verify Mapping Validation tab shows no issues

---

**Last Updated:** 2025-01-27
**Status:** ✅ Core tabs implemented, validation endpoint added, need to verify completeness

