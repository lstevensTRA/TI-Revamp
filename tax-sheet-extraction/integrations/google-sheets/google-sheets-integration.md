# Google Sheets API Integration

## Overview

The system uses Google Sheets API v4 for all spreadsheet operations.

**API Version**: v4

**Library**: `googleapiclient.discovery` + `gspread`

**Authentication**: Service Account with domain-wide delegation

---

## API Operations

### Batch Update

**Endpoint**: `spreadsheets.batchUpdate`

**Purpose**: Structural operations (create sheets, delete sheets, protect ranges, etc.)

**Rate Limit**: 100 requests per 100 seconds per user

**Operations**:
- `addSheet` - Create new worksheet
- `deleteSheet` - Delete worksheet
- `updateSheetProperties` - Update sheet properties
- `addProtectedRange` - Protect ranges
- `updateDeveloperMetadata` - Update metadata

**Usage**:
```python
from googleapiclient.discovery import build

sheets_service = build("sheets", "v4", credentials=creds)
result = sheets_service.spreadsheets().batchUpdate(
    spreadsheetId=spreadsheet_id,
    body={"requests": [request1, request2, ...]}
).execute()
```

---

### Values Batch Update

**Endpoint**: `spreadsheets.values.batchUpdate`

**Purpose**: High-performance value updates

**Rate Limit**: 100 requests per 100 seconds per user

**Operations**:
- Write values to ranges
- Clear values from ranges

**Usage**:
```python
sheets_service.spreadsheets().values().batchUpdate(
    spreadsheetId=spreadsheet_id,
    body={
        "valueInputOption": "RAW",
        "data": [
            {"range": "Sheet1!A1:C10", "values": [[...], [...]]}
        ]
    }
).execute()
```

---

### Get Values

**Endpoint**: `spreadsheets.values.get`

**Purpose**: Read values from ranges

**Usage**:
```python
result = sheets_service.spreadsheets().values().get(
    spreadsheetId=spreadsheet_id,
    range="Sheet1!A1:C10"
).execute()
values = result.get("values", [])
```

---

### Get Spreadsheet

**Endpoint**: `spreadsheets.get`

**Purpose**: Get spreadsheet metadata

**Usage**:
```python
result = sheets_service.spreadsheets().get(
    spreadsheetId=spreadsheet_id,
    fields="properties,sheets"
).execute()
```

---

## gspread Library

### Client Creation

**Function**: `gspread.authorize()`

**Purpose**: Create gspread client for simpler operations

**Usage**:
```python
import gspread
from google.oauth2.service_account import Credentials

creds = Credentials.from_service_account_file(
    "credentials.json",
    scopes=["https://www.googleapis.com/auth/spreadsheets"]
)
gc = gspread.authorize(creds)
```

### Operations

**Open Spreadsheet**:
```python
sheet = gc.open_by_key(spreadsheet_id)
# or
sheet = gc.open("Spreadsheet Name")
```

**Get Worksheet**:
```python
worksheet = sheet.worksheet("Sheet Name")
# or
worksheet = sheet.get_worksheet(0)  # By index
```

**Read Values**:
```python
values = worksheet.get_all_values()
# or
values = worksheet.get("A1:C10")
```

**Write Values**:
```python
worksheet.update("A1", [["Header1", "Header2"], ["Value1", "Value2"]])
# or
worksheet.append_row(["Value1", "Value2"])
```

---

## Service Account Setup

### Credentials

**File**: `/etc/secrets/google-credentials.json` (default)

**Structure**:
```json
{
  "type": "service_account",
  "project_id": "...",
  "private_key_id": "...",
  "private_key": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n",
  "client_email": "bot@project.iam.gserviceaccount.com",
  "client_id": "...",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
  "client_x509_cert_url": "..."
}
```

### Scopes Required

- `https://www.googleapis.com/auth/spreadsheets` - Full access to spreadsheets
- `https://www.googleapis.com/auth/drive` - Access to Drive (for creating files)

### Domain-Wide Delegation

**For User Impersonation**:
```python
creds = Credentials.from_service_account_file(
    service_account_file,
    scopes=scopes,
    subject=user_email  # Impersonate this user
)
```

**Requirements**:
- Service account must have domain-wide delegation enabled
- Admin must grant required scopes

---

## Caching Strategy

### Service Client Caching

**Function**: `get_sheets_service()`

**File**: `backend/app/utils/new_ti_utils.py:388`

**Purpose**: Cache Google Sheets API client per process

**Why**: Building API client is expensive

**Implementation**:
```python
_SHEETS_SERVICE_CACHE = None

def get_sheets_service(spreadsheet: gspread.Spreadsheet):
    global _SHEETS_SERVICE_CACHE
    if _SHEETS_SERVICE_CACHE is None:
        _SHEETS_SERVICE_CACHE = build(
            "sheets",
            "v4",
            credentials=spreadsheet.client.auth,
        )
    return _SHEETS_SERVICE_CACHE
```

---

## Error Handling

### Rate Limiting

**Error**: `429 Too Many Requests`

**Handling**:
- Exponential backoff
- Retry logic in `run_resiliently()`
- Batch operations to minimize calls

### Quota Exceeded

**Error**: `403 Quota exceeded`

**Handling**:
- Return 429 status code to client
- Log error
- Suggest retry

### Authentication Errors

**Error**: `401 Unauthorized` or `403 Forbidden`

**Handling**:
- Check service account permissions
- Check domain-wide delegation
- Verify credentials file

---

## Performance Optimizations

1. **Batch Operations**: Group multiple operations
2. **Service Caching**: Cache API clients per process
3. **Resilient Retries**: Automatic retry on transient errors
4. **Efficient Ranges**: Use specific ranges instead of entire sheets when possible

---

## Common Patterns

### Pattern: Create Sheet and Write Data

```python
# 1. Create sheet
request = {
    "addSheet": {
        "properties": {
            "title": "My Sheet",
            "gridProperties": {
                "rowCount": 100,
                "columnCount": 10
            }
        }
    }
}
batch_update(spreadsheet_id, [request])

# 2. Write data
values = [["Header1", "Header2"], ["Value1", "Value2"]]
batch_update_values(spreadsheet_id, [{
    "range": "My Sheet!A1:B2",
    "values": values
}])
```

### Pattern: Protect Range

```python
request = {
    "addProtectedRange": {
        "protectedRange": {
            "range": {
                "sheetId": sheet_id,
                "startRowIndex": 0,
                "endRowIndex": 10,
                "startColumnIndex": 0,
                "endColumnIndex": 9
            },
            "editors": {
                "users": ["service-account@example.com"]
            }
        }
    }
}
batch_update(spreadsheet_id, [request])
```

---

## Developer Metadata

### Set Metadata

**Purpose**: Store custom data in spreadsheet

**Usage**:
```python
request = {
    "createDeveloperMetadata": {
        "developerMetadata": {
            "metadataKey": "parsed_doc_ids",
            "metadataValue": json.dumps(["doc1", "doc2"]),
            "location": {
                "spreadsheet": True
            },
            "visibility": "PROJECT"
        }
    }
}
```

### Get Metadata

**Usage**:
```python
result = sheets_service.spreadsheets().get(
    spreadsheetId=spreadsheet_id,
    fields="developerMetadata"
).execute()
metadata = result.get("developerMetadata", [])
```

---

## Related Files

- `backend/app/utils/parser_utils.py` - Google Workspace setup
- `backend/app/utils/efficient_sheets_utils.py` - Batch operations
- `backend/app/utils/new_ti_utils.py` - Service caching
- `backend/app/config.py` - Configuration

