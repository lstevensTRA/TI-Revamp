# Google Apps Script Information

## Status

⚠️ **NOT FOUND IN BACKEND CODEBASE**

**Location**: Likely embedded in Google Sheets

**Action Needed**: Extract Apps Script code from Google Sheets

---

## Referenced Functionality

### WI-to-TI Transfer

**Backend Function**: `perform_wi_to_ti_transfer()`

**File**: `backend/app/utils/wi_to_ti_transfer.py:29`

**Purpose**: Replicates Apps Script functionality to transfer data from "WI Raw Data XX" sheets to "Tax Investigation" sheet.

**Comment in Code**:
> "Replicates the Apps Script functionality to transfer specific, macro-generated data from 'WI Raw Data XX' sheets to the main 'Tax Investigation' sheet."

---

## Expected Apps Script Functions

Based on backend code, Apps Script likely contains:

### 1. WI Raw Data Processing

**Function**: Process WI Raw Data tabs

**Purpose**: Generate data for transfer to TI sheet

**Cells Accessed**:
- `AK3`, `AK28`, `AK53` - Keys from WI Raw Data sheets
- `AR3`, `AR28`, `AR53` - Values from WI Raw Data sheets

### 2. Tax Investigation Lookup

**Function**: Lookup in Tax Investigation sheet

**Purpose**: Match WI data with TI rows

**Cells Accessed**:
- `D9:D49` - Lookup column in Tax Investigation sheet

### 3. Data Transfer

**Function**: Copy data to Tax Investigation

**Purpose**: Transfer matched data to TI sheet

**Cells Written**:
- `Q9:T49` - Destination columns in Tax Investigation sheet

---

## How to Extract Apps Script

### Method 1: From Google Sheets

1. Open TI spreadsheet in Google Sheets
2. Go to Extensions → Apps Script
3. Copy all script code
4. Save to `tax-sheet-extraction/scripts/apps-script/main.gs`

### Method 2: Using Apps Script API

**Endpoint**: `https://script.googleapis.com/v1/projects/{scriptId}/content`

**Authentication**: Service account with Apps Script API scope

**Process**:
1. Get script ID from spreadsheet
2. Call API to get script content
3. Save to file

---

## Expected Script Structure

```javascript
// WI-to-TI Transfer Function
function performWIToTITransfer() {
  // 1. Get Tax Investigation sheet
  var taxSheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName("Tax Investigation");
  
  // 2. Find all WI Raw Data sheets
  var wiSheets = getWIRawDataSheets();
  
  // 3. For each WI sheet:
  for (var i = 0; i < wiSheets.length; i++) {
    var wiSheet = wiSheets[i];
    
    // 4. Read keys from AK column
    var keys = getKeysFromWISheet(wiSheet);
    
    // 5. Read values from AR column
    var values = getValuesFromWISheet(wiSheet);
    
    // 6. Match with Tax Investigation lookup column
    var matches = matchWithTaxInvestigation(taxSheet, keys);
    
    // 7. Write to Tax Investigation sheet
    writeToTaxInvestigation(taxSheet, matches, values);
  }
}

// Helper Functions
function getWIRawDataSheets() {
  // Find all sheets matching "WI Raw Data XX"
}

function getKeysFromWISheet(sheet) {
  // Read from AK3, AK28, AK53
}

function getValuesFromWISheet(sheet) {
  // Read from AR3, AR28, AR53
}

function matchWithTaxInvestigation(taxSheet, keys) {
  // Match with D9:D49 lookup column
}

function writeToTaxInvestigation(taxSheet, matches, values) {
  // Write to Q-T columns
}
```

---

## Triggers

Apps Script may have triggers for:

1. **On Edit**: Automatically transfer when WI data changes
2. **Time-based**: Scheduled transfers
3. **Manual**: Menu item for manual transfer

---

## Dependencies

Apps Script may use:

- **Utilities**: `SpreadsheetApp`, `DriveApp`
- **Custom Functions**: Helper functions for data processing
- **External APIs**: May call Logiqs or other APIs

---

## Migration Notes

Backend code (`wi_to_ti_transfer.py`) replicates Apps Script functionality:

- Reads from same cells (AK3, AK28, AK53, AR3, AR28, AR53)
- Matches with same lookup column (D9:D49)
- Writes to same destination (Q-T columns)

**Difference**: Backend uses batch API calls for performance

---

## Questions

1. What other Apps Script functions exist?
2. Are there any triggers configured?
3. Are there any external API calls?
4. What is the execution order?
5. Are there any error handling mechanisms?

---

## Action Items

1. **Extract Apps Script** from Google Sheets
2. **Document** all functions and triggers
3. **Test** Apps Script functionality
4. **Compare** with backend implementation
5. **Update** this document with actual code

