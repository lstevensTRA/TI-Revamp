# Complete Job Extraction Code for 3 Google Sheets + Calculations

This document contains ALL the code for extracting data to the 3 different Google Sheets (AT, WI, TRT) and all calculation functions.

---

## Table of Contents

1. [AT (Account Transcript) Extraction](#1-at-account-transcript-extraction)
2. [WI (Wage & Income) Extraction](#2-wi-wage--income-extraction)
3. [TRT (Tax Return Transcript) Extraction](#3-trt-tax-return-transcript-extraction)
4. [Calculations](#4-calculations)
5. [Business Logic](#5-business-logic)
6. [Logiqs Raw Data Extraction](#6-logiqs-raw-data-extraction)

---

## 1. AT (Account Transcript) Extraction

### Main Driver Function
**File**: `backend/app/utils/at_parser_utils.py`

**Function**: `create_and_fill_at_case_sheet()`

**Entry Point**: `/jobs/start_extraction` (called from `job_routes.py`)

**Key Features**:
- Regex-based parsing with LLM enhancement
- Duplicate content detection
- SSN-based filtering
- Google Sheets batch upload
- Per-file tabs + AT Summary tab

### Key Functions

#### 1.1 Pre-cleaning
```python
def preclean_raw_text(tracker: ReTracker) -> str:
    """
    Cleans and standardizes raw AT text before parsing.
    - Removes smashed cycle numbers from dates
    - Separates dates from text
    - Normalizes headers
    - Fixes OCR errors
    """
```

#### 1.2 Metadata Extraction
```python
def extract_meta_and_summary(tracker: ReTracker):
    """
    Extracts:
    - Response Date
    - Form Number
    - Tax Period
    - Primary/Secondary SSN
    - Account Balance
    - Accrued Interest/Penalty
    - Filing Status
    - AGI, Taxable Income, etc.
    """
```

#### 1.3 Transaction Extraction
```python
def extract_transactions(tracker: ReTracker):
    """
    Parses transaction lines:
    - Code (3 digits)
    - Explanation
    - Date
    - Amount
    - Handles OCR errors and multi-line transactions
    """
```

#### 1.4 LLM Enhancement
```python
async def llm_enhance_transactions(tracker, transactions, raw_text, case_id):
    """
    Uses GPT-4o-mini to:
    - Clean up messy transaction rows
    - Split combined transactions
    - Fix OCR errors
    """
```

#### 1.5 Balance Validation
```python
def validate_and_correct_balances(summary_rows, raw_text, case_id, file_name):
    """
    Validates:
    - Account Balance + Accrued Interest + Accrued Penalty = Total
    - Corrects mismatches with intelligent zero-defaulting
    """
```

### Sheet Structure
- **Per-file tabs**: One tab per AT PDF file
- **Summary tab**: `AT Summary` (aggregated data across all files)
- **Columns**: Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data

### Google Sheets Upload
- Uses batch API for efficiency
- Creates/clears worksheets as needed
- Writes data via `batch_write()`
- Updates metadata with parsed document IDs

---

## 2. WI (Wage & Income) Extraction

### Main Driver Function
**File**: `backend/app/utils/wi_parser_utils.py`

**Function**: `create_and_fill_wi_sheet_from_llm()`

**Entry Point**: `/jobs/start_extraction` (called from `job_routes.py`)

**Key Features**:
- LLM-driven extraction (GPT-4o-mini)
- Form-based chunking for large files
- Party identification (Issuer/Recipient)
- Duplicate content detection
- Google Sheets batch upload
- Per-file tabs + WI Summary tab

### Key Functions

#### 2.1 LLM Text Extractor
```python
class LLMTextExtractor:
    """
    Uses GPT-4o-mini to extract structured information:
    - General transcript info
    - Per-form data (W-2, 1099s, K-1s, etc.)
    - Key:value pairs
    """
    async def get_structured_text(raw_text, file_name):
        """
        Sends chunked text to LLM and returns structured output
        """
```

#### 2.2 Form Chunking
```python
def chunk_by_form(raw_text, file_name, model_name, max_tokens):
    """
    Splits WI transcript by logical forms:
    - General Info section
    - Per-form sections (Form 1099-K, Form W-2, etc.)
    - Parent-child chunking for large forms
    - Returns: List[(contextual_header, text_chunk)]
    """
```

#### 2.3 Party Extraction
```python
def _get_parties_from_chunk(chunk_text, main_taxpayer_id):
    """
    Uses LangChain + Pydantic to identify:
    - Issuer (Employer, Payer, Lender)
    - Recipient (Employee, Borrower)
    - Enforces: recipient.id must match main_taxpayer_id
    """
```

#### 2.4 LLM Output Transformation
```python
async def parse_and_transform_llm_output(text, case_id, file_name):
    """
    Transforms LLM output into table rows:
    - Splits general info from transactions
    - Identifies issuer/recipient
    - Normalizes form names
    - Builds rows with standardized headers
    Returns: (header, rows)
    """
```

#### 2.5 Form Normalization
```python
def normalize_form_type(llm_output_name):
    """
    Maps noisy LLM form names to canonical names:
    - "Form 1099-K: Payment Card..." -> "1099-K"
    - Uses config.WI_FORM_NORMALIZATION_PATTERNS
    """
```

### Sheet Structure
- **Per-file tabs**: One tab per WI PDF file
- **Summary tab**: `WI Summary` (aggregated data across all files)
- **Columns**: Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID, Issuer Detail, Issuer Info, Recipient ID, Recipient Detail, Recipient Info, Code, Description, Amount

### Google Sheets Upload
- Uses batch API for efficiency
- Creates/clears worksheets as needed
- Writes data via `batch_write()`
- Updates metadata with parsed document IDs

---

## 3. TRT (Tax Return Transcript) Extraction

### Main Driver Function
**File**: `backend/app/utils/trt_parser_utils.py`

**Function**: `create_and_fill_trt_sheet()`

**Entry Point**: `/jobs/start_extraction` (called from `job_routes.py`)

**Key Features**:
- Regex-based parsing
- Handles forms, schedules, and fields
- LLM cleaning for deduplication
- Duplicate content detection
- Google Sheets batch upload
- Per-file tabs + TRT Summary tab

### Key Functions

#### 3.1 Header Extraction
```python
def extract_trt_headers(raw_text):
    """
    Extracts top-level headers:
    - Response Date
    - Form Number
    - Tax Period Ending
    - Primary/Spouse SSN
    - Filing Status
    - Handles stacked Request/Response/Tracking blocks
    """
```

#### 3.2 Main Parser
```python
def parse_trt(raw_text, file_type="TRT"):
    """
    Parses TRT raw text into row dicts:
    - Major headers (Form, Schedule)
    - Subheaders (Income, Expenses, etc.)
    - Key:value pairs
    - Colonless two-column lines
    - Concatenated label+date
    - Value stitching (e.g., "$12,200." + "00")
    """
```

#### 3.3 LLM Cleaning
```python
def llm_clean_rows(headers, rows):
    """
    Optional LLM-based post-cleanup:
    - Drops repeated header fields
    - Removes junk/path lines
    - Deduplicates rows
    - Normalizes casing
    """
```

#### 3.4 Date Normalization
```python
def _normalize_any_date_like(s):
    """
    Normalizes dates to mm-dd-yyyy format:
    - "Dec. 31, 2018" -> "12-31-2018"
    - "12/31/21" -> "12-31-2021"
    """
```

### Sheet Structure
- **Per-file tabs**: One tab per TRT PDF file
- **Summary tab**: `TRT Summary` (aggregated data across all files)
- **Columns**: Response Date, Form Number, Tax Period Ending, Primary SSN, Spouse SSN, Type, Category, Sub Category, Data

### Google Sheets Upload
- Uses batch API for efficiency
- Creates/clears worksheets as needed
- Writes data via `batch_write()`
- Updates metadata with parsed document IDs

---

## 4. Calculations

### 4.1 WI Summary Calculations

**File**: `backend/app/services/wi_service.py`

**Function**: `calculate_summary()`

```python
def calculate_summary(all_data: Dict[str, List[Dict[str, Any]]]) -> Dict[str, Any]:
    """
    Calculate summary statistics from parsed WI data.
    
    Returns:
    - total_years: Count of unique years
    - years_analyzed: Sorted list of years
    - total_forms: Sum of form counts
    - by_year: {
        - se_income: Sum of Income where Category = 'SE'
        - se_withholding: Sum of Withholding where Category = 'SE'
        - nonse_income: Sum of Income where Category = 'Non-SE'
        - nonse_withholding: Sum of Withholding where Category = 'Non-SE'
        - other_income: Sum of Income where Category in ('Other', 'Neither')
        - other_withholding: Sum of Withholding where Category in ('Other', 'Neither')
        - total_income: se_income + nonse_income + other_income
        - total_withholding: se_withholding + nonse_withholding + other_withholding
        - estimated_agi: total_income - (se_income * 0.0765)  # 7.65% SE tax adjustment
        - number_of_forms: Count of forms for this year
    }
    """
```

**Formula**: 
- `Estimated AGI = Total Income - (SE Income * 0.0765)`
- 7.65% is the SE tax adjustment factor

### 4.2 Tax Projection Calculations

**File**: `backend/app/utils/new_ti_utils.py`

**Function**: `_calculate_tax_projections()`

```python
def _calculate_tax_projections(
    detail_records: List[Dict[str, Any]], 
    logiqs_primary_ssn: str
) -> Tuple[List[List[Any]], Dict[str, Any], Dict[str, Any]]:
    """
    Calculate tax projections for Tax Investigation sheet.
    
    Process:
    1. Filter records by SSN (TP vs Spouse)
    2. Group by tax period
    3. Calculate income/withholding per period
    4. Apply tax projection formulas
    5. Generate output rows
    
    Returns:
    - output_rows: List of rows for "Tax Projection" tab
    - tp_data: Taxpayer data summary
    - spouse_data: Spouse data summary
    
    Categories:
    - Income: No SE
    - Income: SE
    - Income: 1099R Gross
    - Income: 1099R Taxable
    - Income: SSA
    - Repayments
    - Capital Gain
    - Capital Gain: Basis
    - Social Security Tax: W2
    - If 1099R Code 1: 1099R Taxable
    - Federal Withholding
    """
```

**Complexity**: High - handles multiple years, split returns, SE income, etc.

### 4.3 SE Income Adjustment

**Formula**: `Adjusted SE Income = SE Income * (1 - 0.0765) = SE Income * 0.9235`

**Usage**: Applied to SE income for tax calculations and AGI estimates

### 4.4 Tax Calculation Endpoints

**File**: `tax-sheet-extraction/api-endpoints-calculations.py`

**Endpoints**:
- `/api/calculations/tax_projection` - Calculate tax projection for a case and year
- `/api/calculations/tax_projection/all_years` - Calculate tax projections for all years
- `/api/calculations/wi_summary` - Calculate WI summary statistics
- `/api/calculations/csed` - Calculate CSED (Collection Statute Expiration Date)
- `/api/calculations/categorize_income_document/{doc_type}` - Categorize income document
- `/api/calculations/process_irs_transaction/{code}` - Process IRS transaction code

---

## 5. Business Logic

### 5.1 Tax Calculations

**File**: `tax-sheet-extraction/business_logic_extraction.py`

**TAX_CALCULATIONS**:
```python
TAX_CALCULATIONS = {
    "projected_balance": {
        "formula": "IFERROR(IF(year > 0, VLOOKUP(year, tax_projection_table, 2, FALSE), ''), '')",
        "source": "macros.gs:30",
        "description": "Lookup projected tax balance for a given tax year"
    },
    "estimated_agi": {
        "formula": "Total Income - (SE Income * 0.0765)",
        "source": "backend/app/services/wi_service.py:236",
        "description": "Calculate estimated Adjusted Gross Income",
        "se_tax_adjustment_factor": 0.0765
    },
    "se_income_adjusted": {
        "formula": "SE Income * (1 - 0.0765)",
        "source": "tax-calculations.md:140",
        "description": "Adjust SE income for tax calculations"
    }
}
```

### 5.2 WI Form Categorization Rules

**WI_CATEGORIZATION_RULES**:
```python
WI_CATEGORIZATION_RULES = {
    "W-2": {
        "category": "Non-SE",
        "is_self_employment": False,
        "include_in_projection": True,
        "income_calculation": "Wages, Tips, and Other Compensation",
        "withholding_calculation": "Federal income tax withheld"
    },
    "1099-NEC": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "income_calculation": "Non-Employee Compensation",
        "withholding_calculation": "Federal income tax withheld"
    },
    "1099-MISC": {
        "category": "SE",
        "is_self_employment": True,
        "include_in_projection": True,
        "income_calculation": "Sum of: Non-Employee Compensation, Medical Payments, Fishing Income, Rents, Royalties, Attorney Fees, Other Income, Substitute for Dividends",
        "withholding_calculation": "Federal income tax withheld + Tax Withheld"
    },
    # ... many more form types
}
```

### 5.3 AT Transaction Code Rules

**AT_TRANSACTION_RULES**:
```python
AT_TRANSACTION_RULES = {
    "150": {
        "meaning": "Return filed / tax assessed OR indicator that a return is still missing",
        "transaction_type": "return_filed",
        "starts_csed": True,
        "affects_balance": True,
        "indicates_collection_action": False
    },
    "290": {
        "meaning": "Additional tax assessed",
        "transaction_type": "tax_assessment",
        "affects_balance": True
    },
    # ... many more transaction codes
}
```

### 5.4 CSED Calculation Rules

**CSED_CALCULATION_RULES**:
```python
CSED_CALCULATION_RULES = {
    "base_csed": {
        "formula": "Return Filed Date + 10 years",
        "source": "ti_populator.py:646",
        "implementation": "filed_date + timedelta(days=3652)"
    },
    "bankruptcy": {
        "start_code": "520",
        "end_code": "521",
        "toll_days": "interval_days + 180",
        "description": "If bankruptcy is open, CSED is OPEN. Otherwise, add interval + 6 months."
    },
    "oic": {
        "start_code": "480",
        "end_codes": ["481", "482", "483"],
        "toll_days": "interval_days + (30 if code in {481, 482} else 0)",
        "description": "Add interval days, plus 30 extra days for accepted OIC (481/482)"
    }
}
```

---

## 6. Logiqs Raw Data Extraction

### Main Function

**File**: `backend/app/utils/logiqs_raw_data.py`

**Function**: `populate_logiqs_raw_tab()`

**Purpose**: Extracts interview data from Logiqs API and populates the "Logiqs Raw Data" tab in the TI sheet

### Field Mappings

**FIELD_MAP** structure:
```python
FIELD_MAP = {
    "details": {
        "employment": {
            "taxpayer": {
                "employer": {"json": "employment.clientEmployer", "cell": "B3", "type": "normal"},
                "start_date": {"json": "employment.clientStartWorkingDate", "cell": "B4", "type": "date"},
                "gross_income": {"json": "employment.clientGrossIncome", "cell": "B5", "type": "currency"},
                "net_income": {"json": "employment.clientNetIncome", "cell": "B6", "type": "currency"},
                "pay_frequency": {"json": "employment.clientFrequentlyPaid", "cell": "B7", "type": "normal"},
            },
            "spouse": {
                # Similar structure for spouse
            }
        },
        "household": {
            # Household data mappings
        }
    },
    "assets": {
        "bank_accounts": {...},
        "cash_on_hand": {...},
        "investments": {...},
        "life_insurance": {...},
        "retirement": {...},
        "real_estate": {...},
        "vehicles": {...},
        "personal_effects": {...},
        "other_assets": {...}
    },
    "income": {
        "taxpayer": {...},
        "spouse": {...},
        "other": {...}
    },
    "expenses": {
        "family_size": {...},
        "location": {...},
        "food_clothing_misc": {...},
        "housing": {...},
        "transportation": {...},
        "healthcare": {...},
        "taxes": {...},
        "other_expenses": {...}
    }
}
```

### IRS Standards Mapping

**IRS_FIELD_MAP**:
```python
IRS_FIELD_MAP = {
    "food": {"json": "Result.Food", "cell": "C56", "type": "currency"},
    "housekeeping": {"json": "Result.Housekeeping", "cell": "C57", "type": "currency"},
    "apparel": {"json": "Result.Apparel", "cell": "C58", "type": "currency"},
    # ... many more IRS standard fields
}
```

### Resolution Options Mapping

**RESO_MAPPING**:
```python
RESO_MAPPING = {
    "A_food_clothing_misc": {"sources": ["C61"], "targets": ["D184"]},
    "B_housing_utilities": {"sources": ["C76"], "targets": ["D185"]},
    "C_vehicle_ownership": {"targets": ["D186", "E186"], "source_groups": [["AL7", "AL8"], ["AK7", "AK8"]]},
    # ... many more resolution options
}
```

### Main Entry Function

```python
async def populate_logiqs_raw_tab(ws, interview_json, case_id):
    """
    Main entry point for populating Logiqs Raw Data tab.
    
    Steps:
    1. Map JSON data to sheet cells using FIELD_MAP
    2. Clear existing ranges
    3. Write mapped data to sheet
    4. Fetch IRS standards for case
    5. Map IRS standards to sheet cells
    6. Update ResolutionOptions tab automatically
    """
```

---

## 7. Job Orchestration

### Main Job Router

**File**: `backend/app/routes/job_routes.py`

**Function**: `run_extraction_flow_sequentially()`

**Flow**:
1. **AT Extraction**: `create_and_fill_at_case_sheet()`
2. **WI Extraction**: `create_and_fill_wi_sheet_from_llm()`
3. **TRT Extraction**: `create_and_fill_trt_sheet()`
4. **ROA Extraction**: `create_and_fill_roa_sheet()` (optional)
5. **TI Generation**: `create_ti_from_summary()` (optional)

### Endpoint

**POST** `/jobs/start_extraction`

**Payload**:
```json
{
    "case_id": "12345",
    "user_email": "user@example.com",
    "user_role": "Admin",
    "types": ["AT", "WI", "TRT", "TI"],
    "hub_folder_id": "folder_id",
    "ti_config": {}
}
```

**Response**:
```json
{
    "job_id": "job_123",
    "status": "Job started successfully."
}
```

### Job Status

**GET** `/jobs/status/{job_id}`

**Response**:
```json
{
    "status": "complete",
    "result": {
        "caseId": "12345",
        "processed_sheets": [
            {
                "type": "AT",
                "processed_files": ["file1.pdf", "file2.pdf"],
                "spreadsheetUrl": "https://docs.google.com/...",
                "skipped_files": [],
                "folder_url": "https://drive.google.com/..."
            },
            // ... more sheet types
        ],
        "failed_extractions": [],
        "hub_folder_url": "https://drive.google.com/..."
    }
}
```

---

## 8. Google Sheets Integration

### Common Utilities

**File**: `backend/app/utils/parser_utils.py`

**Functions**:
- `initialize_google_workspace()` - Sets up Google Sheets client and finds/creates folders
- `find_or_create_folder()` - Finds or creates case folder
- `find_or_create_spreadsheet()` - Finds or creates spreadsheet
- `run_resiliently()` - Retry logic for Google API calls

### Efficient Batch Operations

**File**: `backend/app/utils/efficient_sheets_utils.py`

**Functions**:
- `build_write_request()` - Builds batch write request
- `build_clear_request()` - Builds batch clear request
- `batch_write()` - Executes batch operations

### Sheet Metadata

**File**: `backend/app/utils/sheet_metadata_utils.py`

**Functions**:
- `set_or_update_sheet_doc_ids()` - Stores parsed document IDs in sheet metadata
- `get_parsed_doc_ids()` - Retrieves parsed document IDs from sheet metadata

---

## 9. Key Configuration Files

### Parser Config

**File**: `backend/app/config.py`

**PARSER_CONFIG**:
```python
PARSER_CONFIG = {
    "AT": {
        "HEADER": ["Response Date", "Form", "Period", "Primary", "Secondary", "Code", "Explanation", "Date", "Data"]
    },
    "WI": {
        "HEADER": ["Period", "ID", "Request Date", "Response Date", "Tracking Number", "Form Type", "Issuer ID", "Issuer Detail", "Issuer Info", "Recipient ID", "Recipient Detail", "Recipient Info", "Code", "Description", "Amount"]
    },
    "TRT": {
        "HEADER": ["Response Date", "Form Number", "Tax Period Ending", "Primary SSN", "Spouse SSN", "Type", "Category", "Sub Category", "Data"]
    }
}
```

### LLM Models

**LLM_MODELS**:
```python
LLM_MODELS = {
    "AT_ENHANCER": "gpt-3.5-turbo-1106",
    "WI_PARSER": "gpt-4o-mini",
    "TRT_CLEANER": "gpt-4o-mini"
}
```

### Sheet Names

**SHEET_NAMES**:
```python
SHEET_NAMES = {
    "AT_SUMMARY": "AT Summary",
    "WI_SUMMARY": "WI Summary",
    "TRT_SUMMARY": "TRT Summary",
    "DEFAULT": "Sheet1"
}
```

---

## 10. Error Handling

### Common Exceptions

**File**: `backend/app/utils/exceptions.py`

**Exceptions**:
- `GoogleAuthError` - Google authentication errors
- `GoogleDriveError` - Google Drive API errors
- `GoogleSheetsError` - Google Sheets API errors
- `ParsingError` - Parsing errors
- `SheetCreationError` - Sheet creation errors

### Retry Logic

**Function**: `run_resiliently()`

**Features**:
- Exponential backoff
- Retry on transient errors
- Logging of retry attempts
- Case ID context for debugging

---

## 11. Performance Optimizations

### Batch Operations
- Uses Google Sheets batch API for all write operations
- Groups multiple operations into single batch request
- Minimizes API calls

### Concurrent Processing
- AT: Concurrent LLM enhancement for multiple files
- WI: Concurrent LLM parsing for multiple chunks
- TRT: Concurrent parsing for multiple files

### Memory Management
- Explicit cleanup of large objects after processing
- Garbage collection suggestions
- Memory usage logging

### Caching
- Service account credentials caching
- Google API client caching
- Sheet metadata caching

---

## 12. Testing & Validation

### Debug Mode

**Config**: `DEBUG_MODE` in `config.py`

**Features**:
- AT: Runs validation suite (`run_at_debug_validations()`)
- WI: Runs validation suite (`validate_wi_document()`)
- Detailed logging of parsing steps
- Data lineage tracking

### Validation Functions

**AT Validation**: `backend/app/utils/at_validator_utils.py`
- Validates transaction codes
- Validates balance calculations
- Validates date formats

**WI Validation**: `backend/app/utils/wi_validator_utils.py`
- Validates form types
- Validates party identification
- Validates amount formats

---

## 13. Data Flow Summary

```
1. User triggers extraction via /jobs/start_extraction
2. Job router calls extraction functions sequentially:
   - AT: create_and_fill_at_case_sheet()
   - WI: create_and_fill_wi_sheet_from_llm()
   - TRT: create_and_fill_trt_sheet()
3. Each extraction function:
   - Filters documents by SSN
   - Resolves duplicate filenames
   - Parses raw text (regex/LLM)
   - Detects duplicate content
   - Enhances with LLM (if applicable)
   - Uploads to Google Sheets (batch API)
   - Updates metadata
4. Job status updated and returned to user
```

---

## 14. File Locations Summary

### Extraction Code
- **AT**: `backend/app/utils/at_parser_utils.py`
- **WI**: `backend/app/utils/wi_parser_utils.py`
- **TRT**: `backend/app/utils/trt_parser_utils.py`
- **ROA**: `backend/app/utils/roa_parser_utils.py`

### Calculation Code
- **WI Summary**: `backend/app/services/wi_service.py` (calculate_summary)
- **Tax Projections**: `backend/app/utils/new_ti_utils.py` (_calculate_tax_projections)
- **API Endpoints**: `tax-sheet-extraction/api-endpoints-calculations.py`

### Business Logic
- **Business Rules**: `tax-sheet-extraction/business_logic_extraction.py`
- **Tax Calculations**: `tax-sheet-extraction/functions/calculations/tax-calculations.md`

### Job Orchestration
- **Job Router**: `backend/app/routes/job_routes.py`
- **Job Manager**: `backend/app/utils/job_manager.py`

### Google Sheets Integration
- **Parser Utils**: `backend/app/utils/parser_utils.py`
- **Efficient Sheets Utils**: `backend/app/utils/efficient_sheets_utils.py`
- **Sheet Metadata Utils**: `backend/app/utils/sheet_metadata_utils.py`

### Logiqs Integration
- **Logiqs Raw Data**: `backend/app/utils/logiqs_raw_data.py`
- **Interview Service**: `backend/app/services/interview_service.py`

---

## 15. Key Dependencies

### Python Packages
- `gspread` - Google Sheets API client
- `googleapiclient` - Google API client
- `openai` - OpenAI API client
- `langchain` - LangChain for LLM workflows
- `pydantic` - Data validation
- `tiktoken` - Token counting for LLM

### Google APIs
- Google Sheets API v4
- Google Drive API v3
- Service Account authentication
- Domain-wide delegation

### External Services
- OpenAI GPT-4o-mini (WI parsing)
- OpenAI GPT-3.5-turbo (AT enhancement)
- Logiqs TPS API (case data)

---

## End of Document

This document contains all the code for extracting data to the 3 Google Sheets (AT, WI, TRT) and all calculation functions. For more details, see the individual source files listed above.

