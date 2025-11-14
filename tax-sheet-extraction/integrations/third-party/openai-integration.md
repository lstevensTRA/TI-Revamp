# OpenAI API Integration

## Overview

The system uses OpenAI GPT models for LLM-driven parsing and enhancement.

**Models Used**:
- `gpt-4o-mini` - WI parsing, TRT cleaning
- `gpt-3.5-turbo-1106` - AT enhancement

**Library**: `openai` (AsyncOpenAI)

**Authentication**: API Key

---

## ⚠️ CRITICAL PII/FTI COMPLIANCE ISSUE

**Status**: **NOT COMPLIANT** with IRS Publication 4557

**Problem**: Full tax documents with SSNs, names, addresses, and income are sent to OpenAI.

**Impact**: Every tax transcript processed is sent in full to OpenAI's servers.

**Solution Needed**: Tokenization/masking before LLM calls.

See: `backend/PII_FTI_COMPLIANCE_ANALYSIS.md` for detailed analysis.

---

## API Usage

### Chat Completions

**Endpoint**: `chat.completions.create`

**Model**: `gpt-4o-mini` or `gpt-3.5-turbo-1106`

**Usage**:
```python
from openai import AsyncOpenAI

client = AsyncOpenAI(api_key=os.getenv("OPENAI_API_KEY"))

response = await client.chat.completions.create(
    model="gpt-4o-mini",
    messages=[
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": user_prompt}
    ],
    temperature=0.7,
    response_format={"type": "json_object"}  # For structured output
)
```

---

## LLM Applications

### 1. WI (Wage & Income) Parsing

**Function**: `get_structured_text()`

**File**: `backend/app/utils/wi_parser_utils.py`

**Model**: `gpt-4o-mini`

**System Prompt**: `WI_LLM_SYSTEM_PROMPT`
- Extract ALL information
- Format as key-value pairs
- Group names and addresses
- Preserve form headers exactly

**User Prompt**: `WI_LLM_USER_PROMPT_TEMPLATE`
- Includes full document text
- ⚠️ **Contains full PII/FTI**

**Output**: Structured JSON with forms and transactions

---

### 2. AT (Account Transcript) Enhancement

**Function**: AT transaction enhancement

**File**: `backend/app/utils/at_parser_utils.py`

**Model**: `gpt-3.5-turbo-1106`

**System Prompt**: `AT_LLM_ENHANCE_PROMPT_TEMPLATE`
- Extract structured transaction rows
- Identify Code, Explanation, Date, Data
- Handle complex multi-transaction rows

**Purpose**: Enhance transaction parsing when regex fails

**⚠️ PII/FTI Issue**: Transaction data may contain PII/FTI

---

### 3. TRT (Tax Return Transcript) Cleaning

**Function**: TRT row cleaning

**File**: `backend/app/utils/trt_parser_utils.py`

**Model**: `gpt-4o-mini`

**System Prompt**: `TRT_LLM_CLEANING_POLICY`
- Clean parsed rows
- Remove duplicates
- Drop junk lines
- Preserve valid data

**Purpose**: Clean and validate parsed TRT data

---

## Configuration

### API Key

**Environment Variable**: `OPENAI_API_KEY`

**Format**: `sk-proj-...` or `sk-...`

**Location**: `backend/app/config.py`

### Model Configuration

**File**: `backend/app/config.py`

```python
LLM_MODELS = {
    "WI_PARSER": "gpt-4o-mini",
    "AT_ENHANCER": "gpt-3.5-turbo-1106",
    "TRT_CLEANER": "gpt-4o-mini",
    "LANGCHAIN_DEFAULT": "gpt-4o-mini",
}
```

---

## Client Initialization

### Shared Client

**Function**: `get_shared_openai_client()`

**File**: `backend/app/utils/clients.py` (assumed)

**Purpose**: Create shared OpenAI client instance

**Usage**: Singleton pattern for client reuse

---

## Prompt Templates

### WI System Prompt

**File**: `backend/app/config.py:279`

**Key Points**:
- Extract ALL information
- Format as key-value pairs
- Preserve form headers exactly
- Group names and addresses

### WI User Prompt Template

**File**: `backend/app/config.py:302`

**Variables**:
- `{file_name}` - File name
- `{raw_text}` - Full document text (⚠️ contains PII/FTI)

### AT Enhancement Prompt

**File**: `backend/app/config.py:254`

**Purpose**: Extract structured transactions from text

**Example**: Included in prompt template

---

## Error Handling

### API Errors

**Handling**:
- Log error details
- Return error to caller
- Retry on transient errors (if implemented)

### Rate Limiting

**Handling**: 
- No explicit rate limiting in code
- May need to add retry logic

---

## Tokenization (Recommended)

### Current State

**Status**: **NOT IMPLEMENTED**

**Problem**: Full documents sent to OpenAI

### Recommended Solution

**Approach**: Tokenize PII/FTI before LLM calls

**Process**:
1. Replace SSNs with tokens (e.g., `SSN_TOKEN_001`)
2. Replace names with tokens (e.g., `NAME_TOKEN_001`)
3. Replace addresses with tokens
4. Send tokenized text to OpenAI
5. Map tokens back to original values after processing

**Benefits**:
- No PII/FTI sent to external services
- Maintains functionality
- Complies with FTI requirements

---

## Costs

### Model Pricing (Approximate)

- **gpt-4o-mini**: ~$0.15/$0.60 per 1M tokens (input/output)
- **gpt-3.5-turbo-1106**: ~$1.00/$2.00 per 1M tokens (input/output)

### Usage Patterns

- **WI Parsing**: One call per PDF file
- **AT Enhancement**: One call per complex transaction set
- **TRT Cleaning**: One call per TRT file

---

## Alternatives

### On-Premises LLM

**Options**:
- Mistral AI (self-hosted)
- Azure OpenAI (with enterprise agreement)
- AWS Bedrock (with compliance setup)

**Benefits**:
- Full control over data
- No external data sharing
- Compliance with FTI requirements

**Drawbacks**:
- Higher operational costs
- More complex setup
- May require model fine-tuning

---

## Related Files

- `backend/app/utils/wi_parser_utils.py` - WI LLM parsing
- `backend/app/utils/at_parser_utils.py` - AT LLM enhancement
- `backend/app/utils/trt_parser_utils.py` - TRT LLM cleaning
- `backend/app/config.py` - Model and prompt configuration
- `backend/PII_FTI_COMPLIANCE_ANALYSIS.md` - Compliance analysis

---

## Recommendations

1. **Immediate**: Implement tokenization for all OpenAI calls
2. **Short-term**: Evaluate on-premises LLM solutions
3. **Long-term**: Move to fully on-premises processing for FTI

