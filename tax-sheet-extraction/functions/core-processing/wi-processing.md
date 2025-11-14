# WI (Wage & Income) Processing

## Function: `create_and_fill_wi_sheet_from_llm()`

**File**: `backend/app/utils/wi_parser_utils.py:584`

**Purpose**: Parse Wage & Income transcripts using LLM and populate Google Sheets.

### Flow

1. **Pre-processing**
   - Filter documents by SSN
   - Resolve duplicate filenames

2. **Google Workspace Setup**
   - Initialize Google Workspace
   - Create/find spreadsheet: `{case_id} WIs`

3. **LLM Parsing** (Main Processing)
   - For each WI file:
     - Get structured text via OpenAI GPT-4o-mini
     - Parse JSON response
     - Extract forms and transactions
     - Build rows for sheet

4. **Sheet Population**
   - Create per-file tabs
   - Create "WI Summary" tab
   - Batch write all data

5. **Metadata Update**
   - Update parsed document IDs

### Key Functions

- `get_structured_text(raw_text, file_name)` - LLM-driven extraction
- `parse_wi_pdfs(wi_files, cookies, case_id)` - Main parsing function
- `download_wi_pdf(case_doc_id, case_id, cookies)` - Download PDF

### LLM Configuration

**Model**: `gpt-4o-mini`

**System Prompt**: `WI_LLM_SYSTEM_PROMPT`
- Extract ALL information
- Format as key-value pairs
- Group names and addresses
- Preserve form headers exactly

**User Prompt**: `WI_LLM_USER_PROMPT_TEMPLATE`
- Includes full document text
- ⚠️ **CRITICAL PII/FTI ISSUE**: Full document with SSNs, names, addresses sent to OpenAI

### Sheet Structure

**Headers**: Period, ID, Request Date, Response Date, Tracking Number, Form Type, Issuer ID, Issuer Detail, Issuer Info, Recipient ID, Recipient Detail, Recipient Info, Code, Description, Amount

**Tabs**:
- One tab per WI PDF file
- One "WI Summary" tab with aggregated data

### Form Patterns

**File**: `backend/app/utils/wi_patterns.py`

**Purpose**: Regex patterns for form-specific extraction (W-2, 1099s, etc.)

**Calculation Logic**: Form-specific income/withholding calculations

### ⚠️ PII/FTI Compliance Issue

**Location**: `backend/app/utils/wi_parser_utils.py:124-166`

**Problem**: Full document text (with SSNs, names, addresses, income) sent to OpenAI

**Solution Needed**: Tokenization before LLM calls

