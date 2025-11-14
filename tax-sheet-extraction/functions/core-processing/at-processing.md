# AT (Account Transcript) Processing

## Function: `create_and_fill_at_case_sheet()`

**File**: `backend/app/utils/at_parser_utils.py`

**Purpose**: Parse Account Transcript PDFs and populate Google Sheets with structured data.

### Flow

1. **Pre-processing**
   - Filter documents by SSN (`filter_documents_by_common_ssn()`)
   - Resolve duplicate filenames
   - Group by tax period

2. **Google Workspace Setup**
   - Initialize Google Workspace (`initialize_google_workspace()`)
   - Create/find case folder
   - Create/find spreadsheet: `{case_id} ATs`

3. **Data Parsing**
   - Extract text from PDFs
   - Parse transactions using regex patterns
   - LLM enhancement for complex transactions (if needed)
   - Build structured data rows

4. **Sheet Population**
   - Create per-file tabs
   - Create "AT Summary" tab
   - Batch write all data

5. **Metadata Update**
   - Update parsed document IDs in sheet metadata

### Key Functions

- `extract_at_data(text)` - Regex-based extraction
- `at_raw_text_debug(case_id)` - Get raw AT data from Logiqs
- `download_at_pdf(case_doc_id, case_id, cookies)` - Download PDF from Logiqs

### Sheet Structure

**Headers**: Response Date, Form, Period, Primary, Secondary, Code, Explanation, Date, Data

**Tabs**: 
- One tab per AT PDF file
- One "AT Summary" tab with aggregated data

### LLM Enhancement

**Model**: `gpt-3.5-turbo-1106`

**Prompt**: `AT_LLM_ENHANCE_PROMPT_TEMPLATE`

**Purpose**: Enhance transaction parsing when regex fails or data is complex.

**⚠️ PII/FTI Issue**: Transaction data may contain PII/FTI when sent to OpenAI.

