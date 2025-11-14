# Logiqs TPS API Integration

## Overview

The system integrates with Logiqs TPS (Tax Problem Solver) API for case management.

**Base URL**: `https://tps.logiqs.com/publicapi/V3`

**Authentication**: Basic Auth (API Key + Secret Token)

**Library**: `requests`

---

## API Endpoints

### Update Case

**Endpoint**: `POST /UpdateCase/UpdateCase`

**Purpose**: Update case data in Logiqs

**Payload Structure**:
```json
{
  "CaseID": 12345,
  "ServiceID": 1027,
  "ServiceID1": 1031,
  "ServiceID2": 1034,
  "UDF": [
    {
      "udf13": "TI Rep Name",
      "udf28": "01/15/2024",
      "udf29": "$50,000",
      "udf53": 123,
      "udf73": 456,
      "udf91": 5
    }
  ]
}
```

**UDF Fields**:
- `udf13` - TI Rep
- `udf28` - Upsale Complete Date
- `udf29` - Tax Liability
- `udf53` - Assigned SO (Settlement Officer)
- `udf73` - Upsale Pricing Agent
- `udf91` - Complexity Score

**Service Fields**:
- `ServiceID` - Primary service
- `ServiceID1` through `ServiceID6` - Additional services (max 7 total)

**Error Handling**:
- If "All services are assigned" error, retry without service fields
- Keep UDF fields in retry

---

### Create Task

**Endpoint**: `POST /Task/Task`

**Purpose**: Create a task in Logiqs

**Payload Structure**:
```json
{
  "CaseID": 12345,
  "Subject": "Reso911 Ready - $50,000 debt / $5,000 fees",
  "TaskType": 1,
  "DueDate": "2024-01-20T17:00:00",
  "Reminder": "2024-01-20T14:00:00",
  "UserID": [1483],
  "Comments": ""
}
```

**Fields**:
- `CaseID` - Case ID
- `Subject` - Task subject (auto-generated from debt/fees)
- `TaskType` - Task type ID (default: 1)
- `DueDate` - Due date (ISO format, Pacific timezone)
- `Reminder` - Reminder date (ISO format, Pacific timezone)
- `UserID` - Array of user IDs to assign task
- `Comments` - Optional comments

**Due Date Logic**:
- If before 2:00 PM PT: Due today at 5:00 PM PT
- If after 2:00 PM PT: Due tomorrow at 5:00 PM PT

**Reminder Logic**:
- If before 2:00 PM PT: Reminder today at 2:00 PM PT
- If after 2:00 PM PT: Reminder tomorrow at 2:00 PM PT

---

### Get Case Summary

**Endpoint**: `GET /Case/Case`

**Purpose**: Get case summary data

**Parameters**:
- `CaseID` - Case ID

**Returns**: Case summary with debt and fee information

**Fields Used**:
- `TotalDebt` / `TotalDebtAmount` - Total tax debt
- `ResolutionFee` / `ResolutionFees` / `ResolutionFeeAmount` - Resolution fees

---

## Authentication

### Basic Auth

**Method 1: API Key + Secret Token**
```python
import base64
import requests

api_key = os.getenv("LOGIQS_API_KEY")
secret = os.getenv("LOGIQS_SECRET_TOKEN")
auth_str = base64.b64encode(f"{api_key}:{secret}".encode()).decode()

headers = {
    "Authorization": f"Basic {auth_str}",
    "Content-Type": "application/json"
}
```

**Method 2: Direct Basic Auth String**
```python
auth = os.getenv("TPS_AUTH") or os.getenv("LOGIQS_BASIC")
if not auth.lower().startswith(("basic ", "bearer ")):
    auth = f"Basic {auth}"

headers = {
    "Authorization": auth,
    "Content-Type": "application/json"
}
```

---

## Functions

### Upload TI from Drive

**Function**: `upload_ti_from_drive()`

**File**: `backend/app/utils/logiqs_fill.py:563`

**Purpose**: Read "Logiqs Upload" tab from TI sheet and upload to Logiqs

**Flow**:
1. Open TI spreadsheet
2. Read "Logiqs Upload" worksheet
3. Parse sheet data
4. Build UpdateCase payload
5. Build Task payload (if needed)
6. POST to Logiqs API
7. Return results

---

### Read Logiqs Upload Sheet

**Function**: `read_logiqs_upload()`

**File**: `backend/app/utils/logiqs_fill.py:152`

**Purpose**: Parse "Logiqs Upload" worksheet data

**Structure**:
- Primary table: "Logiqs Field" | "Amount / Data"
- Services table: Service name | Selected checkbox

**Returns**: `SheetData` object with:
- `ti_rep` - TI Rep name
- `tax_liability` - Tax liability amount
- `total_assigned_fees` - Total fees
- `upsale_pricing_agent_name` - Pricing agent
- `upsale_complete_date` - Completion date
- `complexity_score` - Complexity score
- `assigned_so_name` - Assigned SO
- `so2_name` - Second SO
- `services_rows` - List of selected services
- `has_tasks` - Whether tasks section exists

---

### Build UpdateCase Payload

**Function**: `build_updatecase_payload()`

**File**: `backend/app/utils/logiqs_fill.py:381`

**Purpose**: Build UpdateCase API payload from sheet data

**Process**:
1. Map services to IDs
2. Map UDF fields
3. Resolve agent names to IDs
4. Normalize currency and date formats

---

### Build Task Payload

**Function**: `build_task_payload()`

**File**: `backend/app/utils/logiqs_fill.py:428`

**Purpose**: Build Task API payload

**Process**:
1. Calculate due date (Pacific timezone)
2. Calculate reminder date
3. Choose user ID (from SO assignment or default)
4. Build task subject from debt/fees

---

## Service Mapping

### Load Service IDs

**Function**: `load_service_ids()`

**File**: `backend/app/utils/logiqs_fill.py:265`

**Purpose**: Load service IDs from CSV

**File**: `backend/app/utils/services.csv`

**Structure**: Service ID, Service Name, Category, Active

**Returns**: Dict mapping normalized service names to IDs

---

### Map Selected Services

**Function**: `map_selected_services_to_ids()`

**File**: `backend/app/utils/logiqs_fill.py:291`

**Purpose**: Map selected services from sheet to service IDs

**Logic**:
- Explicit selection (checkbox) takes priority
- Fallback to implicit selection
- Limit to 7 services
- Remove duplicates

---

## Name Resolution

### Load Name Mappings

**File**: `backend/app/utils/number_to_name_mapping.json`

**Structure**: Maps IDs to names for:
- Upsale Pricing Agent
- Assigned SO (Settlement Officer)

**Purpose**: Resolve names to IDs for API calls

---

### Resolve Name to ID

**Function**: `resolve_name_to_id()`

**File**: `backend/app/utils/logiqs_fill.py:250`

**Purpose**: Resolve agent/SO name to ID

**Logic**:
1. Try exact match (normalized)
2. Try first + last name variations
3. Try first name only
4. Try parsing as number

---

## Error Handling

### API Errors

**Handling**:
- Log error details
- Return error in response
- Retry on "All services are assigned" error

### Service Assignment Error

**Error**: "All services are assigned"

**Handling**:
- Retry UpdateCase without service fields
- Keep UDF fields in retry

---

## Timezone Handling

**Timezone**: Pacific Time (America/Los_Angeles)

**Functions**:
- `compute_due_time_pt()` - Calculate due date
- `compute_reminder_time_pt()` - Calculate reminder date

**Logic**: Uses Pacific timezone for all date calculations

---

## Related Files

- `backend/app/utils/logiqs_fill.py` - Main Logiqs integration
- `backend/app/routes/logiqs_fill_routes.py` - API endpoints
- `backend/app/utils/services.csv` - Service IDs
- `backend/app/utils/number_to_name_mapping.json` - Name mappings

