# Complete Supabase Schema Documentation

## Overview

This document describes the complete Supabase schema created from `data-structures.md`. All tables, fields, and relationships are based on the exact structures documented in that file.

**Source**: `tax-sheet-extraction/data-models/schemas/data-structures.md`

---

## Tables Created from data-structures.md

### 1. **sheet_data** - From SheetData dataclass (data-structures.md line 10-31)

**Purpose**: Represents data from "Logiqs Upload" tab in TI sheets.

**Source Structure**: `@dataclass SheetData` from `backend/app/utils/logiqs_fill.py:32`

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `ti_rep` - TEXT (Optional[str] from line 21)
- `tax_liability` - TEXT (Optional[str] from line 22)
- `total_assigned_fees` - TEXT (Optional[str] from line 23)
- `upsale_pricing_agent_name` - TEXT (Optional[str] from line 24)
- `upsale_complete_date` - TEXT (Optional[str] from line 25)
- `complexity_score` - TEXT (Optional[str] from line 26)
- `assigned_so_name` - TEXT (Optional[str] from line 27)
- `so2_name` - TEXT (Optional[str] from line 28)
- `has_tasks` - BOOLEAN DEFAULT FALSE (bool from line 30)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

**Related Tables**:
- `sheet_data_services` - Stores `services_rows` (List[Tuple[str, str, bool]] from line 29)

---

### 2. **sheet_data_services** - From SheetData.services_rows (data-structures.md line 29)

**Purpose**: Stores services rows from SheetData.

**Source**: `services_rows: List[Tuple[str, str, bool]]` from line 29

**Fields**:
- `id` - UUID PRIMARY KEY
- `sheet_data_id` - UUID REFERENCES sheet_data(id)
- `left_value` - TEXT (first element of tuple)
- `right_value` - TEXT (second element of tuple)
- `selected` - BOOLEAN (third element of tuple)

**Relationship**: Many-to-one with `sheet_data`

---

### 3. **at_records** - From AT Record structure (data-structures.md line 107-126)

**Purpose**: Stores Account Transcript records.

**Source Structure**: AT Record dict from line 112-125

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `tax_year` - TEXT (str from line 114)
- `owner` - TEXT CHECK (owner IN ('E', 'P')) (line 115: "E" or "P")
- `source_file` - TEXT (str from line 116)
- `filing_status` - TEXT (str from line 117)
- `adjusted_gross_income` - DECIMAL(15, 2) (float from line 118)
- `taxable_income` - DECIMAL(15, 2) (float from line 119)
- `tax_per_return` - DECIMAL(15, 2) (float from line 120)
- `account_balance` - DECIMAL(15, 2) (float from line 121)
- `accrued_interest` - DECIMAL(15, 2) (float from line 122)
- `accrued_penalty` - DECIMAL(15, 2) (float from line 123)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

**Related Tables**:
- `at_transactions` - Stores `transactions` (List[Dict] from line 124)

---

### 4. **at_transactions** - From AT Record.transactions (data-structures.md line 124)

**Purpose**: Stores AT transactions (separate table because it's a list).

**Source**: `transactions: List[Dict]` from line 124

**Fields**:
- `id` - UUID PRIMARY KEY
- `at_record_id` - UUID REFERENCES at_records(id)
- `code` - TEXT (Code from transaction dict)
- `explanation` - TEXT (Explanation from transaction dict)
- `date` - TEXT (Date from transaction dict)
- `data` - TEXT (Data/amount from transaction dict)

**Relationship**: Many-to-one with `at_records`

---

### 5. **wi_forms** - From WI Form structure (data-structures.md line 130-156)

**Purpose**: Stores Wage & Income forms.

**Source Structure**: WI Form dict from line 135-155

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `year` - TEXT ("Year": str from line 137)
- `form_type` - TEXT ("Form": str from line 138)
- `category` - TEXT ("Category": str from line 139)
- `issuer_id` - TEXT (flattened from "Issuer.ID" line 141)
- `issuer_name` - TEXT (flattened from "Issuer.Name" line 142)
- `issuer_address` - TEXT (flattened from "Issuer.Address" line 143)
- `recipient_id` - TEXT (flattened from "Recipient.ID" line 146)
- `recipient_name` - TEXT (flattened from "Recipient.Name" line 147)
- `recipient_address` - TEXT (flattened from "Recipient.Address" line 148)
- `fields` - JSONB ("Fields": Dict[str, Any] from line 150)
- `income` - DECIMAL(15, 2) ("Income": float from line 151)
- `withholding` - DECIMAL(15, 2) ("Withholding": float from line 152)
- `filing_status` - TEXT ("filing_status": str from line 153)
- `combined_income` - DECIMAL(15, 2) ("combined_income": float from line 154)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

**Note**: Nested `Issuer` and `Recipient` objects are flattened into separate columns.

---

### 6. **trt_records** - From TRT Record structure (data-structures.md line 160-177)

**Purpose**: Stores Tax Return Transcript records.

**Source Structure**: TRT Record dict from line 165-176

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `response_date` - TEXT ("Response Date": str from line 167)
- `form_number` - TEXT ("Form Number": str from line 168)
- `tax_period_ending` - TEXT ("Tax Period Ending": str from line 169)
- `primary_ssn` - TEXT ("Primary SSN": str from line 170)
- `spouse_ssn` - TEXT ("Spouse SSN": str from line 171)
- `type` - TEXT ("Type": str from line 172)
- `category` - TEXT ("Category": str from line 173)
- `sub_category` - TEXT ("Sub Category": str from line 174)
- `data` - TEXT ("Data": str from line 175)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

---

### 7. **tax_projection_rows** - From Tax Projection Row structure (data-structures.md line 181-197)

**Purpose**: Stores tax projection calculations.

**Source Structure**: Tax Projection Row dict from line 187-196

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `tax_period` - TEXT ("Tax Period": str from line 188)
- `tp_income` - DECIMAL(15, 2) ("TP Income": float from line 189)
- `tp_withholding` - DECIMAL(15, 2) ("TP Withholding": float from line 190)
- `spouse_income` - DECIMAL(15, 2) ("Spouse Income": float from line 191)
- `spouse_withholding` - DECIMAL(15, 2) ("Spouse Withholding": float from line 192)
- `combined_income` - DECIMAL(15, 2) ("Combined Income": float from line 193)
- `combined_withholding` - DECIMAL(15, 2) ("Combined Withholding": float from line 194)
- `projected_tax` - DECIMAL(15, 2) ("Projected Tax": float from line 195)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

---

### 8. **wi_analysis_summary** - From WIAnalysisResponse (data-structures.md line 37-63)

**Purpose**: Stores WI analysis summary data.

**Source Structure**: WIAnalysisResponse from line 42-63

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - TEXT NOT NULL
- `total_years` - INTEGER (from summary.total_years line 47)
- `total_forms` - INTEGER (from summary.total_forms line 48)
- `years_analyzed` - TEXT[] (from years_analyzed line 45)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

**Related Tables**:
- `wi_year_summary` - Stores `summary.by_year` data (line 49-59)

---

### 9. **wi_year_summary** - From WIAnalysisResponse.summary.by_year (data-structures.md line 49-59)

**Purpose**: Stores year-by-year WI summary data.

**Source Structure**: `summary.by_year` dict from line 49-59

**Fields**:
- `id` - UUID PRIMARY KEY
- `wi_analysis_id` - UUID REFERENCES wi_analysis_summary(id)
- `year` - TEXT NOT NULL
- `total_income` - DECIMAL(15, 2) (from by_year[year].total_income line 51)
- `estimated_agi` - DECIMAL(15, 2) (from by_year[year].estimated_agi line 52)
- `number_of_forms` - INTEGER (from by_year[year].number_of_forms line 53)
- `se_income` - DECIMAL(15, 2) (from by_year[year].se_income line 54)
- `se_withholding` - DECIMAL(15, 2) (from by_year[year].se_withholding line 55)
- `nonse_income` - DECIMAL(15, 2) (from by_year[year].nonse_income line 56)
- `nonse_withholding` - DECIMAL(15, 2) (from by_year[year].nonse_withholding line 57)
- `created_at` - TIMESTAMP WITH TIME ZONE

**Relationship**: Many-to-one with `wi_analysis_summary`
**Unique Constraint**: (wi_analysis_id, year)

---

### 10. **logiqs_updatecase** - From UpdateCase Payload (data-structures.md line 203-224)

**Purpose**: Stores Logiqs UpdateCase API payload data.

**Source Structure**: UpdateCase Payload from line 206-224

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - INTEGER ("CaseID": int from line 208)
- `service_id` - INTEGER ("ServiceID": int from line 209)
- `service_id1` through `service_id6` - INTEGER (optional, from line 210-212)
- `udf13` - TEXT ("udf13": str - TI Rep from line 215)
- `udf28` - TEXT ("udf28": str - Upsale Complete Date from line 216)
- `udf29` - TEXT ("udf29": str - Tax Liability from line 217)
- `udf53` - INTEGER ("udf53": int - Assigned SO from line 218)
- `udf73` - INTEGER ("udf73": int - Upsale Pricing Agent from line 219)
- `udf91` - INTEGER ("udf91": int - Complexity Score from line 220)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

---

### 11. **logiqs_tasks** - From Task Payload (data-structures.md line 226-239)

**Purpose**: Stores Logiqs Task API payload data.

**Source Structure**: Task Payload from line 229-239

**Fields**:
- `id` - UUID PRIMARY KEY
- `case_id` - INTEGER ("CaseID": int from line 231)
- `subject` - TEXT ("Subject": str from line 232)
- `task_type` - INTEGER ("TaskType": int from line 233)
- `due_date` - TIMESTAMP WITH TIME ZONE ("DueDate": str ISO format from line 234)
- `reminder` - TIMESTAMP WITH TIME ZONE ("Reminder": str ISO format from line 235)
- `comments` - TEXT ("Comments": str from line 237)
- `created_at` - TIMESTAMP WITH TIME ZONE
- `updated_at` - TIMESTAMP WITH TIME ZONE

**Related Tables**:
- `logiqs_task_users` - Stores `UserID` list (List[int] from line 236)

---

### 12. **logiqs_task_users** - From Task Payload.UserID (data-structures.md line 236)

**Purpose**: Stores task user assignments (separate table because it's a list).

**Source**: `"UserID": List[int]` from line 236

**Fields**:
- `id` - UUID PRIMARY KEY
- `task_id` - UUID REFERENCES logiqs_tasks(id)
- `user_id` - INTEGER NOT NULL
- `created_at` - TIMESTAMP WITH TIME ZONE

**Relationship**: Many-to-one with `logiqs_tasks`

---

### 13-15. **Header Configuration Tables**

From data-structures.md line 243-297: Sheet Header Structures

#### **at_headers_config** (line 245-259)
- Stores AT sheet header configuration
- Maps header names to database fields

#### **wi_headers_config** (line 261-281)
- Stores WI sheet header configuration
- Maps header names to database fields

#### **trt_headers_config** (line 283-297)
- Stores TRT sheet header configuration
- Maps header names to database fields

**Fields** (all three tables):
- `id` - SERIAL PRIMARY KEY
- `position` - INTEGER (position in header array)
- `header_name` - TEXT (exact header name from array)
- `maps_to_field` - TEXT (corresponding database field)
- `created_at` - TIMESTAMP WITH TIME ZONE

---

## Relationships

### Foreign Key Relationships

1. **sheet_data_services** → **sheet_data**
   - `sheet_data_id` REFERENCES `sheet_data(id)` ON DELETE CASCADE

2. **at_transactions** → **at_records**
   - `at_record_id` REFERENCES `at_records(id)` ON DELETE CASCADE

3. **wi_year_summary** → **wi_analysis_summary**
   - `wi_analysis_id` REFERENCES `wi_analysis_summary(id)` ON DELETE CASCADE

4. **logiqs_task_users** → **logiqs_tasks**
   - `task_id` REFERENCES `logiqs_tasks(id)` ON DELETE CASCADE

### Case ID Relationships

All main tables reference `case_id` (TEXT) which can be linked to a `cases` table:
- `sheet_data.case_id`
- `at_records.case_id`
- `wi_forms.case_id`
- `trt_records.case_id`
- `tax_projection_rows.case_id`
- `wi_analysis_summary.case_id`

---

## Migration Functions

All migration functions are in `utils/sheet_to_supabase_migration.py`:

1. **`migrate_sheet_data()`** - SheetData to `sheet_data` table
   - Source: data-structures.md line 10-31
   - Handles: ti_rep, tax_liability, total_assigned_fees, etc.

2. **`migrate_sheet_data_services()`** - services_rows to `sheet_data_services` table
   - Source: data-structures.md line 29
   - Handles: List[Tuple[str, str, bool]]

3. **`migrate_at_record()`** - AT Record to `at_records` table
   - Source: data-structures.md line 107-126
   - Handles: tax_year, owner, filing_status, financial fields

4. **`migrate_at_transactions()`** - AT transactions to `at_transactions` table
   - Source: data-structures.md line 124
   - Handles: List[Dict] with Code, Explanation, Date, Data

5. **`migrate_wi_form()`** - WI Form to `wi_forms` table
   - Source: data-structures.md line 130-156
   - Handles: Flattened Issuer/Recipient, JSONB Fields

6. **`migrate_trt_record()`** - TRT Record to `trt_records` table
   - Source: data-structures.md line 160-177
   - Handles: All TRT fields

7. **`migrate_tax_projection_row()`** - Tax Projection to `tax_projection_rows` table
   - Source: data-structures.md line 181-197
   - Handles: TP/Spouse income and withholding calculations

8. **`migrate_updatecase_payload()`** - UpdateCase Payload to `logiqs_updatecase` table
   - Source: data-structures.md line 203-224
   - Handles: Service IDs, UDF fields

9. **`migrate_task_payload()`** - Task Payload to `logiqs_tasks` and `logiqs_task_users` tables
   - Source: data-structures.md line 226-239
   - Handles: Task data and UserID list

10. **`migrate_wi_analysis_response()`** - WIAnalysisResponse to `wi_analysis_summary` and `wi_year_summary` tables
    - Source: data-structures.md line 37-63
    - Handles: Summary and by_year data

---

## Data Transformations Used

All transformations are in `utils/data_transformations.py`:

### From data-structures.md line 301-335:

1. **`normalize_ssn()`** (line 303-311)
   - Input: "123-45-6789" or "123 45 6789"
   - Output: "123456789"
   - Purpose: Normalize SSN format

2. **`normalize_currency_str()`** (line 315-323)
   - Input: "$1,000.00" or "1000"
   - Output: "$1,000.00"
   - Purpose: Normalize currency strings

3. **`normalize_date_mdy()`** (line 327-335)
   - Input: "2024-01-15" or "01/15/24"
   - Output: "01/15/2024"
   - Purpose: Normalize dates to MM/DD/YYYY format

### Additional Transformations:

4. **`normalize_form_name()`** - Normalize form names for matching
5. **`normalize_service_name()`** - Normalize service names for matching
6. **`prettify_title()`** - Format title strings for display
7. **`try_int()`** - Safely convert string to int
8. **`parse_iso_date()`** - Parse ISO format date strings
9. **`format_currency_for_display()`** - Format numeric amount as currency

---

## Indexes

### Performance Indexes Created:

1. **Case ID Indexes** (for fast lookups by case):
   - `idx_sheet_data_case_id`
   - `idx_at_records_case_id`
   - `idx_wi_forms_case_id`
   - `idx_trt_records_case_id`
   - `idx_tax_projection_case_id`
   - `idx_wi_analysis_case_id`

2. **Foreign Key Indexes**:
   - `idx_at_transactions_at_record_id`
   - `idx_sheet_data_services_sheet_data_id`
   - `idx_wi_year_summary_wi_analysis_id`
   - `idx_logiqs_task_users_task_id`

3. **Tax Year/Period Indexes**:
   - `idx_at_records_tax_year`
   - `idx_wi_forms_year`
   - `idx_trt_records_tax_period_ending`

---

## Row Level Security (RLS)

**Status**: Enabled on all tables

**Note**: RLS policies should be configured based on your authentication requirements.

**Example Policy** (adjust as needed):
```sql
CREATE POLICY "Users can view their own case data" ON sheet_data
    FOR SELECT USING (auth.uid()::text = case_id);
```

---

## Triggers

### Updated At Triggers

All tables with `updated_at` columns have triggers that automatically update the timestamp on row updates:

- `update_sheet_data_updated_at`
- `update_at_records_updated_at`
- `update_wi_forms_updated_at`
- `update_trt_records_updated_at`
- `update_tax_projection_updated_at`
- `update_logiqs_updatecase_updated_at`
- `update_logiqs_tasks_updated_at`

**Function**: `update_updated_at_column()` - Sets `updated_at = NOW()` on UPDATE

---

## Data Type Mappings

### Python to PostgreSQL Mappings:

- `Optional[str]` → `TEXT` (nullable)
- `str` → `TEXT` (not null)
- `float` → `DECIMAL(15, 2)`
- `int` → `INTEGER`
- `bool` → `BOOLEAN`
- `List[str]` → `TEXT[]`
- `List[Dict]` → Separate table with foreign key
- `List[Tuple]` → Separate table with foreign key
- `Dict[str, Any]` → `JSONB`

---

## Usage Examples

### Insert Sheet Data

```python
from utils.sheet_to_supabase_migration import migrate_sheet_data, migrate_sheet_data_services

# Migrate main sheet data
sheet_data_record = migrate_sheet_data(sheet_data_dict)
sheet_data_id = supabase.table('sheet_data').insert(sheet_data_record).execute()

# Migrate services rows
services_records = migrate_sheet_data_services(sheet_data_id, sheet_data_dict['services_rows'])
supabase.table('sheet_data_services').insert(services_records).execute()
```

### Insert AT Record with Transactions

```python
from utils.sheet_to_supabase_migration import migrate_at_record, migrate_at_transactions

# Migrate AT record
at_record = migrate_at_record(at_data_dict)
at_record_id = supabase.table('at_records').insert(at_record).execute()

# Migrate transactions
transactions = migrate_at_transactions(at_record_id, at_data_dict['transactions'])
supabase.table('at_transactions').insert(transactions).execute()
```

---

## Next Steps

1. **Configure RLS Policies**: Set up row-level security based on your authentication
2. **Add Validation**: Add CHECK constraints for data validation
3. **Add Indexes**: Add additional indexes based on query patterns
4. **Test Migrations**: Test all migration functions with real data
5. **Set Up Backups**: Configure Supabase backups

---

**Generated**: 2025-01-27  
**Source**: `tax-sheet-extraction/data-models/schemas/data-structures.md`  
**Schema File**: `tax-sheet-extraction/supabase-schema.sql`  
**Migration File**: `tax-sheet-extraction/utils/sheet_to_supabase_migration.py`  
**Transformations File**: `tax-sheet-extraction/utils/data_transformations.py`

