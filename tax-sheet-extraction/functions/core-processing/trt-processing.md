# TRT (Tax Return Transcript) Processing

## Function: `create_and_fill_trt_sheet()`

**File**: `backend/app/utils/trt_parser_utils.py:740`

**Purpose**: Parse Tax Return Transcript PDFs using regex and populate Google Sheets.

### Flow

1. **Pre-processing**
   - Filter documents by SSN
   - Resolve duplicate filenames

2. **Google Workspace Setup**
   - Initialize Google Workspace
   - Create/find spreadsheet: `{case_id} TRTs`

3. **Regex Parsing**
   - Extract text from PDFs
   - Parse using regex patterns
   - LLM cleaning for data quality (optional)

4. **Sheet Population**
   - Create per-file tabs
   - Create "TRT Summary" tab
   - Handle NRF (No Return Filed) cases
   - Batch write all data

5. **Metadata Update**
   - Update parsed document IDs

### Key Functions

- `extract_trt_data(text)` - Regex-based extraction
- `get_raw_trt_text(case_id)` - Get raw TRT data from Logiqs
- `download_trt_pdf()` - Download PDF (if needed)

### LLM Cleaning (Optional)

**Model**: `gpt-4o-mini`

**Purpose**: Clean parsed rows to remove duplicates, junk lines, invalid data

**Policy**: `TRT_LLM_CLEANING_POLICY`
- Drop duplicates
- Remove header rows in General info
- Drop junk/path lines
- Preserve acronyms
- Keep allowed subheadings

### Sheet Structure

**Headers**: Response Date, Form Number, Tax Period Ending, Primary SSN, Spouse SSN, Type, Category, Sub Category, Data

**Tabs**:
- One tab per TRT PDF file
- One "TRT Summary" tab with aggregated data
- NRF tab for "No Return Filed" cases

### Category Rules

**Major Headers**: Form, Schedule

**Subheaders Whitelist**: Income, Expenses, Summary, Cost of Goods Sold, Adjustments to Income, Tax and Credits, Other Taxes, Payments, Refund or Amount Owed, etc.

