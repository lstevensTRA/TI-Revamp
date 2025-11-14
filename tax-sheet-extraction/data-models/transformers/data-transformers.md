# Data Transformers

## Overview

Data transformation functions convert data between different formats and structures.

---

## SSN Transformations

### Normalize SSN

**Function**: `normalize_ssn()`

**File**: `backend/app/utils/trt_parser_utils.py:729`

**Purpose**: Normalize SSN format (remove dashes, spaces)

**Input**: `"123-45-6789"` or `"123 45 6789"` or `"123456789"`

**Output**: `"123456789"`

**Usage**:
```python
def normalize_ssn(ssn):
    match = re.match(r'(\d{3})[- ]?(\d{2})[- ]?(\d{4})', ssn)
    return match.group(1) + match.group(2) + match.group(3) if match else None
```

---

## Currency Transformations

### Normalize Currency String

**Function**: `normalize_currency_str()`

**File**: `backend/app/utils/logiqs_fill.py:362`

**Purpose**: Normalize currency strings

**Input**: `"$1,000.00"` or `"1000"` or `"$1,000"`

**Output**: Stripped currency string

**Usage**:
```python
def normalize_currency_str(s: Optional[str]) -> Optional[str]:
    return s.strip() if s else None
```

### Dollar Format

**Function**: `_dollar()`

**File**: `backend/app/utils/logiqs_fill.py:416`

**Purpose**: Format value as dollar string

**Input**: `"1000"` or `"$1000"` or `None`

**Output**: `"$1000"` or `"$0"`

---

## Date Transformations

### Normalize Date MDY

**Function**: `normalize_date_mdy()`

**File**: `backend/app/utils/logiqs_fill.py:365`

**Purpose**: Normalize dates to MM/DD/YYYY format

**Input Formats Supported**:
- `"%m/%d/%Y"` - 01/15/2024
- `"%m/%d/%y"` - 01/15/24
- `"%Y-%m-%d"` - 2024-01-15
- `"%Y/%m/%d"` - 2024/01/15
- `"%m-%d-%Y"` - 01-15-2024

**Output**: `"01/15/2024"`

**Usage**:
```python
def normalize_date_mdy(s: Optional[str]) -> Optional[str]:
    if not s: return None
    s = s.strip()
    for fmt in ("%m/%d/%Y", "%m/%d/%y", "%Y-%m-%d", "%Y/%m/%d", "%m-%d-%Y"):
        try:
            d = dt.datetime.strptime(s, fmt).date()
            return f"{d.month}/{d.day}/{d.year}"
        except ValueError:
            pass
    return s
```

---

## Form Name Transformations

### Normalize Form Name

**Function**: Form normalization in `wi_patterns.py`

**Purpose**: Normalize form names for matching

**Examples**:
- `"Form W-2"` → `"W-2"`
- `"1099-B"` → `"1099-B"`
- `"Form 1099-MISC"` → `"1099-MISC"`

---

## Service Name Transformations

### Normalize Service Name

**Function**: `_norm_service_name()`

**File**: `backend/app/utils/logiqs_fill.py:262`

**Purpose**: Normalize service names for matching

**Process**:
- Lowercase
- Remove extra whitespace
- Trim

**Usage**:
```python
def _norm_service_name(s: str) -> str:
    return re.sub(r"\s+", " ", (s or "").strip().lower())
```

---

## Name Transformations

### Prettify Title

**Function**: `_prettify_title()`

**File**: `backend/app/utils/logiqs_fill.py:451`

**Purpose**: Format title strings for display

**Process**:
- Capitalize words
- Preserve all-caps words
- Remove extra spaces

**Example**: `"tax consultation fee"` → `"Tax Consultation Fee"`

---

## Data Type Conversions

### Try Int

**Function**: `try_int()`

**File**: `backend/app/utils/logiqs_fill.py:376`

**Purpose**: Safely convert string to int

**Usage**:
```python
def try_int(s: Optional[str]) -> Optional[int]:
    if s is None: return None
    try: return int(float(str(s).strip()))
    except Exception: return None
```

---

## Sheet Data Transformations

### WI to TI Transfer

**Function**: `perform_wi_to_ti_transfer()`

**File**: `backend/app/utils/wi_to_ti_transfer.py:29`

**Purpose**: Transform WI Raw Data to TI sheet format

**Process**:
1. Read from "WI Raw Data XX" sheets (AK3, AK28, AK53)
2. Read lookup column from "Tax Investigation" (D9:D49)
3. Match and transform
4. Write to "Tax Investigation" (Q-T columns)

**Transformation**: Direct copy-paste with column mapping

---

## Logiqs Data Transformations

### Sheet Data to UpdateCase Payload

**Function**: `build_updatecase_payload()`

**File**: `backend/app/utils/logiqs_fill.py:381`

**Transformations**:
1. Service names → Service IDs
2. Agent names → Agent IDs
3. SO names → SO IDs
4. Currency strings → Normalized format
5. Dates → MM/DD/YYYY format
6. Complexity score → Integer

---

### Sheet Data to Task Payload

**Function**: `build_task_payload()`

**File**: `backend/app/utils/logiqs_fill.py:428`

**Transformations**:
1. Debt/Fees → Task subject
2. Current time → Due date (Pacific timezone)
3. Current time → Reminder date
4. SO assignment → User ID

---

## Related Files

- `backend/app/utils/logiqs_fill.py` - Logiqs transformations
- `backend/app/utils/wi_to_ti_transfer.py` - WI to TI transformations
- `backend/app/utils/trt_parser_utils.py` - TRT transformations

