# Data Structures and Schemas

## Overview

This document describes the data structures used throughout the system.

---

## Sheet Data Model

### SheetData

**File**: `backend/app/utils/logiqs_fill.py:32`

**Purpose**: Represents data from "Logiqs Upload" tab

**Structure**:
```python
@dataclass
class SheetData:
    ti_rep: Optional[str]
    tax_liability: Optional[str]
    total_assigned_fees: Optional[str]
    upsale_pricing_agent_name: Optional[str]
    upsale_complete_date: Optional[str]
    complexity_score: Optional[str]
    assigned_so_name: Optional[str]
    so2_name: Optional[str]
    services_rows: List[Tuple[str, str, bool]]  # (left, right, selected)
    has_tasks: bool = False
```

---

## Response Models

### WIAnalysisResponse

**File**: `backend/app/models/response_models.py`

**Structure**:
```python
{
    "case_id": str,
    "years_analyzed": List[str],
    "summary": {
        "total_years": int,
        "total_forms": int,
        "by_year": {
            "year": {
                "total_income": float,
                "estimated_agi": float,
                "number_of_forms": int,
                "se_income": float,
                "se_withholding": float,
                "nonse_income": float,
                "nonse_withholding": float
            }
        }
    },
    "forms": List[WIFormData]
}
```

---

### ComprehensiveAnalysisResponse

**File**: `backend/app/models/response_models.py`

**Structure**:
```python
{
    "case_id": str,
    "wi_analysis": WIAnalysisResponse,
    "at_analysis": ATAnalysisResponse,
    "income_trends": Dict[str, Dict],
    "filing_patterns": Dict[str, Dict],
    "recommendations": List[str]
}
```

---

## Google Workspace Handler

### GoogleWorkspaceHandler

**File**: `backend/app/utils/parser_utils.py`

**Structure**:
```python
@dataclass
class GoogleWorkspaceHandler:
    drive_service: Resource
    sheets_service: Resource
    gspread_client: gspread.Client
    case_folder_id: str
    case_folder_url: str
    spreadsheet_id: str
    spreadsheet_url: str
    new_sheet_created: bool
```

---

## AT Data Structure

### AT Record

**Structure**:
```python
{
    "tax_year": str,
    "owner": str,  # "E" (E-filed) or "P" (Paper)
    "source_file": str,
    "filing_status": str,
    "adjusted_gross_income": float,
    "taxable_income": float,
    "tax_per_return": float,
    "account_balance": float,
    "accrued_interest": float,
    "accrued_penalty": float,
    "transactions": List[Dict]  # Code, Explanation, Date, Data
}
```

---

## WI Data Structure

### WI Form

**Structure**:
```python
{
    "Year": str,
    "Form": str,  # "W-2", "1099-B", etc.
    "Category": str,  # "SE", "Non-SE", "Other"
    "Issuer": {
        "ID": str,
        "Name": str,
        "Address": str
    },
    "Recipient": {
        "ID": str,
        "Name": str,
        "Address": str
    },
    "Fields": Dict[str, Any],  # Form-specific fields
    "Income": float,  # Calculated
    "Withholding": float,  # Calculated
    "filing_status": str,
    "combined_income": float
}
```

---

## TRT Data Structure

### TRT Record

**Structure**:
```python
{
    "Response Date": str,
    "Form Number": str,
    "Tax Period Ending": str,
    "Primary SSN": str,
    "Spouse SSN": str,
    "Type": str,  # "General", "Form", "Schedule"
    "Category": str,
    "Sub Category": str,
    "Data": str
}
```

---

## TI Data Structures

### Tax Projection Row

**Structure**:
```python
{
    "Tax Period": str,
    "TP Income": float,
    "TP Withholding": float,
    "Spouse Income": float,
    "Spouse Withholding": float,
    "Combined Income": float,
    "Combined Withholding": float,
    "Projected Tax": float
}
```

---

## Logiqs Integration Structures

### UpdateCase Payload

**Structure**:
```python
{
    "CaseID": int,
    "ServiceID": int,
    "ServiceID1": int,  # Optional
    "ServiceID2": int,  # Optional
    # ... up to ServiceID6
    "UDF": [
        {
            "udf13": str,  # TI Rep
            "udf28": str,  # Upsale Complete Date
            "udf29": str,  # Tax Liability
            "udf53": int,  # Assigned SO
            "udf73": int,  # Upsale Pricing Agent
            "udf91": int   # Complexity Score
        }
    ]
}
```

### Task Payload

**Structure**:
```python
{
    "CaseID": int,
    "Subject": str,
    "TaskType": int,
    "DueDate": str,  # ISO format
    "Reminder": str,  # ISO format
    "UserID": List[int],
    "Comments": str
}
```

---

## Sheet Header Structures

### AT Headers

```python
[
    "Response Date",
    "Form",
    "Period",
    "Primary",
    "Secondary",
    "Code",
    "Explanation",
    "Date",
    "Data"
]
```

### WI Headers

```python
[
    "Period",
    "ID",
    "Request Date",
    "Response Date",
    "Tracking Number",
    "Form Type",
    "Issuer ID",
    "Issuer Detail",
    "Issuer Info",
    "Recipient ID",
    "Recipient Detail",
    "Recipient Info",
    "Code",
    "Description",
    "Amount"
]
```

### TRT Headers

```python
[
    "Response Date",
    "Form Number",
    "Tax Period Ending",
    "Primary SSN",
    "Spouse SSN",
    "Type",
    "Category",
    "Sub Category",
    "Data"
]
```

---

## Data Transformations

### SSN Normalization

**Function**: `normalize_ssn()`

**Purpose**: Normalize SSN format (remove dashes/spaces)

**Input**: `"123-45-6789"` or `"123 45 6789"`

**Output**: `"123456789"`

---

### Currency Normalization

**Function**: `normalize_currency_str()`

**Purpose**: Normalize currency strings

**Input**: `"$1,000.00"` or `"1000"`

**Output**: `"$1,000.00"`

---

### Date Normalization

**Function**: `normalize_date_mdy()`

**Purpose**: Normalize dates to MM/DD/YYYY format

**Input**: `"2024-01-15"` or `"01/15/24"`

**Output**: `"01/15/2024"`

---

## Related Files

- `backend/app/models/response_models.py` - Pydantic response models
- `backend/app/utils/logiqs_fill.py` - Logiqs data structures
- `backend/app/config.py` - Header configurations

