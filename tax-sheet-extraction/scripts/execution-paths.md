# Execution Paths - Complete Flow Traces

## Path 1: AT Extraction Flow

```
User Action: Click "Extract AT" button
    ↓
Frontend: GET /extract/at/tosheet/{case_id}?target_folder_id={folder_id}
    ↓
Backend: data_extraction_routes.py::fill_sheet_from_at_data()
    ├─> Authentication Check (@require_auth)
    ├─> Role Check (role_manager.get_role_for_email())
    ├─> Identity Switch (TI_Only → Service Account, else → User Email)
    └─> Dependency: at_raw_text_debug(case_id)
        ↓
    analysis_routes.py::at_raw_text_debug()
        ├─> Get cookies (get_cookies())
        ├─> at_service.py::parse_at_pdfs()
        │   ├─> Get AT files from Logiqs
        │   ├─> For each file:
        │   │   ├─> download_at_pdf(case_doc_id, case_id, cookies)
        │   │   ├─> extract_text_from_pdf(pdf_bytes)
        │   │   └─> extract_at_data(text)
        │   └─> Return all_at_data
        └─> Return raw_data_response
    ↓
Backend: at_parser_utils.py::create_and_fill_at_case_sheet()
    ├─> Phase 1: Pre-processing
    │   ├─> Filter documents by SSN (filter_documents_by_common_ssn())
    │   └─> Resolve duplicate filenames
    ├─> Phase 2: Google Workspace Setup
    │   └─> initialize_google_workspace()
    │       ├─> get_service_account_credentials(subject=user_email)
    │       ├─> build("drive", "v3", credentials=creds)
    │       ├─> build("sheets", "v4", credentials=creds)
    │       ├─> gspread.authorize(creds)
    │       ├─> find_or_create_folder(drive_svc, parent_folder_id, case_id)
    │       └─> find_or_create_spreadsheet(drive_svc, case_folder_id, "{case_id} ATs")
    ├─> Phase 3: Parse & Transform Data
    │   ├─> For each AT file:
    │   │   ├─> Extract transactions using regex
    │   │   ├─> LLM enhancement (if needed) - AT_LLM_ENHANCE_PROMPT
    │   │   └─> Build rows for sheet
    │   └─> Build summary rows
    ├─> Phase 4: Google Sheets Upload
    │   ├─> Open spreadsheet (gspread_client.open_by_key())
    │   ├─> Get existing worksheets
    │   ├─> Batch 1: Setup (clear existing, create new)
    │   │   ├─> build_clear_request() for each existing sheet
    │   │   ├─> build_create_request() for new sheets
    │   │   └─> batch_write(spreadsheet, setup_requests)
    │   ├─> Batch 2: Write Data
    │   │   ├─> build_write_request() for each sheet
    │   │   └─> batch_write(spreadsheet, writing_requests)
    │   └─> Cleanup (delete Sheet1 if exists)
    └─> Phase 5: Metadata Update
        └─> set_or_update_sheet_doc_ids(ws_handler, parsed_doc_ids)
    ↓
Return: (processed_files_list, spreadsheet_url, skipped_files_list, folder_url)
    ↓
Frontend: Display success message with spreadsheet link
```

---

## Path 2: WI Extraction Flow

```
User Action: Click "Extract WI" button
    ↓
Frontend: GET /extract/wi/tosheet/{case_id}?target_folder_id={folder_id}
    ↓
Backend: data_extraction_routes.py::fill_sheet_from_wi_data()
    ├─> Authentication Check
    ├─> Role Check
    └─> Dependency: get_raw_wi_text(case_id)
        ↓
    transcript_routes.py::get_raw_wi_text()
        ├─> Get cookies
        ├─> wi_service.py::parse_wi_pdfs()
        │   ├─> Get WI files from Logiqs
        │   ├─> For each file:
        │   │   ├─> download_wi_pdf(case_doc_id, case_id, cookies)
        │   │   ├─> extract_text_from_pdf(pdf_bytes)
        │   │   └─> Parse using patterns (form_patterns)
        │   └─> Return structured_data
        └─> Return raw_data_response
    ↓
Backend: wi_parser_utils.py::create_and_fill_wi_sheet_from_llm()
    ├─> Phase 1: Pre-processing
    │   ├─> Filter documents by SSN
    │   └─> Resolve duplicate filenames
    ├─> Phase 2: Google Workspace Setup
    │   └─> initialize_google_workspace() (same as AT)
    ├─> Phase 3: LLM Parsing
    │   ├─> For each WI file:
    │   │   ├─> Get structured text via LLM
    │   │   │   ├─> OpenAI GPT-4o-mini
    │   │   │   ├─> System Prompt: WI_LLM_SYSTEM_PROMPT
    │   │   │   ├─> User Prompt: WI_LLM_USER_PROMPT_TEMPLATE
    │   │   │   └─> Parse JSON response
    │   │   ├─> Extract forms and transactions
    │   │   └─> Build rows for sheet
    │   └─> Build summary rows
    ├─> Phase 4: Google Sheets Upload
    │   ├─> Batch setup (clear/create sheets)
    │   └─> Batch write (data to sheets)
    └─> Phase 5: Metadata Update
    ↓
Return: (processed_files_list, spreadsheet_url, skipped_files_list, folder_url)
```

**⚠️ PII/FTI Issue**: Raw text with SSNs, names, addresses sent to OpenAI in Phase 3.

---

## Path 3: TI Generation Flow

```
User Action: Click "Generate TI" button
    ↓
Frontend: GET /extract/ti/tosheet/{case_id}?target_folder_id={folder_id}
    ↓
Backend: data_extraction_routes.py::fill_sheet_from_ti_data()
    ├─> Authentication Check
    ├─> Role Check
    └─> new_ti_utils.py::create_ti_from_summary()
        ↓
    ├─> Phase 1: Prerequisites Check
    │   ├─> Check for AT sheets (in Hub folder)
    │   ├─> Check for WI sheets (in Hub folder)
    │   ├─> Check for TRT sheets (in Hub folder)
    │   └─> Validate prerequisites exist
    ├─> Phase 2: Find or Create TI Sheets
    │   ├─> PUBLIC folder: find_or_create_spreadsheet("{case_id} TI 7.3a")
    │   └─> HUB folder: find_or_create_spreadsheet("{case_id} TI 7.3a")
    ├─> Phase 3: Read Prerequisites
    │   ├─> Read AT sheets (AT Raw Data)
    │   ├─> Read WI sheets (WI Raw Data)
    │   ├─> Read TRT sheets (if available)
    │   ├─> Read ROA sheets (if available)
    │   └─> Cache all data
    ├─> Phase 4: Analyze Data
    │   ├─> Parse rules from AT data
    │   ├─> Calculate tax projections
    │   ├─> Identify split years
    │   ├─> Generate WI Raw Data tabs (00-25, 89-99)
    │   └─> Build comprehensive analysis
    ├─> Phase 5: Populate TI Sheet
    │   ├─> Write "Tax Investigation" tab
    │   ├─> Write "AT Raw Data" tab
    │   ├─> Write "WI Raw Data" tabs (multiple years)
    │   ├─> Write "Tax Projection" tab
    │   ├─> Write "Logiqs Upload" tab
    │   └─> Apply sheet protection
    ├─> Phase 6: WI-to-TI Transfer
    │   └─> perform_wi_to_ti_transfer(sh_ti, case_id)
    │       ├─> Read from "WI Raw Data XX" sheets
    │       ├─> Read from "Tax Investigation" sheet (lookup column)
    │       ├─> Match and transfer data
    │       └─> Write to "Tax Investigation" sheet (Q-T columns)
    └─> Phase 7: Finalize
        ├─> Set sheet metadata
        └─> Apply final protection
    ↓
Return: {
    "status": "OK" or "INCOMPLETE",
    "ti_spreadsheet_url": "...",
    "hub_ti_spreadsheet_url": "...",
    ...
}
```

---

## Path 4: Batch Job Flow

```
User Action: Click "Extract All" button
    ↓
Frontend: POST /jobs/start_extraction
    Body: {
        "case_id": "12345",
        "user_email": "user@example.com",
        "types": ["AT", "WI", "TRT", "TI"],
        "hub_folder_id": "...",
        "user_role": "Admin",
        "ti_config": {...}
    }
    ↓
Backend: job_routes.py::start_unified_job()
    ├─> create_job() - Generate job_id
    └─> BackgroundTasks.add_task(run_extraction_flow_sequentially, ...)
    ↓
Return: {"job_id": "abc123", "status": "Job started successfully."}
    ↓
Background: job_routes.py::run_extraction_flow_sequentially()
    ├─> If "AT" in types:
    │   ├─> at_raw_text_debug(case_id)
    │   └─> create_and_fill_at_case_sheet(...)
    ├─> If "WI" in types:
    │   ├─> get_raw_wi_text(case_id)
    │   └─> create_and_fill_wi_sheet_from_llm(...)
    ├─> If "TRT" in types:
    │   ├─> get_raw_trt_text(case_id)
    │   └─> create_and_fill_trt_sheet(...)
    ├─> If "ROA" in types:
    │   ├─> get_raw_roa_text(case_id)
    │   └─> create_and_fill_roa_sheet(...)
    ├─> If "TI" in types:
    │   └─> create_ti_from_summary(...)
    └─> update_job_status(job_id, "complete", final_report)
    ↓
Frontend: Poll GET /jobs/status/{job_id}
    ├─> If status == "processing": Continue polling
    ├─> If status == "complete": Display results
    └─> If status == "error": Display error
```

---

## Path 5: Logiqs Upload Flow

```
User Action: Click "Upload to Logiqs" button
    ↓
Frontend: POST /logiqs-fill/upload-from-drive
    Body: {
        "spreadsheet_id": "abc123...",
        "sheet_name": "Logiqs Upload",
        "create_task": true,
        "dry_run": false
    }
    ↓
Backend: logiqs_fill_routes.py::api_upload_from_drive()
    └─> logiqs_fill.py::upload_ti_from_drive()
        ↓
    ├─> Phase 1: Open Sheet
    │   ├─> _open_ws_force_logiqs_upload(spreadsheet_id)
    │   │   ├─> build_gspread_client()
    │   │   ├─> Extract spreadsheet ID from URL/folder
    │   │   └─> Open "Logiqs Upload" worksheet
    │   └─> Extract case_id from sheet
    ├─> Phase 2: Parse Sheet Data
    │   ├─> read_logiqs_upload(worksheet)
    │   │   ├─> Read all values (get_all_values())
    │   │   ├─> Parse primary table (Logiqs Field | Amount/Data)
    │   │   └─> Parse services table (if exists)
    │   └─> Return SheetData object
    ├─> Phase 3: Build Payloads
    │   ├─> Load name-to-ID mappings (number_to_name_mapping.json)
    │   ├─> Load service IDs (services.csv)
    │   ├─> build_updatecase_payload(case_id, sheet_data, service_ids, ...)
    │   │   ├─> Map services to IDs
    │   │   ├─> Map UDF fields (udf13, udf28, udf29, etc.)
    │   │   └─> Resolve agent names to IDs
    │   └─> build_task_payload(case_id, assigned_user_id)
    │       ├─> choose_task_user_id(sheet_data, ...)
    │       └─> build_task_subject(case_id, sheet_data)
    ├─> Phase 4: API Calls (if not dry_run)
    │   ├─> POST /UpdateCase/UpdateCase
    │   │   ├─> tps_post("UpdateCase/UpdateCase", updatecase_payload)
    │   │   └─> Handle "All services are assigned" error (retry without services)
    │   └─> POST /Task/Task (if create_task)
    │       └─> tps_post("Task/Task", task_payload)
    └─> Phase 5: Return Results
        └─> Return summary with humanized view
    ↓
Return: {
    "status": "accepted",
    "spreadsheet_id": "...",
    "summary": {
        "UpdateCaseRequest": {...},
        "TaskRequest": {...},
        "UpdateCaseResponse": {...},
        "TaskResponse": {...},
        "Summary": {...}
    }
}
```

---

## Sequence Diagrams

### AT Extraction Sequence

```mermaid
sequenceDiagram
    participant User
    participant Frontend
    participant Backend
    participant Logiqs
    participant GoogleSheets
    participant OpenAI
    
    User->>Frontend: Click "Extract AT"
    Frontend->>Backend: GET /extract/at/tosheet/{case_id}
    Backend->>Backend: Authenticate & Check Role
    Backend->>Logiqs: Get AT files
    Logiqs-->>Backend: AT file list
    Backend->>Logiqs: Download PDF for each file
    Logiqs-->>Backend: PDF bytes
    Backend->>Backend: Extract text from PDF
    Backend->>Backend: Parse AT data (regex)
    Backend->>OpenAI: Enhance transactions (LLM)
    OpenAI-->>Backend: Enhanced data
    Backend->>GoogleSheets: Create/Find spreadsheet
    GoogleSheets-->>Backend: Spreadsheet ID
    Backend->>GoogleSheets: Batch clear/create sheets
    Backend->>GoogleSheets: Batch write data
    GoogleSheets-->>Backend: Success
    Backend->>Backend: Update metadata
    Backend-->>Frontend: Success response
    Frontend-->>User: Display success with link
```

### TI Generation Sequence

```mermaid
sequenceDiagram
    participant User
    participant Frontend
    participant Backend
    participant GoogleSheets
    participant ATSheet
    participant WISheet
    participant TISheet
    
    User->>Frontend: Click "Generate TI"
    Frontend->>Backend: GET /extract/ti/tosheet/{case_id}
    Backend->>Backend: Authenticate & Check Role
    Backend->>GoogleSheets: Check prerequisites
    GoogleSheets-->>Backend: AT/WI/TRT sheets exist
    Backend->>GoogleSheets: Create/Find TI sheets (PUBLIC & HUB)
    GoogleSheets-->>Backend: TI Spreadsheet IDs
    Backend->>ATSheet: Read AT Raw Data
    ATSheet-->>Backend: AT data
    Backend->>WISheet: Read WI Raw Data
    WISheet-->>Backend: WI data
    Backend->>Backend: Analyze & Calculate projections
    Backend->>TISheet: Write Tax Investigation tab
    Backend->>TISheet: Write AT Raw Data tab
    Backend->>TISheet: Write WI Raw Data tabs (multiple)
    Backend->>TISheet: Write Tax Projection tab
    Backend->>TISheet: Write Logiqs Upload tab
    Backend->>TISheet: Apply protection
    Backend->>TISheet: WI-to-TI transfer
    Backend-->>Frontend: Success response
    Frontend-->>User: Display success with links
```

---

## Parallel Operations

### Batch Operations in Google Sheets

The system uses batch operations to minimize API calls:

1. **Setup Batch**: Clear existing sheets + Create new sheets (single API call)
2. **Write Batch**: Write all data to all sheets (single API call)
3. **Protection Batch**: Protect all sheets (single API call)

This reduces API calls from O(n) per sheet to O(1) per operation type.

---

## Error Handling Flow

```
Operation
    ↓
Try:
    └─> Execute operation
        ↓
    Success → Return result
        ↓
Catch GoogleAuthError:
    └─> Return 403 Forbidden
        ↓
Catch GoogleDriveError:
    └─> Return 500 (Drive Error)
        ↓
Catch GoogleSheetsError:
    ├─> If rate limit (429):
    │   └─> Return 429 Too Many Requests
    └─> Else:
        └─> Return 500 (Sheets Error)
        ↓
Catch SheetCreationError:
    └─> Return 500 (Sheet Creation Error)
        ↓
Catch Exception:
    └─> Log error → Return 500 (Unexpected Error)
```

---

## Performance Optimizations

1. **Batch API Calls**: Group operations to minimize API calls
2. **Caching**: Cache Google clients per process
3. **Resilient Retries**: Retry logic for transient failures
4. **Parallel Processing**: Background jobs for long operations
5. **SSN Filtering**: Early filtering to reduce processing

---

## Data Dependencies

### TI Generation Requires:
- AT sheets (in Hub folder)
- WI sheets (in Hub folder)
- TRT sheets (optional, in Hub folder)

### Logiqs Upload Requires:
- TI sheet with "Logiqs Upload" tab populated
- Case ID must exist in Logiqs

### Analysis Endpoints Require:
- Parsed data from Logiqs (no sheets required)

