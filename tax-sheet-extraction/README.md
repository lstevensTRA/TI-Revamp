# Tax Sheet Processing System - Complete Backend Extraction

## System Overview

This system is a comprehensive tax transcript processing and analysis platform that:
1. **Extracts** tax data from PDF transcripts (AT, WI, TRT, ROA)
2. **Parses** using LLM (OpenAI) and regex-based extraction
3. **Stores** data in Google Sheets with sophisticated tab structures
4. **Generates** Tax Investigation (TI) sheets with comprehensive analysis
5. **Integrates** with Logiqs TPS API for case management
6. **Calculates** pricing, recommendations, and financial analysis

**Architecture**: FastAPI backend with Google Sheets API v4, Google Drive API, OpenAI GPT models, and Logiqs TPS integration.

---

## Data Flow

### Entry Points
1. **Individual Extraction Endpoints** (`/extract/{type}/tosheet/{case_id}`)
   - AT: Account Transcript extraction
   - WI: Wage & Income extraction  
   - TRT: Tax Return Transcript extraction
   - ROA: Record of Account extraction
   - TI: Tax Investigation sheet generation

2. **Batch Job Endpoint** (`/jobs/start_extraction`)
   - Processes multiple types in sequence (AT → WI → TRT → TI)
   - Background job management

3. **Check Endpoints** (`/extract/check_files/{case_id}`)
   - Verifies existing sheets and documents
   - Returns missing years and status

### Processing Pipeline

#### Phase 1: Data Ingestion
```
PDF Download (Logiqs) → Text Extraction → SSN Filtering → LLM/Regex Parsing
```

#### Phase 2: Google Workspace Setup
```
Service Account Auth → Find/Create Case Folder → Find/Create Spreadsheet
```

#### Phase 3: Sheet Population
```
Data Transformation → Batch API Calls → Worksheet Creation → Metadata Updates
```

#### Phase 4: TI Generation (if requested)
```
Read AT/WI/TRT Sheets → Analyze Data → Generate Tax Projections → Create TI Sheet
```

#### Phase 5: Logiqs Upload (optional)
```
Read TI Sheet "Logiqs Upload" Tab → Map to TPS API → Update Case → Create Task
```

### Output Generation
- **Google Sheets**: Multiple spreadsheets per case (ATs, WIs, TRTs, TI)
- **PDF Reports**: Case summaries, income comparisons, closing letters
- **Logiqs Updates**: Case data, services, tasks via TPS API

---

## Complete Function Map

### A. Data Ingestion

#### 1. PDF Download & Extraction
- **`download_at_pdf()`** - `backend/app/services/at_service.py:419`
- **`download_wi_pdf()`** - `backend/app/services/wi_service.py:143`
- **`download_ti_pdf()`** - `backend/app/services/wi_service.py:781`
- **`extract_text_from_pdf()`** - `backend/app/utils/pdf_utils.py:75`

#### 2. Text Processing
- **`extract_at_data()`** - `backend/app/services/at_service.py:419`
- **`parse_wi_pdfs()`** - `backend/app/services/wi_service.py:535`
- **`parse_ti_pdfs()`** - `backend/app/services/wi_service.py:829`

### B. Tax Processing

#### 3. AT (Account Transcript) Processing
- **`create_and_fill_at_case_sheet()`** - `backend/app/utils/at_parser_utils.py`
  - Purpose: Parse AT PDFs and populate Google Sheets
  - Triggers: `/extract/at/tosheet/{case_id}` endpoint
  - Output: AT spreadsheet with per-file tabs + AT Summary

#### 4. WI (Wage & Income) Processing
- **`create_and_fill_wi_sheet_from_llm()`** - `backend/app/utils/wi_parser_utils.py:584`
  - Purpose: LLM-driven WI extraction with Sheets upload
  - Triggers: `/extract/wi/tosheet/{case_id}` endpoint
  - Uses OpenAI GPT-4o-mini for structured extraction
  - Output: WI spreadsheet with per-file tabs + WI Summary

#### 5. TRT (Tax Return Transcript) Processing
- **`create_and_fill_trt_sheet()`** - `backend/app/utils/trt_parser_utils.py:740`
  - Purpose: Regex-driven TRT extraction + Sheets upload
  - Triggers: `/extract/trt/tosheet/{case_id}` endpoint
  - Output: TRT spreadsheet with per-file tabs + TRT Summary

#### 6. ROA (Record of Account) Processing
- **`create_and_fill_roa_sheet()`** - `backend/app/utils/roa_parser_utils.py:145`
  - Purpose: ROA extraction and sheet population
  - Triggers: Job endpoint (part of batch flow)
  - Output: ROA spreadsheet

#### 7. TI (Tax Investigation) Processing
- **`create_ti_from_summary()`** - `backend/app/utils/new_ti_utils.py`
  - Purpose: Generate comprehensive TI sheet from AT/WI/TRT data
  - Triggers: `/extract/ti/tosheet/{case_id}` endpoint
  - Output: TI spreadsheet with multiple analysis tabs

### C. Sheet Operations

#### 8. Google Workspace Management
- **`initialize_google_workspace()`** - `backend/app/utils/parser_utils.py:576`
  - Purpose: Single function for Google setup (auth, clients, folder, sheet)
  - Returns: GoogleWorkspaceHandler with all clients and IDs

#### 9. Sheet Creation & Population
- **`find_or_create_spreadsheet()`** - `backend/app/utils/parser_utils.py:533`
- **`batch_write()`** - `backend/app/utils/efficient_sheets_utils.py`
- **`build_write_request()`** - `backend/app/utils/efficient_sheets_utils.py`
- **`build_clear_request()`** - `backend/app/utils/efficient_sheets_utils.py`

#### 10. Sheet Protection & Metadata
- **`_clear_and_protect_all_wi_tabs_in_batch_fast()`** - `backend/app/utils/new_ti_utils.py:410`
- **`set_or_update_sheet_doc_ids()`** - `backend/app/utils/sheet_metadata_utils.py`
- **`get_parsed_doc_ids()`** - `backend/app/utils/sheet_metadata_utils.py:39`

### D. Report Generation

#### 11. PDF Generation
- **`generate_pdf_letter()`** - `backend/app/utils/pdf_utils.py:130`
- **`generate_case_summary_pdf()`** - `backend/app/utils/pdf_utils.py:266`
- **`generate_income_comparison_pdf()`** - `backend/app/utils/pdf_utils.py:424`

### E. Calculations & Analysis

#### 12. Tax Calculations
- **`calculate_summary()`** - `backend/app/services/wi_service.py:205`
  - Calculates TP/SE/Non-SE breakdowns and Estimated AGI
- **`_calculate_tax_projections()`** - `backend/app/utils/new_ti_utils.py:1817`
  - Generates tax projection data for TI sheets

#### 13. Financial Analysis
- **`calculate_disposable_income()`** - `backend/app/routes/disposable_income_routes.py:36`
- **`calculate_total_allowable_expenses()`** - Internal calculation function

### F. Recommendations & Pricing

#### 14. Recommendations Engine
- **`get_comprehensive_analysis()`** - `backend/app/routes/analysis_routes.py:166`
  - Generates income trends, filing patterns, recommendations
- Recommendation logic embedded in analysis routes

#### 15. Pricing Logic
- **`pricing_model()`** - `backend/app/routes/analysis_routes.py:341`
  - Currently returns placeholder (to be implemented)
- Pricing data in `backend/app/utils/services.csv`
- Fee mapping in `backend/app/utils/logiqs_fill.py`

### G. External Integrations

#### 16. Logiqs TPS Integration
- **`upload_ti_from_drive()`** - `backend/app/utils/logiqs_fill.py:563`
  - Reads "Logiqs Upload" tab from TI sheet
  - Maps to Logiqs UpdateCase API
  - Creates tasks and updates case data
- **`tps_post()`** - `backend/app/utils/logiqs_fill.py:320`
- **`tps_get()`** - `backend/app/utils/logiqs_fill.py:328`

#### 17. OpenAI Integration
- **LLM calls** in:
  - `backend/app/utils/wi_parser_utils.py` (WI parsing)
  - `backend/app/utils/at_parser_utils.py` (AT enhancement)
  - `backend/app/utils/trt_parser_utils.py` (TRT cleaning)

---

## API Endpoints

| Endpoint | Method | Purpose | File | Line |
|----------|--------|---------|------|------|
| `/extract/at/tosheet/{case_id}` | GET | Extract AT to sheet | `backend/app/routes/data_extraction_routes.py` | 54 |
| `/extract/wi/tosheet/{case_id}` | GET | Extract WI to sheet | `backend/app/routes/data_extraction_routes.py` | 263 |
| `/extract/trt/tosheet/{case_id}` | GET | Extract TRT to sheet | `backend/app/routes/data_extraction_routes.py` | 353 |
| `/extract/ti/tosheet/{case_id}` | GET | Generate TI sheet | `backend/app/routes/data_extraction_routes.py` | 427 |
| `/extract/check_files/{case_id}` | GET | Check existing files/sheets | `backend/app/routes/data_extraction_routes.py` | 166 |
| `/extract/ti/check/{case_id}` | GET | Check TI sheet only | `backend/app/routes/data_extraction_routes.py` | 147 |
| `/jobs/start_extraction` | POST | Start batch extraction job | `backend/app/routes/job_routes.py` | 212 |
| `/jobs/status/{job_id}` | GET | Get job status | `backend/app/routes/job_routes.py` | 230 |
| `/analysis/wi/{case_id}` | GET | WI analysis | `backend/app/routes/analysis_routes.py` | 75 |
| `/analysis/at/{case_id}` | GET | AT analysis | `backend/app/routes/analysis_routes.py` | Various |
| `/analysis/comprehensive/{case_id}` | GET | Comprehensive analysis | `backend/app/routes/analysis_routes.py` | 162 |
| `/analysis/pricing-model/{case_id}` | GET | Pricing model | `backend/app/routes/analysis_routes.py` | 341 |
| `/logiqs-fill/upload-from-drive` | POST | Upload TI to Logiqs | `backend/app/routes/logiqs_fill_routes.py` | 34 |
| `/logiqs-fill/upload-rows` | POST | Upload rows to Logiqs | `backend/app/routes/logiqs_fill_routes.py` | 70 |
| `/disposable-income/case/{case_id}` | GET | Calculate disposable income | `backend/app/routes/disposable_income_routes.py` | 34 |
| `/irs-standards/case/{case_id}` | GET | Get IRS standards | `backend/app/routes/irs_standards_routes.py` | Various |

---

## Google Sheets Touched

### Sheet Types by Document Type

| Document Type | Sheet Name Pattern | Purpose | Operations |
|---------------|-------------------|---------|------------|
| **AT** | `{case_id} ATs` | Account Transcript data | Read/Write |
| **WI** | `{case_id} WIs` | Wage & Income data | Read/Write |
| **TRT** | `{case_id} TRTs` | Tax Return Transcript data | Read/Write |
| **ROA** | `{case_id} ROAs` | Record of Account data | Read/Write |
| **TI** | `{case_id} TI 7.3a` | Tax Investigation | Read/Write |

### Standard Worksheet Names

| Sheet Name | Purpose | Document Type |
|------------|---------|---------------|
| `AT Summary` | Aggregated AT data | AT |
| `WI Summary` | Aggregated WI data | WI |
| `TRT Summary` | Aggregated TRT data | TRT |
| `ROA Summary` | Aggregated ROA data | ROA |
| `Tax Investigation` | Main TI analysis tab | TI |
| `AT Raw Data` | Raw AT data for TI | TI |
| `WI Raw Data` | Raw WI data for TI | TI |
| `WI Raw Data 00-25` | Per-year WI data tabs | TI |
| `Tax Projection` | Tax projections | TI |
| `Logiqs Upload` | Data for Logiqs sync | TI |
| `aTI 2.2.3` | Template-based TI sheet | TI |

### Sheet Structure Details

#### AT Sheets
- **Per-file tabs**: One tab per AT PDF file
- **Summary tab**: Aggregated data across all files
- **Headers**: Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data

#### WI Sheets  
- **Per-file tabs**: One tab per WI PDF file
- **Summary tab**: Aggregated data across all files
- **Headers**: Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID, Issuer Detail, Issuer Info, Recipient ID, Recipient Detail, Recipient Info, Code, Description, Amount

#### TRT Sheets
- **Per-file tabs**: One tab per TRT PDF file
- **Summary tab**: Aggregated data across all files
- **Headers**: Response Date, Form Number, Tax Period Ending, Primary SSN, Spouse SSN, Type, Category, Sub Category, Data

#### TI Sheets
- **Multiple analysis tabs**: Tax Investigation, AT Raw Data, WI Raw Data, Tax Projection, Logiqs Upload
- **WI Raw Data tabs**: Up to 25+ tabs for different years (WI Raw Data 00, 01, 02, etc.)
- **Complex structure**: Cross-references AT/WI/TRT sheets for comprehensive analysis

---

## External Integrations

### 1. Google Sheets API v4
- **Scopes needed**: 
  - `https://www.googleapis.com/auth/spreadsheets`
  - `https://www.googleapis.com/auth/drive`
- **Operations used**:
  - `spreadsheets.batchUpdate` - Batch operations (clear, create, protect)
  - `spreadsheets.values.batchUpdate` - High-performance value updates
  - `spreadsheets.get` - Metadata reads
  - `spreadsheets.values.get` - Value reads
- **Rate limits**: Handled with retry logic and batch operations

### 2. Google Drive API v3
- **Scopes needed**: 
  - `https://www.googleapis.com/auth/drive.readonly`
  - `https://www.googleapis.com/auth/drive`
- **Operations used**:
  - `files.list` - List files in folders
  - `files.get` - Get file metadata
  - `files.create` - Create spreadsheets
  - `files.update` - Update file properties

### 3. OpenAI API
- **Models used**:
  - `gpt-4o-mini` - WI parsing, TRT cleaning
  - `gpt-3.5-turbo-1106` - AT enhancement
- **Endpoints**:
  - `chat.completions.create` - LLM calls
- **⚠️ PII/FTI Compliance Issue**: See `backend/PII_FTI_COMPLIANCE_ANALYSIS.md`

### 4. Logiqs TPS API
- **Base URL**: `https://tps.logiqs.com/publicapi/V3`
- **Endpoints**:
  - `UpdateCase/UpdateCase` - Update case data
  - `Task/Task` - Create tasks
  - `Case/Case` - Get case summary
- **Authentication**: Basic Auth (API Key + Secret Token)

### 5. Google Apps Script
- **References found**: Comments mention Apps Script for WI-to-TI transfer
- **Location**: Likely embedded in Google Sheets (not in backend codebase)
- **Function**: `perform_wi_to_ti_transfer()` replicates Apps Script behavior

---

## Environment Variables Required

### Google Services
- `SERVICE_ACCOUNT_EMAIL` - Google Service Account email
- `SERVICE_ACCOUNT_FILE` - Path to service account JSON (default: `/etc/secrets/google-credentials.json`)
- `TRA_FOLDER_ID` - Public Google Drive folder ID for case sheets
- `ADMIN_TRA_FOLDER_ID` - Admin/private Google Drive folder ID (Hub)
- `TI_TEMPLATE_ID` - (Optional) Template spreadsheet ID for TI sheets
- `AI_GLOSSARY_SHEET_ID` - Sheet ID for WI Raw Data glossary

### OpenAI
- `OPENAI_API_KEY` - OpenAI API key for LLM processing

### Logiqs TPS
- `LOGIQS_API_KEY` - Logiqs API key
- `LOGIQS_SECRET_TOKEN` - Logiqs secret token
- `LOGIQS_INVOICE_API_URL` - Invoice API URL
- `TPS_BASE_URL` - TPS API base URL (default: `https://tps.logiqs.com/publicapi/V3`)
- `SERVICE_ACCOUNT_LOGIQS_USERNAME` - Fallback auth username
- `SERVICE_ACCOUNT_LOGIQS_PASSWORD` - Fallback auth password

### Application
- `DEBUG_MODE` - Debug mode flag (optional, default: `false`)

---

## Cron Jobs / Scheduled Tasks

| Schedule | Task | File | Status |
|----------|------|------|--------|
| None found | - | - | No scheduled tasks in backend code |

**Note**: All processing is triggered via API endpoints. Background jobs are managed via FastAPI BackgroundTasks.

---

## Missing or Unclear Components

⚠️ **Items that seem referenced but need clarification:**

1. **Google Apps Script Code**
   - Referenced in `wi_to_ti_transfer.py` comments
   - Not found in backend codebase
   - Likely embedded in Google Sheets
   - **Action needed**: Extract Apps Script from Google Sheets

2. **TI Template Spreadsheet**
   - `TI_TEMPLATE_ID` env var is commented out/optional
   - Template structure not documented
   - **Action needed**: Document template structure

3. **Pricing Model Logic**
   - Endpoint exists but returns placeholder
   - `services.csv` contains service IDs but pricing logic unclear
   - **Action needed**: Document pricing calculation rules

4. **WI Pattern Learning**
   - Pattern learning routes exist (`pattern_learning_routes.py`)
   - ML-enhanced pattern learning mentioned
   - **Action needed**: Document pattern learning system

5. **Tax Projection Calculations**
   - `_calculate_tax_projections()` exists but complex logic
   - **Action needed**: Document calculation formulas

---

## Questions for Team

1. **Apps Script**: Where is the Google Apps Script code that performs WI-to-TI transfer? Should it be extracted?

2. **TI Template**: What is the structure of the TI template spreadsheet? Is it still used?

3. **Pricing Logic**: How are pricing recommendations calculated? What data sources are used?

4. **Pattern Learning**: How does the ML-enhanced pattern learning system work? What patterns does it learn?

5. **Rate Limiting**: What are the current Google Sheets API rate limits and how are they handled?

6. **Data Retention**: How long is tax data retained in Google Sheets? Are there cleanup procedures?

7. **Security**: What security measures are in place for PII/FTI data in Google Sheets?

8. **Error Recovery**: What happens if a sheet operation fails partway through? Is there rollback?

---

## File Structure Reference

```
backend/
├── app/
│   ├── routes/
│   │   ├── data_extraction_routes.py      # Main extraction endpoints
│   │   ├── job_routes.py                  # Batch job endpoints
│   │   ├── analysis_routes.py            # Analysis endpoints
│   │   ├── logiqs_fill_routes.py         # Logiqs upload endpoints
│   │   └── ...
│   ├── utils/
│   │   ├── at_parser_utils.py            # AT processing
│   │   ├── wi_parser_utils.py            # WI processing
│   │   ├── trt_parser_utils.py           # TRT processing
│   │   ├── roa_parser_utils.py           # ROA processing
│   │   ├── new_ti_utils.py               # TI processing (main)
│   │   ├── ti_populator.py               # TI processing (legacy)
│   │   ├── parser_utils.py               # Common parser utilities
│   │   ├── efficient_sheets_utils.py     # Batch sheet operations
│   │   ├── sheet_metadata_utils.py       # Sheet metadata management
│   │   ├── wi_to_ti_transfer.py          # WI-to-TI data transfer
│   │   ├── logiqs_fill.py                # Logiqs integration
│   │   └── pdf_utils.py                  # PDF generation
│   ├── services/
│   │   ├── at_service.py                 # AT service
│   │   ├── wi_service.py                 # WI service
│   │   └── ...
│   └── config.py                         # Configuration constants
```

---

## Next Steps for Reverse Engineering

1. **Extract Apps Script** from Google Sheets
2. **Document TI Template** structure
3. **Trace complete execution paths** for each document type
4. **Document all calculation formulas**
5. **Map all data transformations**
6. **Create sequence diagrams** for each workflow
7. **Document error handling** and recovery procedures
8. **Extract hardcoded values** and make configurable

---

**Generated**: 2025-01-27  
**Last Updated**: Extracted from codebase analysis  
**Status**: Complete extraction of backend code structure

