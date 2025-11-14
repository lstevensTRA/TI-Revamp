# Google Drive API Integration

## Overview

The system uses Google Drive API v3 for folder and file management.

**API Version**: v3

**Library**: `googleapiclient.discovery`

**Authentication**: Service Account with domain-wide delegation

---

## API Operations

### List Files

**Endpoint**: `files.list`

**Purpose**: List files in a folder

**Usage**:
```python
from googleapiclient.discovery import build

drive_service = build("drive", "v3", credentials=creds)
result = drive_service.files().list(
    q=f"'{folder_id}' in parents and trashed=false",
    pageSize=200,
    fields="files(id,name,mimeType)",
    includeItemsFromAllDrives=True,
    supportsAllDrives=True
).execute()
files = result.get("files", [])
```

**Query Parameters**:
- `q` - Search query (MIME type, folder, etc.)
- `pageSize` - Number of results per page
- `fields` - Fields to return
- `includeItemsFromAllDrives` - Include shared drives
- `supportsAllDrives` - Support shared drives

---

### Get File

**Endpoint**: `files.get`

**Purpose**: Get file metadata

**Usage**:
```python
file_metadata = drive_service.files().get(
    fileId=file_id,
    fields="id,name,mimeType,webViewLink",
    supportsAllDrives=True
).execute()
```

---

### Create File

**Endpoint**: `files.create`

**Purpose**: Create new file (spreadsheet, folder, etc.)

**Usage**:
```python
file_metadata = {
    "name": "My Spreadsheet",
    "mimeType": "application/vnd.google-apps.spreadsheet",
    "parents": [folder_id]
}
file = drive_service.files().create(
    body=file_metadata,
    fields="id,name,webViewLink",
    supportsAllDrives=True
).execute()
```

---

### Update File

**Endpoint**: `files.update`

**Purpose**: Update file properties

**Usage**:
```python
drive_service.files().update(
    fileId=file_id,
    body={"name": "New Name"},
    supportsAllDrives=True
).execute()
```

---

## Folder Operations

### Find or Create Folder

**Function**: `find_or_create_folder()`

**File**: `backend/app/utils/parser_utils.py`

**Purpose**: Find existing folder or create new one

**Flow**:
1. Search for folder by name in parent
2. If found, return existing ID
3. If not found, create new folder
4. Return folder ID

**Usage**:
```python
folder_id = await find_or_create_folder(
    drive_service,
    parent_folder_id,
    folder_name=case_id,
    case_id=case_id
)
```

---

## Spreadsheet Operations

### Find or Create Spreadsheet

**Function**: `find_or_create_spreadsheet()`

**File**: `backend/app/utils/parser_utils.py:533`

**Purpose**: Find existing spreadsheet or create new one

**Flow**:
1. Search for spreadsheet by name in folder
2. If found, return existing ID and URL
3. If not found, create new spreadsheet
4. Return new ID and URL

**MIME Type**: `application/vnd.google-apps.spreadsheet`

---

## File Types

### MIME Types

- **Spreadsheet**: `application/vnd.google-apps.spreadsheet`
- **Folder**: `application/vnd.google-apps.folder`
- **PDF**: `application/pdf`
- **Image**: `image/png`, `image/jpeg`

---

## Search Queries

### Common Queries

**Find by Name**:
```
name = 'My Spreadsheet' and trashed = false
```

**Find in Folder**:
```
'{folder_id}' in parents and trashed = false
```

**Find by Type**:
```
mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false
```

**Combined**:
```
name = 'My Spreadsheet' and '{folder_id}' in parents and trashed = false
```

---

## Permissions

### Sharing

**Default**: Files created by service account are owned by service account

**User Impersonation**: When impersonating user, files are owned by that user

**Sharing**: Files can be shared with specific users or made public

---

## Folder Structure

### Standard Structure

```
TRA_FOLDER_ID (Public)
└── {case_id}/
    └── {case_id} TI 7.3a (spreadsheet)

ADMIN_TRA_FOLDER_ID (Hub/Private)
└── {case_id}/
    ├── {case_id} ATs (spreadsheet)
    ├── {case_id} WIs (spreadsheet)
    ├── {case_id} TRTs (spreadsheet)
    └── {case_id} TI 7.3a (spreadsheet)
```

---

## Error Handling

### File Not Found

**Error**: `404 File not found`

**Handling**: Create new file instead

### Permission Denied

**Error**: `403 Permission denied`

**Handling**: Check service account permissions and folder sharing

### Quota Exceeded

**Error**: `403 Quota exceeded`

**Handling**: Retry with exponential backoff

---

## Performance Optimizations

1. **Batch Operations**: Use batch requests when possible
2. **Field Selection**: Request only needed fields
3. **Caching**: Cache folder/file IDs when possible
4. **Pagination**: Handle large result sets efficiently

---

## Common Patterns

### Pattern: Find Spreadsheet in Folder

```python
# Search for spreadsheet
query = f"name = '{sheet_name}' and '{folder_id}' in parents and trashed = false"
result = drive_service.files().list(
    q=query,
    fields="files(id,name)",
    supportsAllDrives=True
).execute()

files = result.get("files", [])
if files:
    spreadsheet_id = files[0]["id"]
else:
    # Create new spreadsheet
    file_metadata = {
        "name": sheet_name,
        "mimeType": "application/vnd.google-apps.spreadsheet",
        "parents": [folder_id]
    }
    file = drive_service.files().create(
        body=file_metadata,
        fields="id"
    ).execute()
    spreadsheet_id = file["id"]
```

### Pattern: Extract Folder ID from URL

```python
import re

def extract_folder_id(url_or_id):
    # Handle URL
    match = re.search(r"/folders/([A-Za-z0-9_-]{10,})", url_or_id)
    if match:
        return match.group(1)
    # Handle ID directly
    if len(url_or_id) >= 10:
        return url_or_id
    return None
```

---

## Related Files

- `backend/app/utils/parser_utils.py` - Folder and file operations
- `backend/app/utils/logiqs_fill.py` - Drive operations for Logiqs upload
- `backend/app/config.py` - Folder ID configuration

