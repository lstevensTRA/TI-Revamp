# Complete Unified Field Inventory

**Combines**: Complete Field Inventory + Macros Field Inventory + AI Glossary Field Inventory

---

## 📋 **Table of Contents**

1. [Complete Field Inventory (Sheets)](#1-complete-field-inventory-sheets)
2. [Macros Field Inventory](#2-macros-field-inventory)
3. [AI Glossary Field Inventory](#3-ai-glossary-field-inventory)
4. [Proposed Unified Schema](#4-proposed-unified-schema)

---

## 1. **Complete Field Inventory (Sheets)**

*From `COMPLETE_FIELD_INVENTORY.md` - All fields populated into Google Sheets*

### 1.1 Logiqs Raw Data Tab (~100+ fields)
- **Employment**: B3-B7, C3-C7 (10 fields)
- **Household**: B10-B14, C10-C14 (10 fields)
- **Assets**: B18-B29, D20-D29 (22 fields)
- **Income**: B33-B47 (15 fields)
- **Expenses**: B50-B90, AK2-AK8 (30+ fields)
- **IRS Standards**: C56-C61, AL4-AL8 (8 fields)
- **Grid Tables**: Vehicles (I-P), Real Property (S-Y), Bank Accounts (AB-AD), Other Expenses

### 1.2 AT Sheets (9 columns)
- Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data

### 1.3 WI Sheets (15 columns)
- Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID, Issuer Detail, Issuer Info, Recipient ID, Recipient Detail, Recipient Info, Code, Description, Amount

### 1.4 TRT Sheets (9 columns)
- Response Date, Form Number, Tax Period Ending, Primary SSN, Spouse SSN, Type, Category, Sub Category, Data

### 1.5 TI Sheet - AT Raw Data Tab (10 columns)
- Tax Period for TI, Return Filed, Filing Status, Current Balance, Tax Period Per Transcript, Filed Date, Exemptions, Adjusted Gross Income, Taxable Income, Total Self Employment Income

### 1.6 TI Sheet - WI Raw Data Tabs (6+ columns)
- Tax Period for TI, Return Filed, Filing Status, Current Balance, SSN, Tax Period Per Transcript, + dynamic columns

### 1.7 TI Sheet - Tax Projection Tab (8 columns)
- Tax Period, TP Income, TP Withholding, Spouse Income, Spouse Withholding, Combined Income, Combined Withholding, Projected Tax

### 1.8 TI Sheet - Tax Investigation Tab
- Tax Period (D), Return Filed (E), Filing Status (F), WI Data (Q-T)

---

## 2. **Macros Field Inventory**

*From `macros.gs` - All cell references and formulas*

### 2.1 ResoOptionsPatch (Resolution Options Linking)
**Function**: `ResoOptionsPatch()` (lines 277-302)

| Cell | Formula | Source Sheet | Description |
|------|---------|--------------|-------------|
| D184 | `='Logiqs Raw Data'!C61` | Logiqs Raw Data | Employment - Taxpayer Employer |
| D185 | `='logiqs raw data'!C76` | Logiqs Raw Data | Employment - Spouse Employer |
| D186 | `=SUM('logiqs raw data'!AL7:AL8)` | Logiqs Raw Data | Monthly Income Total (TP + Spouse) |
| E186 | `=SUM('logiqs raw data'!AK7:AK8)` | Logiqs Raw Data | Monthly Expenses Total (TP + Spouse) |
| D187 | `='logiqs raw data'!AL5` | Logiqs Raw Data | Food Expense |
| E188 | `='logiqs raw data'!AL4` | Logiqs Raw Data | Public Transportation |
| D189 | `='logiqs raw data'!B79` | Logiqs Raw Data | Health Insurance |
| D190 | `='logiqs raw data'!C80` | Logiqs Raw Data | Health Out of Pocket |
| D194 | `='logiqs raw data'!B87` | Logiqs Raw Data | Court Ordered Payments |
| D195 | `='logiqs raw data'!B88` | Logiqs Raw Data | Child Care |
| D196 | `='logiqs raw data'!B90` | Logiqs Raw Data | Term Life Insurance |

### 2.2 ProjectedBalance (Tax Projection Lookup)
**Function**: `ProjectedBalance()` (lines 27-33)

| Cell Range | Formula | Description |
|------------|---------|-------------|
| J9:J23 | `=iferror(if(B9>0,vlookup(B9,'Tax Projection'!$A$43:$B$57,2,False)),"")` | VLOOKUP projected balance from Tax Projection tab |

**Source**: Tax Investigation column B (tax year) → Tax Projection tab A43:B57

### 2.3 runWITransfers (WI → TI Data Transfer)
**Function**: `runWITransfers()` (lines 433-525)

| Source | Destination | Description |
|--------|-------------|-------------|
| WI Raw Data {YY} - AK3 | Tax Investigation - Column D (lookup key) | Tax period lookup (first period) |
| WI Raw Data {YY} - AK28 | Tax Investigation - Column D (lookup key) | Tax period lookup (second period) |
| WI Raw Data {YY} - AK53 | Tax Investigation - Column D (lookup key) | Tax period lookup (third period) |
| WI Raw Data {YY} - AR7:AR10 | Tax Investigation - Q:T (row matched by AK3) | Income/withholding data block 1 |
| WI Raw Data {YY} - AR32:AR35 | Tax Investigation - Q:T (row matched by AK28) | Income/withholding data block 2 |
| WI Raw Data {YY} - AR57:AR60 | Tax Investigation - Q:T (row matched by AK53) | Income/withholding data block 3 |

**Processing Order**: WI Raw Data sheets processed in order: 25→00, then 99→90 (last-wins overwrite mode)

### 2.4 NoAmendmentABC / Congrats (Unfiled Return Classification)
**Functions**: `NoAmendmentABC()` (lines 605-771), `Congrats()` (lines 782-942)

| Output Location | Field | Description |
|----------------|-------|-------------|
| D53+ | Label | "Tax Prep 1099" or "Tax Prep W2" |
| F53+ | Count | Number of returns of that type |
| G53 | Label | "Tax Planning (General Withholdings)" |
| I53 | Value | 1 |
| G54 | Label | "Federal Resolution (ABC)" |
| I54 | Value | 1 |
| M55+ | Service Labels | COMPLIANCE, BTPLN-W2, 1040 – W2, 1040 – 1099, RESO, ABC, NOTES |
| L55+ | Service Values | 1, 1, 2, 2, Info (mapped from L_MAP) |

**Logic**:
- Scans Tax Investigation rows 9-49 for "unfiled" returns
- Checks WI Raw Data {YY} sheets for 1099 keywords (1099-K, 1099-MISC, 1099-NEC, etc.)
- First return for a year with 1099 → "Tax Prep 1099"
- All others → "Tax Prep W2"

### 2.5 Blurb / Blurbs (Blurb Copying)
**Functions**: `Blurb()` (lines 3-7), `Blurbs()` (lines 21-25), `UntitledMacro()` (lines 9-13), `UntitledMacro1()` (lines 15-19)

| Source | Destination | Description |
|--------|-------------|-------------|
| U53 | J53:S57 | Copy blurb values |
| U52 | J53:S57 | Copy blurb values |
| U150 | J53:S63 | Copy blurb values |

### 2.6 Quick Set (QS1-QS30)
**Functions**: `QS1()` through `QS30()` (lines 64-242)

| Function | Source | Destination | Description |
|----------|--------|-------------|-------------|
| QS1 | AC87 | J87:U87 | Quick set row 87 |
| QS2 | AC88 | J88:U88 | Quick set row 88 |
| ... | ... | ... | ... |
| QS30 | AC116 | J116:U116 | Quick set row 116 |

### 2.7 MassClear / RA (Range Clearing)
**Functions**: `MassClear()` (lines 244-248), `MassClear2()` (lines 250-256), `RA()` (lines 258-264)

| Function | Range Cleared | Description |
|----------|---------------|-------------|
| MassClear | H70:S70 | Clear range, copy from W70:W85 |
| MassClear2 | H70:S70, K50:M65 | Clear ranges, copy from V70:V85 |
| RA | K55:M82, J89:U116 | Clear resolution options ranges |

### 2.8 AURcheck (AUR Analysis Linking)
**Function**: `AURcheck()` (lines 304-357)

| Source | Destination | Formula | Description |
|--------|-------------|---------|-------------|
| Tax Investigation - D9:D49 | AUR - A9:A49 | `='tax investigation'!D{i}` | Link tax periods |
| AT Raw Data - A1:C50 | AUR - B9:B49 | `=iferror(VLOOKUP(A{i},'AT Raw Data'!A1:C50,3,FALSE),"")` | Filing status |
| AT Raw Data - A1:C50 | AUR - C9:C49 | `=iferror(VLOOKUP(A{i},'AT Raw Data'!A1:C50,2,FALSE),"")` | Filed/Unfiled |
| AT Raw Data - A1:G50 | AUR - D9:D49 | `=iferror(VLOOKUP(A{i},'AT Raw Data'!A1:G50,7,FALSE),"")` | Account balance |

### 2.9 DupeCheck (Duplicate Detection)
**Function**: `DupeCheck()` (lines 548-603)

| Output Location | Field | Description |
|----------------|-------|-------------|
| E2+ | Sheet Name | WI Raw Data sheet with duplicates |
| F2+ | Count | Number of duplicates found |
| G2+ | Matching A-values | Comma-separated list of matching values |
| H2+ | Hyperlink | Clickable link to first duplicate location |

**Logic**: Scans all WI Raw Data sheets (25→00, 99→90) for "duplicate(s) found" in column D, reports in columns E-H.

### 2.10 PullAll (Bulk Data Pull)
**Function**: `PullAll()` (lines 266-270)

| Source | Destination | Description |
|--------|-------------|-------------|
| AC89:AC116 | J89:U89 | Copy all quick set values in bulk |

---

## 3. **AI Glossary Field Inventory**

*From `AI Glossary.xlsx` - Business rule configuration tables*

### 3.1 WI Types Sheet
**Purpose**: Form categorization rules, line items, resolution options

| Column | Type | Description | Example Values |
|--------|------|-------------|----------------|
| Form Code | TEXT | Form identifier | W-2, 1099-NEC, 1099-K, 1099-MISC |
| Form Full Name | TEXT | Full form name | Wage and Tax Statement, Nonemployee Compensation |
| Category | TEXT | Income category | SE, Non-SE, Neither |
| Line Item for TI | TEXT | Which TI calculation uses this | Income, Withholding, Both |
| Is Self Employment | BOOLEAN | Whether form indicates SE income | true, false |
| Include in Projection | BOOLEAN | Include in tax projection calculations | true, false |
| Affects Resolution Options | BOOLEAN | Affects resolution eligibility | true, false |
| Resolution Income Asset | TEXT | How it affects resolution | Income, Asset, Both |
| Form 433 Line | TEXT | Form 433-A line reference | Line 1, Line 2, etc. |
| Income Fields | JSONB | Array of field names for income | ["Box 1", "Box 5"] |
| Withholding Fields | JSONB | Array of field names for withholding | ["Box 2", "Box 4"] |
| Threshold Amount | DECIMAL | Minimum amount threshold | 600 (for 1099-K) |
| Notes | TEXT | Additional notes | |

### 3.2 LevyGarnishment Sheet
**Purpose**: AT transaction code rules, levy indicators, collection actions

| Column | Type | Description | Example Values |
|--------|------|-------------|----------------|
| Code | TEXT | Transaction code | 150, 290, 610, 670, 971, 972 |
| Description | TEXT | Code description | Return filed, Payment received, Notice of levy |
| Transaction Type | TEXT | Category of transaction | return_filed, payment, levy, lien, oic_pending |
| Is Levy Indicator | BOOLEAN | Indicates levy action | true, false |
| Is Lien Indicator | BOOLEAN | Indicates lien action | true, false |
| Affects Balance | BOOLEAN | Changes account balance | true, false |
| Indicates Collection Action | BOOLEAN | Indicates active collection | true, false |
| CSED Toll Days | INTEGER | Additional days to add to CSED | 0, 30, 180 |
| Starts CSED | BOOLEAN | Code 150 starts the 10-year clock | true (for 150), false |
| Good Code | TEXT | Code that resolves this | 610 (payment) |
| Bad Code | TEXT | Code that worsens this | 290 (additional tax) |
| File Status Rules | JSONB | Rules for determining filed status | {"filed_if_text_contains": ["RETURN FILED"], "not_filed_if_text_contains": ["NO RETURN FILED"]} |

### 3.3 CSEDs Sheet
**Purpose**: CSED calculation rules, tolling events, start/end codes

| Column | Type | Description | Example Values |
|--------|------|-------------|----------------|
| Event Category | TEXT | Type of tolling event | base_csed, bankruptcy, oic_pending, penalty |
| Start Code | TEXT | Transaction code that starts event | 150, 520, 480 |
| Start Description | TEXT | Description of start event | Return filed, Bankruptcy filed |
| End Code | TEXT | Transaction code that ends event | 521, 482, NULL |
| End Description | TEXT | Description of end event | Bankruptcy released, OIC accepted |
| Standard Days | INTEGER | Base days (3652 = 10 years) | 3652, 0 |
| Additional Toll Days | INTEGER | Extra days to add | 0, 30, 180 |

### 3.4 Column G Status Sheet
**Purpose**: Status code definitions, next actions

| Column | Type | Description | Example Values |
|--------|------|-------------|----------------|
| Status Code | TEXT | Status identifier | NEW, PROCESSING, READY, REVIEW, PENDING, COMPLETE, ON_HOLD, CLOSED |
| Description | TEXT | Status description | New case - not yet processed |
| Next Actions | JSONB | Array of suggested next actions | ["Extract documents", "Review case details"] |

---

## 4. **Proposed Unified Schema**

*Complete database schema covering all fields from all three sources*

### 4.1 Core Data Tables

#### `cases`
- `id` (UUID, PK)
- `case_id` (TEXT, UNIQUE) - External case ID
- `client_name` (TEXT)
- `spouse_name` (TEXT)
- `status` (TEXT) - References `status_definitions`
- `created_at`, `updated_at`

#### `tax_years`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `tax_year` (TEXT) - Normalized format (YYYY / YYYY TP / YYYY S)
- `return_filed` (TEXT) - "Filed" or "Unfiled"
- `filing_status` (TEXT)
- `current_balance` (DECIMAL)
- `calculated_account_balance` (DECIMAL)
- `filed_date` (DATE)
- `exemptions` (INTEGER)
- `adjusted_gross_income` (DECIMAL)
- `taxable_income` (DECIMAL)
- `total_self_employment_income` (DECIMAL)
- `projected_balance` (DECIMAL) - From Tax Projection lookup
- `csed_date` (DATE) - Calculated CSED
- `created_at`, `updated_at`

#### `account_activity` (AT Transactions)
- `id` (UUID, PK)
- `tax_year_id` (UUID, FK → tax_years)
- `response_date` (DATE)
- `form_number` (TEXT)
- `tax_period` (TEXT)
- `primary_ssn` (TEXT)
- `secondary_ssn` (TEXT)
- `code` (TEXT) - References `at_transaction_rules`
- `explanation` (TEXT)
- `activity_date` (DATE)
- `amount` (DECIMAL)
- `created_at`, `updated_at`

#### `income_documents` (WI Forms)
- `id` (UUID, PK)
- `tax_year_id` (UUID, FK → tax_years)
- `period` (TEXT)
- `request_id` (TEXT)
- `request_date` (DATE)
- `response_date` (DATE)
- `tracking_number` (TEXT)
- `form_type` (TEXT) - References `wi_type_rules`
- `issuer_id` (TEXT)
- `issuer_detail` (TEXT)
- `issuer_info` (TEXT)
- `recipient_id` (TEXT)
- `recipient_detail` (TEXT)
- `recipient_info` (TEXT)
- `code` (TEXT)
- `description` (TEXT)
- `amount` (DECIMAL)
- `document_type` (TEXT) - W-2, 1099-NEC, etc.
- `gross_amount` (DECIMAL)
- `federal_withholding` (DECIMAL)
- `category` (TEXT) - SE, Non-SE, Neither (from `wi_type_rules`)
- `is_self_employment` (BOOLEAN)
- `include_in_projection` (BOOLEAN)
- `created_at`, `updated_at`

#### `trt_records` (TRT Data)
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `tax_year_id` (UUID, FK → tax_years)
- `response_date` (DATE)
- `form_number` (TEXT)
- `tax_period_ending` (DATE)
- `primary_ssn` (TEXT)
- `spouse_ssn` (TEXT)
- `type` (TEXT) - General, Form, Schedule
- `category` (TEXT)
- `sub_category` (TEXT)
- `data` (TEXT)
- `numeric_value` (DECIMAL)
- `created_at`, `updated_at`

#### `logiqs_raw_data` (Logiqs Interview Data)
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases, UNIQUE)
- **Employment Fields**: `b3`-`b7`, `c3`-`c7` (10 fields)
- **Household Fields**: `b10`-`b14`, `c10`-`c14` (10 fields)
- **Assets Fields**: `b18`-`b29`, `d20`-`d29` (22 fields)
- **Income Fields**: `b33`-`b47` (15 fields)
- **Expenses Fields**: `b50`-`b90`, `ak2`-`ak8` (30+ fields)
- **IRS Standards**: `c56`-`c61_irs`, `al4`-`al8` (8 fields)
- **Structured JSONB**: `employment`, `household`, `assets`, `income`, `expenses`, `irs_standards`
- **Original Formula Cells**: `c61`, `c76`, `c80`, `al4`, `al5`, `al7`, `al8`, `ak7`, `ak8`, `b79`, `b87`, `b88`, `b90`
- `raw_response` (JSONB) - Full interview response
- `created_at`, `updated_at`

#### `logiqs_raw_data_vehicles` (Vehicles Grid)
- `id` (UUID, PK)
- `logiqs_raw_data_id` (UUID, FK → logiqs_raw_data)
- `year` (TEXT)
- `make` (TEXT)
- `model` (TEXT)
- `current_value` (DECIMAL)
- `mileage` (TEXT)
- `monthly_payment` (DECIMAL)
- `loan_balance` (DECIMAL)
- `final_payment_date` (DATE)
- `created_at`, `updated_at`

#### `logiqs_raw_data_real_property` (Real Property Grid)
- `id` (UUID, PK)
- `logiqs_raw_data_id` (UUID, FK → logiqs_raw_data)
- `property_address` (TEXT)
- `current_value` (DECIMAL)
- `purchased_date` (DATE)
- `purchased_price` (DECIMAL)
- `monthly_payment` (DECIMAL)
- `loan_balance` (DECIMAL)
- `final_payment_date` (DATE)
- `created_at`, `updated_at`

#### `logiqs_raw_data_bank_accounts` (Bank Accounts Grid)
- `id` (UUID, PK)
- `logiqs_raw_data_id` (UUID, FK → logiqs_raw_data)
- `type` (TEXT)
- `full_name` (TEXT)
- `balance` (DECIMAL)
- `created_at`, `updated_at`

#### `logiqs_raw_data_other_expenses` (Other Expenses Grid)
- `id` (UUID, PK)
- `logiqs_raw_data_id` (UUID, FK → logiqs_raw_data)
- `name` (TEXT)
- `amount` (DECIMAL)
- `created_at`, `updated_at`

#### `tax_projections`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `tax_period` (TEXT)
- `tp_income` (DECIMAL)
- `tp_withholding` (DECIMAL)
- `spouse_income` (DECIMAL)
- `spouse_withholding` (DECIMAL)
- `combined_income` (DECIMAL)
- `combined_withholding` (DECIMAL)
- `projected_tax` (DECIMAL)
- `created_at`, `updated_at`

#### `wi_transfer_data` (WI → TI Transfer Data)
- `id` (UUID, PK)
- `tax_year_id` (UUID, FK → tax_years)
- `source_sheet` (TEXT) - WI Raw Data {YY} sheet name
- `lookup_key` (TEXT) - AK3, AK28, or AK53 value
- `q_value` (DECIMAL) - From AR7, AR32, or AR57
- `r_value` (DECIMAL) - From AR8, AR33, or AR58
- `s_value` (DECIMAL) - From AR9, AR34, or AR59
- `t_value` (DECIMAL) - From AR10, AR35, or AR60
- `transfer_order` (INTEGER) - Processing order (last-wins)
- `created_at`, `updated_at`

#### `resolution_options`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases, UNIQUE)
- `total_tax_liability` (DECIMAL)
- `disposable_income_monthly` (DECIMAL) - From D186 (AL7+AL8)
- `asset_equity` (DECIMAL)
- `filing_status` (TEXT)
- `months_remaining_csed` (INTEGER)
- **ResoOptionsPatch Fields**:
  - `d184` (TEXT) - Taxpayer Employer (C61)
  - `d185` (TEXT) - Spouse Employer (C76)
  - `d186` (DECIMAL) - Monthly Income Total (AL7+AL8)
  - `e186` (DECIMAL) - Monthly Expenses Total (AK7+AK8)
  - `d187` (DECIMAL) - Food Expense (AL5)
  - `e188` (DECIMAL) - Public Transportation (AL4)
  - `d189` (DECIMAL) - Health Insurance (B79)
  - `d190` (DECIMAL) - Health Out of Pocket (C80)
  - `d194` (DECIMAL) - Court Ordered Payments (B87)
  - `d195` (DECIMAL) - Child Care (B88)
  - `d196` (DECIMAL) - Term Life Insurance (B90)
- **IA (Installment Agreement)**:
  - `ia_eligible` (BOOLEAN)
  - `ia_monthly_payment` (DECIMAL)
  - `ia_term_months` (INTEGER)
- **OIC (Offer in Compromise)**:
  - `oic_eligible` (BOOLEAN)
  - `oic_offer_amount` (DECIMAL)
  - `oic_rcp` (DECIMAL)
  - `oic_future_income_potential` (DECIMAL)
  - `oic_savings` (DECIMAL)
- **CNC (Currently Not Collectible)**:
  - `cnc_eligible` (BOOLEAN)
  - `cnc_reason` (TEXT)
- `calculated_at`, `created_at`, `updated_at`

#### `unfiled_return_classification`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `tax_year_id` (UUID, FK → tax_years)
- `classification` (TEXT) - "Tax Prep 1099" or "Tax Prep W2"
- `has_1099_keywords` (BOOLEAN)
- `is_first_for_year` (BOOLEAN)
- `service_labels` (JSONB) - Array of service labels (COMPLIANCE, 1040 – W2, etc.)
- `service_values` (JSONB) - Array of service values (1, 2, Info)
- `created_at`, `updated_at`

#### `blurbs`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `source_cell` (TEXT) - U52, U53, or U150
- `destination_range` (TEXT) - J53:S57 or J53:S63
- `content` (TEXT)
- `created_at`, `updated_at`

#### `quick_set_values`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `row_number` (INTEGER) - 87-116
- `source_cell` (TEXT) - AC87-AC116
- `destination_range` (TEXT) - J87:U87 through J116:U116
- `values` (JSONB) - Array of values for columns J-U
- `created_at`, `updated_at`

#### `aur_analysis`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `tax_year_id` (UUID, FK → tax_years)
- `tax_period` (TEXT) - From Tax Investigation D9:D49
- `filing_status` (TEXT) - VLOOKUP from AT Raw Data
- `return_filed` (TEXT) - VLOOKUP from AT Raw Data
- `account_balance` (DECIMAL) - VLOOKUP from AT Raw Data
- `is_bold` (BOOLEAN) - For hide/show logic
- `created_at`, `updated_at`

#### `duplicate_detections`
- `id` (UUID, PK)
- `case_id` (UUID, FK → cases)
- `sheet_name` (TEXT) - WI Raw Data {YY}
- `duplicate_count` (INTEGER)
- `matching_values` (TEXT[]) - Array of matching A-values
- `first_location` (TEXT) - Cell reference (e.g., "D5")
- `created_at`, `updated_at`

### 4.2 Business Rule Configuration Tables

#### `wi_type_rules` (From AI Glossary - WI Types Sheet)
- `id` (UUID, PK)
- `form_code` (TEXT, UNIQUE) - W-2, 1099-NEC, etc.
- `form_full_name` (TEXT)
- `category` (TEXT) - SE, Non-SE, Neither
- `line_item_for_ti` (TEXT)
- `is_self_employment` (BOOLEAN)
- `include_in_projection` (BOOLEAN)
- `affects_resolution_options` (BOOLEAN)
- `resolution_income_asset` (TEXT)
- `form_433_line` (TEXT)
- `income_fields` (JSONB) - Array of field names
- `withholding_fields` (JSONB) - Array of field names
- `threshold_amount` (DECIMAL)
- `notes` (TEXT)
- `created_at`, `updated_at`

#### `at_transaction_rules` (From AI Glossary - LevyGarnishment Sheet)
- `id` (UUID, PK)
- `code` (TEXT, UNIQUE) - 150, 290, 610, etc.
- `description` (TEXT)
- `transaction_type` (TEXT) - return_filed, payment, levy, lien, etc.
- `is_levy_indicator` (BOOLEAN)
- `is_lien_indicator` (BOOLEAN)
- `affects_balance` (BOOLEAN)
- `indicates_collection_action` (BOOLEAN)
- `csed_toll_days` (INTEGER)
- `starts_csed` (BOOLEAN)
- `good_code` (TEXT)
- `bad_code` (TEXT)
- `file_status_rules` (JSONB)
- `created_at`, `updated_at`

#### `csed_calculation_rules` (From AI Glossary - CSEDs Sheet)
- `id` (UUID, PK)
- `event_category` (TEXT) - base_csed, bankruptcy, oic_pending, etc.
- `start_code` (TEXT)
- `start_description` (TEXT)
- `end_code` (TEXT, NULLABLE)
- `end_description` (TEXT, NULLABLE)
- `standard_days` (INTEGER) - 3652 for 10 years
- `additional_toll_days` (INTEGER)
- `created_at`, `updated_at`

#### `status_definitions` (From AI Glossary - Column G Status Sheet)
- `id` (UUID, PK)
- `status_code` (TEXT, UNIQUE) - NEW, PROCESSING, READY, etc.
- `description` (TEXT)
- `next_actions` (JSONB) - Array of suggested actions
- `created_at`, `updated_at`

### 4.3 Indexes

```sql
-- Core indexes
CREATE INDEX idx_tax_years_case_id ON tax_years(case_id);
CREATE INDEX idx_tax_years_tax_year ON tax_years(tax_year);
CREATE INDEX idx_account_activity_tax_year_id ON account_activity(tax_year_id);
CREATE INDEX idx_account_activity_code ON account_activity(code);
CREATE INDEX idx_income_documents_tax_year_id ON income_documents(tax_year_id);
CREATE INDEX idx_income_documents_form_type ON income_documents(form_type);
CREATE INDEX idx_trt_records_case_id ON trt_records(case_id);
CREATE INDEX idx_trt_records_tax_year_id ON trt_records(tax_year_id);
CREATE INDEX idx_wi_transfer_data_tax_year_id ON wi_transfer_data(tax_year_id);
CREATE INDEX idx_wi_transfer_data_lookup_key ON wi_transfer_data(lookup_key);

-- Business rule indexes
CREATE INDEX idx_wi_type_rules_form_code ON wi_type_rules(form_code);
CREATE INDEX idx_at_transaction_rules_code ON at_transaction_rules(code);
CREATE INDEX idx_csed_calculation_rules_start_code ON csed_calculation_rules(start_code);
```

### 4.4 Database Functions

```sql
-- Calculate CSED with tolling
CREATE FUNCTION calculate_csed(p_tax_year_id UUID) RETURNS DATE;

-- Categorize income document using WI type rules
CREATE FUNCTION categorize_income_document(p_form_type TEXT) RETURNS TABLE(...);

-- Process IRS transaction using AT transaction rules
CREATE FUNCTION process_irs_transaction(p_code TEXT) RETURNS TABLE(...);

-- Calculate tax projection
CREATE FUNCTION calculate_tax_projection(p_case_id UUID) RETURNS TABLE(...);
```

---

## 📊 **Summary Statistics**

- **Total Tables**: 25+
- **Total Fields**: 500+
- **Business Rule Tables**: 4 (WI Types, AT Codes, CSED Rules, Status Definitions)
- **Grid Tables**: 4 (Vehicles, Real Property, Bank Accounts, Other Expenses)
- **Macro-Derived Tables**: 6 (WI Transfer, Resolution Options, Unfiled Classification, Blurbs, Quick Set, AUR Analysis, Duplicate Detection)

---

**Last Updated**: 2025-01-27  
**Sources**:
- `COMPLETE_FIELD_INVENTORY.md`
- `tax-sheet-extraction/macros.gs`
- `tax-sheet-extraction/AI Glossary.xlsx` (documented structure)

