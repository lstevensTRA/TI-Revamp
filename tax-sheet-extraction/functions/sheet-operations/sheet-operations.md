# Google Sheets Operations

## Core Operations

### 1. Initialize Google Workspace

**Function**: `initialize_google_workspace()`

**File**: `backend/app/utils/parser_utils.py:576`

**Purpose**: Single function to handle all Google setup.

**Returns**: `GoogleWorkspaceHandler` with:
- `drive_service` - Google Drive API client
- `sheets_service` - Google Sheets API v4 client
- `gspread_client` - gspread client
- `case_folder_id` - Case folder ID
- `case_folder_url` - Case folder URL
- `spreadsheet_id` - Spreadsheet ID
- `spreadsheet_url` - Spreadsheet URL
- `new_sheet_created` - Boolean if sheet was newly created

**Flow**:
1. Authenticate with service account
2. Build Drive and Sheets API clients
3. Find or create case folder
4. Find or create spreadsheet
5. Return handler object

---

### 2. Find or Create Spreadsheet

**Function**: `find_or_create_spreadsheet()`

**File**: `backend/app/utils/parser_utils.py:533`

**Purpose**: Find existing spreadsheet or create new one.

**Parameters**:
- `drive_service` - Google Drive API client
- `parent_folder_id` - Parent folder ID
- `sheet_name` - Name of spreadsheet
- `case_id` - Case ID (optional)

**Returns**: `(spreadsheet_id, spreadsheet_url, is_new)`

**Logic**:
1. Search for existing spreadsheet in folder
2. If found, return existing ID
3. If not found, create new spreadsheet
4. Return new ID and URL

---

### 3. Batch Write Operations

**Function**: `batch_write()`

**File**: `backend/app/utils/efficient_sheets_utils.py`

**Purpose**: Execute batch operations on Google Sheets.

**Operations Supported**:
- Clear ranges
- Write values
- Update sheet properties
- Create sheets
- Delete sheets
- Protect ranges

**Batching**:
- Groups operations into batches
- Uses `spreadsheets.batchUpdate` for structure operations
- Uses `spreadsheets.values.batchUpdate` for value operations
- Optimizes API calls to minimize quota usage

---

### 4. Build Write Request

**Function**: `build_write_request()`

**File**: `backend/app/utils/efficient_sheets_utils.py`

**Purpose**: Build a write request for batch operations.

**Parameters**:
- `worksheet` - gspread Worksheet object
- `range_name` - Range to write (e.g., "A1:Z100")
- `values` - 2D array of values

**Returns**: Request dict for batchUpdate

---

### 5. Build Clear Request

**Function**: `build_clear_request()`

**File**: `backend/app/utils/efficient_sheets_utils.py`

**Purpose**: Build a clear request for batch operations.

**Parameters**:
- `worksheet` - gspread Worksheet object
- `range_name` - Optional range (if None, clears entire sheet)

**Returns**: Request dict for batchUpdate

---

## Sheet Protection

### Protect WI Tabs

**Function**: `_clear_and_protect_all_wi_tabs_in_batch_fast()`

**File**: `backend/app/utils/new_ti_utils.py:410`

**Purpose**: Protect all WI Raw Data tabs from accidental edits.

**Process**:
1. Identify all WI Raw Data tabs
2. Build protection requests for ranges A:I
3. Add version metadata
4. Execute batch protection

**Protection**:
- Protects columns A through I
- Allows specific editor (usually service account)
- Adds version metadata for tracking

---

## Sheet Metadata

### Set Parsed Document IDs

**Function**: `set_or_update_sheet_doc_ids()`

**File**: `backend/app/utils/sheet_metadata_utils.py`

**Purpose**: Store parsed document IDs in sheet metadata.

**Purpose**: Track which documents have been parsed to avoid re-parsing.

**Metadata Type**: Developer metadata

**Key**: `parsed_doc_ids`

**Value**: JSON array of document IDs

---

### Get Parsed Document IDs

**Function**: `get_parsed_doc_ids()`

**File**: `backend/app/utils/sheet_metadata_utils.py:39`

**Purpose**: Retrieve parsed document IDs from sheet metadata.

**Returns**: List of document IDs that have been parsed

---

### Check Files Status

**Function**: `check_files()`

**File**: `backend/app/utils/sheet_metadata_utils.py`

**Purpose**: Check which files exist and which have been parsed.

**Returns**: Dict with:
- `new_ids` - New document IDs not yet parsed
- `parsed_ids` - Document IDs already parsed
- `spreadsheet_url` - URL of spreadsheet
- `folder_url` - URL of folder
- `missing_years` - Years that are missing

---

## Batch Operations Strategy

### Setup Batch

**Purpose**: Clear existing sheets and create new ones.

**Operations**:
1. Clear existing worksheets (if they exist)
2. Create new worksheets
3. Delete default "Sheet1" if other sheets exist

**Single API Call**: All operations in one `batchUpdate` call

---

### Write Batch

**Purpose**: Write all data to all sheets.

**Operations**:
1. Write headers to each sheet
2. Write data rows to each sheet

**Optimization**: Group all write operations into one `values.batchUpdate` call

---

### Protection Batch

**Purpose**: Protect sheets from accidental edits.

**Operations**:
1. Protect specific ranges
2. Set editor permissions
3. Add version metadata

**Single API Call**: All protection in one `batchUpdate` call

---

## Error Handling

### Resilient Operations

**Function**: `run_resiliently()`

**File**: `backend/app/utils/parser_utils.py`

**Purpose**: Retry operations with exponential backoff.

**Features**:
- Automatic retry on transient errors
- Exponential backoff
- Maximum retry attempts
- Error logging

**Used For**: All Google API calls

---

### Rate Limiting

**Handling**:
- Batch operations to minimize API calls
- Exponential backoff on 429 errors
- Cache service clients per process

**Rate Limits**:
- Sheets API: 100 requests per 100 seconds per user
- Drive API: 1000 requests per 100 seconds per user

---

## Sheet Structure Operations

### Create Worksheet

**Operation**: `addSheet`

**Properties**:
- `title` - Worksheet name
- `rowCount` - Number of rows
- `columnCount` - Number of columns

---

### Delete Worksheet

**Operation**: `deleteSheet`

**Properties**:
- `sheetId` - ID of sheet to delete

---

### Update Sheet Properties

**Operation**: `updateSheetProperties`

**Properties**:
- `sheetId` - ID of sheet
- `title` - New title (optional)
- `hidden` - Hide/show (optional)

---

### Clear Range

**Operation**: `clear`

**Properties**:
- `range` - Range to clear (e.g., "Sheet1!A1:Z100")

---

## Performance Optimizations

1. **Batch Operations**: Group multiple operations into single API calls
2. **Service Caching**: Cache Google API clients per process
3. **Resilient Retries**: Automatic retry on transient errors
4. **Parallel Processing**: Background jobs for long operations

---

## Common Patterns

### Pattern: Create Sheet with Data

```python
# 1. Setup
setup_requests = [
    {"addSheet": {"properties": {"title": "My Sheet"}}}
]
batch_write(spreadsheet, setup_requests)

# 2. Write
writing_requests = [
    build_write_request(worksheet, "A1", [headers] + data_rows)
]
batch_write(spreadsheet, writing_requests)
```

### Pattern: Clear and Recreate

```python
# 1. Clear existing
clear_requests = [build_clear_request(existing_worksheet)]
batch_write(spreadsheet, clear_requests)

# 2. Write new data
write_requests = [build_write_request(worksheet, "A1", new_data)]
batch_write(spreadsheet, write_requests)
```

