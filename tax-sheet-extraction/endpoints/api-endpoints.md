# API Endpoints Documentation

## Data Extraction Endpoints

### 1. Extract AT (Account Transcript) to Sheet

**Endpoint**: `GET /extract/at/tosheet/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:54`

**Purpose**: Extracts Account Transcript data from Logiqs, parses it, and populates a Google Sheet.

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation
- `target_folder_id` (query): Google Drive folder ID where sheet should be created

**Triggers**: User action via frontend

**Google Sheets Interaction**:
- Creates or finds: `{case_id} ATs` spreadsheet
- Creates per-file tabs for each AT PDF
- Creates `AT Summary` tab with aggregated data
- Uses folder: `ADMIN_TRA_FOLDER_ID` (Hub folder)

**Dependencies**:
- `at_raw_text_debug()` - Gets raw AT text from Logiqs
- `create_and_fill_at_case_sheet()` - Main processing function
- Google Sheets API v4
- Google Drive API v3

**Returns**:
```json
{
  "status": "success",
  "case_id": "12345",
  "message": "Successfully processed 5 files and updated the sheet.",
  "processed_files": ["file1.pdf", "file2.pdf", ...],
  "spreadsheet_url": "https://docs.google.com/spreadsheets/d/...",
  "skipped_files": [],
  "folder_url": "https://drive.google.com/drive/folders/..."
}
```

**Error Handling**:
- 403: Google Authentication Failed
- 500: Google Drive Error, Sheet Creation Error, or unexpected error

---

### 2. Extract WI (Wage & Income) to Sheet

**Endpoint**: `GET /extract/wi/tosheet/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:263`

**Purpose**: Extracts Wage & Income transcript data using LLM parsing and populates a Google Sheet.

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation
- `target_folder_id` (query): Google Drive folder ID where sheet should be created

**Triggers**: User action via frontend

**Google Sheets Interaction**:
- Creates or finds: `{case_id} WIs` spreadsheet
- Creates per-file tabs for each WI PDF
- Creates `WI Summary` tab with aggregated data
- Uses folder: `ADMIN_TRA_FOLDER_ID` (Hub folder)

**Dependencies**:
- `get_raw_wi_text()` - Gets raw WI text from Logiqs
- `create_and_fill_wi_sheet_from_llm()` - LLM-driven WI processing
- OpenAI GPT-4o-mini for parsing
- Google Sheets API v4

**Returns**: Same structure as AT endpoint

**Error Handling**:
- 429: Google Sheets API rate limit exceeded
- 403: Google Authentication Failed
- 500: Google Drive Error, Sheet Creation Error

---

### 3. Extract TRT (Tax Return Transcript) to Sheet

**Endpoint**: `GET /extract/trt/tosheet/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:353`

**Purpose**: Extracts Tax Return Transcript data using regex parsing and populates a Google Sheet.

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation
- `target_folder_id` (query): Google Drive folder ID where sheet should be created

**Triggers**: User action via frontend

**Google Sheets Interaction**:
- Creates or finds: `{case_id} TRTs` spreadsheet
- Creates per-file tabs for each TRT PDF
- Creates `TRT Summary` tab with aggregated data
- Uses folder: `ADMIN_TRA_FOLDER_ID` (Hub folder)

**Dependencies**:
- `get_raw_trt_text()` - Gets raw TRT text from Logiqs
- `create_and_fill_trt_sheet()` - Regex-driven TRT processing
- Google Sheets API v4

**Returns**: Same structure as AT endpoint

**Error Handling**: Same as WI endpoint

---

### 4. Generate TI (Tax Investigation) Sheet

**Endpoint**: `GET /extract/ti/tosheet/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:427`

**Purpose**: Generates comprehensive Tax Investigation sheet from AT/WI/TRT data.

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation
- `target_folder_id` (query): Google Drive folder ID (optional, defaults to TRA_FOLDER_ID)

**Triggers**: User action via frontend

**Google Sheets Interaction**:
- Creates or finds: `{case_id} TI 7.3a` spreadsheet in PUBLIC folder
- Creates or finds: `{case_id} TI 7.3a` spreadsheet in HUB folder (admin)
- Reads from existing AT/WI/TRT sheets
- Creates multiple tabs:
  - `Tax Investigation` (main tab)
  - `AT Raw Data`
  - `WI Raw Data` (and `WI Raw Data 00-25` per year)
  - `Tax Projection`
  - `Logiqs Upload`
- Uses folders: Both `TRA_FOLDER_ID` (public) and `ADMIN_TRA_FOLDER_ID` (hub)

**Dependencies**:
- `create_ti_from_summary()` - Main TI generation function
- Existing AT/WI/TRT sheets (prerequisites)
- Google Sheets API v4
- Complex tax projection calculations

**Returns**:
```json
{
  "status": "OK" or "INCOMPLETE",
  "case_id": "12345",
  "spreadsheet_url": "https://docs.google.com/spreadsheets/d/...",
  "folder_url": "https://drive.google.com/drive/folders/...",
  "hub_spreadsheet_url": "https://docs.google.com/spreadsheets/d/...",
  "hub_folder_url": "https://drive.google.com/drive/folders/...",
  "irs_status": "success" or "error",
  "irs_error": "error message if any"
}
```

**Error Handling**: Same as other endpoints

---

### 5. Check Files Status

**Endpoint**: `GET /extract/check_files/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:166`

**Purpose**: Checks which files and sheets exist for a case, returns missing years.

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation

**Triggers**: User action via frontend (before extraction)

**Google Sheets Interaction**:
- Searches for existing spreadsheets in Hub folder
- Checks for parsed document IDs in sheet metadata
- Does NOT modify sheets (read-only)

**Returns**:
```json
{
  "at": {
    "new_ids": ["doc1", "doc2"],
    "parsed_ids": ["doc3"],
    "spreadsheet_url": "https://...",
    "folder_url": "https://...",
    "missing_years": ["2020", "2021"]
  },
  "wi": { ... },
  "trt": { ... },
  "roa": { ... },
  "ti": {
    "spreadsheet_url": "https://...",
    "folder_url": "https://..."
  },
  "permissions": {
    "role": "Admin",
    "operations": ["EXTRACT_ALL"],
    "ui_flags": {
      "can_select_at": true,
      "can_select_wi": true,
      ...
    }
  },
  "target_folder_id": "..."
}
```

---

### 6. Check TI Only

**Endpoint**: `GET /extract/ti/check/{case_id}`

**File**: `backend/app/routes/data_extraction_routes.py:147`

**Purpose**: Lightweight check for TI sheet only (without AT/WI/TRT checks).

**Parameters**:
- `case_id` (path): Case ID string
- `X-User-Email` (header): User email for Google Drive impersonation

**Returns**: Same as `check_files` but only TI data

---

## Batch Job Endpoints

### 7. Start Extraction Job

**Endpoint**: `POST /jobs/start_extraction`

**File**: `backend/app/routes/job_routes.py:212`

**Purpose**: Starts a background job to process multiple extraction types in sequence.

**Parameters** (JSON body):
```json
{
  "case_id": "12345",
  "user_email": "user@example.com",
  "types": ["AT", "WI", "TRT", "TI"],
  "hub_folder_id": "...",
  "user_role": "Admin",
  "ti_config": {
    "read_names": ["aTI 2.2.3"],
    "write_name": "aTI 2.2.3",
    "TEMPLATE_ID": "..."
  }
}
```

**Triggers**: User action via frontend

**Processing Flow**:
1. AT extraction (if requested)
2. WI extraction (if requested)
3. TRT extraction (if requested)
4. ROA extraction (if requested)
5. TI generation (if requested)

**Returns**:
```json
{
  "job_id": "abc123",
  "status": "Job started successfully."
}
```

**Job Status**: Poll `/jobs/status/{job_id}` for progress

---

### 8. Get Job Status

**Endpoint**: `GET /jobs/status/{job_id}`

**File**: `backend/app/routes/job_routes.py:230`

**Purpose**: Gets the status of a background extraction job.

**Parameters**:
- `job_id` (path): Job ID returned from start_extraction

**Returns**:
```json
{
  "job_id": "abc123",
  "status": "complete" | "processing" | "error",
  "result": {
    "caseId": "12345",
    "processed_sheets": [
      {
        "type": "AT",
        "processed_files": [...],
        "spreadsheetUrl": "https://...",
        "folder_url": "https://..."
      },
      ...
    ],
    "failed_extractions": [],
    "hub_folder_url": "https://..."
  }
}
```

---

## Analysis Endpoints

### 9. WI Analysis

**Endpoint**: `GET /analysis/wi/{case_id}`

**File**: `backend/app/routes/analysis_routes.py:75`

**Purpose**: Get parsed and aggregated WI data for analysis.

**Parameters**:
- `case_id` (path): Case ID string
- `include_tps_analysis` (query, optional): Include TP/S analysis
- `filing_status` (query, optional): Filing status for TP/S analysis

**Returns**: `WIAnalysisResponse` with parsed WI data, summary statistics, trends

---

### 10. Comprehensive Analysis

**Endpoint**: `GET /analysis/comprehensive/{case_id}`

**File**: `backend/app/routes/analysis_routes.py:162`

**Purpose**: Get comprehensive analysis combining WI, AT, and other data.

**Parameters**: Same as WI Analysis

**Returns**: `ComprehensiveAnalysisResponse` with:
- Income trends
- Filing patterns
- Recommendations

---

### 11. Pricing Model

**Endpoint**: `GET /analysis/pricing-model/{case_id}`

**File**: `backend/app/routes/analysis_routes.py:341`

**Purpose**: Get pricing model and recommendations.

**Status**: ⚠️ **Currently returns placeholder** - to be implemented

**Returns**: `PricingModelResponse` (placeholder)

---

## Logiqs Integration Endpoints

### 12. Upload TI from Drive

**Endpoint**: `POST /logiqs-fill/upload-from-drive`

**File**: `backend/app/routes/logiqs_fill_routes.py:34`

**Purpose**: Reads "Logiqs Upload" tab from TI sheet and uploads to Logiqs TPS API.

**Parameters** (JSON body):
```json
{
  "spreadsheet_id": "abc123...",
  "spreadsheet_url": "https://...",
  "sheet_name": "Logiqs Upload",
  "mapping_path": null,
  "create_invoice": false,
  "create_task": true,
  "dry_run": false
}
```

**Triggers**: User action via frontend (after TI sheet is complete)

**Google Sheets Interaction**:
- Reads from "Logiqs Upload" tab in TI spreadsheet
- Maps sheet data to Logiqs UpdateCase API format
- Does NOT modify Google Sheets (read-only)

**External API Calls**:
- `POST /UpdateCase/UpdateCase` - Update case data
- `POST /Task/Task` - Create task (if create_task=true)

**Returns**:
```json
{
  "status": "accepted",
  "spreadsheet_id": "abc123...",
  "dry_run": false,
  "summary": {
    "CaseID": 12345,
    "UpdateCaseRequest": {...},
    "TaskRequest": {...},
    "UpdateCaseResponse": {...},
    "TaskResponse": {...},
    "Summary": {
      "total_rows": 1,
      "succeeded": 1,
      "failed": 0
    }
  }
}
```

---

### 13. Upload Rows to Logiqs

**Endpoint**: `POST /logiqs-fill/upload-rows`

**File**: `backend/app/routes/logiqs_fill_routes.py:70`

**Purpose**: Upload provided rows directly to Logiqs (not from Google Sheets).

**Parameters** (JSON body):
```json
{
  "rows": [
    {
      "CaseID": 12345,
      "TI Rep": "...",
      "Tax Liability": "$1000",
      ...
    }
  ],
  "create_invoice": false,
  "create_task": true,
  "dry_run": false
}
```

**Returns**: Summary with success/failure counts

---

## Other Endpoints

### 14. Calculate Disposable Income

**Endpoint**: `GET /disposable-income/case/{case_id}`

**File**: `backend/app/routes/disposable_income_routes.py:34`

**Purpose**: Calculate disposable income for a case using IRS standards.

**Returns**: `DisposableIncomeResponse` with:
- Monthly income
- Allowable expenses
- Disposable income
- Detailed breakdown

---

### 15. Get IRS Standards

**Endpoint**: `GET /irs-standards/case/{case_id}`

**File**: `backend/app/routes/irs_standards_routes.py`

**Purpose**: Get IRS collection financial standards for a case.

**Returns**: IRS standards data (food, housing, transportation, etc.)

---

## Authentication & Authorization

All endpoints require:
1. **Layer 1**: `@require_auth` decorator - Checks backend is logged into company portal
2. **Layer 2**: `X-API-Key` header - Client API key validation
3. **Role-Based Access**: Some endpoints check user role (e.g., `TI_Only` vs `Admin`)

**Role Management**: `backend/app/utils/rbac.py`

---

## Error Responses

All endpoints follow consistent error response format:

```json
{
  "detail": "Error message description"
}
```

**Common Status Codes**:
- `200`: Success
- `400`: Bad Request (invalid parameters)
- `401`: Unauthorized (missing/invalid auth)
- `403`: Forbidden (Google auth failed)
- `429`: Too Many Requests (Google Sheets rate limit)
- `500`: Internal Server Error

---

## Rate Limiting

- **Google Sheets API**: Handled with retry logic and batch operations
- **OpenAI API**: No explicit rate limiting in code (may need to add)
- **Logiqs TPS API**: No explicit rate limiting in code

---

## Webhooks

**None found** - All processing is synchronous or background job-based.

---

## GraphQL

**None found** - API uses REST only.

