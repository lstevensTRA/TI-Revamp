# TRT and Logiqs Raw Data Implementation Summary

## Overview

This document summarizes the implementation of TRT (Tax Return Transcript) data persistence and Logiqs Raw Data (interview data) integration.

---

## ✅ Completed Tasks

### 1. Database Schema

#### TRT Records Table (`trt_records`)
- **Migration**: `supabase/migrations/20250127000011_create_trt_and_logiqs_raw_data.sql`
- **Purpose**: Stores Tax Return Transcript data (expenses, deductions, schedules from PDFs)
- **Source**: tiparser `/analysis/trt/{case_id}` endpoint
- **Fields**:
  - `response_date`, `form_number`, `tax_period_ending`
  - `primary_ssn`, `spouse_ssn`
  - `type`, `category`, `sub_category`
  - `data` (raw text), `numeric_value` (parsed numeric)

#### Logiqs Raw Data Table (`logiqs_raw_data`)
- **Migration**: Same file as above
- **Purpose**: Stores pre-aggregated interview data from CaseHelper
- **Source**: CaseHelper `/api/cases/{case_id}/interview` endpoint
- **Fields**: Cell references matching macros.gs ResoOptionsPatch
  - `c61`, `c76`, `c80`, `b79`, `b87`, `b88`, `b90`
  - `al4`, `al5`, `al7`, `al8`, `ak7`, `ak8`
  - `raw_response` (JSONB for full response)

---

### 2. Backend Services

#### Interview Data Fetcher (`backend/app/services/interview_fetcher.py`)
- **Purpose**: Fetches interview data from CaseHelper API
- **Endpoint**: `GET /api/cases/{case_id}/interview`
- **Authentication**: Uses CaseHelper cookies (via `CaseHelperAuth`)
- **Returns**: `InterviewDataResponse` (structured interview data)

#### Data Saver Functions (`backend/app/services/data_saver.py`)
- **`save_trt_data()`**: Parses and saves TRT records to database
- **`save_logiqs_raw_data()`**: Maps interview data to cell references and saves to database
- **Features**:
  - Auto-creates cases and tax years if needed
  - Handles date parsing and numeric extraction
  - Upsert logic for Logiqs Raw Data (one record per case)

#### Transcript Pipeline Updates (`backend/app/services/transcript_pipeline.py`)
- **TRT Processing**: Added TRT parsing via tiparser `/analysis/trt/{case_id}`
- **Interview Data**: Added interview data fetching and saving
- **Progress Tracking**: Added progress callbacks for TRT and interview data
- **Error Handling**: Graceful handling when TRT/interview data not available

---

### 3. Backend API Endpoints

#### Logiqs Raw Data Endpoint (`backend/app/routers/tabs.py`)
- **Endpoint**: `GET /api/tabs/logiqs-raw-data/{case_id}`
- **Purpose**: Returns Logiqs Raw Data for display in frontend tab
- **Response**: Structured data with cell references matching original sheet layout

#### Resolution Options Updates
- Updated to fetch Logiqs Raw Data from database instead of case metadata
- Falls back to metadata if database doesn't have data yet

#### Verify Endpoint Updates
- Added checks for `trt_records` and `logiqs_raw_data` tables
- Returns counts for TRT and Logiqs Raw Data

---

## 📋 Next Steps

### 1. Run Migration
```bash
# Apply the migration to create TRT and Logiqs Raw Data tables
# Use your Supabase migration tool or direct SQL execution
```

### 2. Update Field Mapping
The `save_logiqs_raw_data()` function currently has placeholder field mappings. **Update these based on the actual InterviewDataResponse structure**:

```python
# In backend/app/services/data_saver.py, update save_logiqs_raw_data()
# Replace placeholder mappings with actual field paths from InterviewDataResponse
```

### 3. Test Endpoints
- Test TRT parsing: Trigger extraction for a case with TRT files
- Test interview data: Verify CaseHelper interview endpoint returns data
- Test Logiqs Raw Data endpoint: `GET /api/tabs/logiqs-raw-data/{case_id}`

### 4. Frontend Component
- Create `LogiqsRawData.tsx` component
- Add to `MainView.tsx` tab routing
- Display cell references in a readable format matching original sheet layout

---

## 🔗 Cell Reference Mappings

These cell references from the original "Logiqs Raw Data" tab are mapped to database columns:

| Cell | Database Column | Used In | Description |
|------|----------------|---------|-------------|
| C61 | `c61` | D184 | Taxpayer employer |
| C76 | `c76` | D185 | Spouse employer |
| C80 | `c80` | D190 | Other income |
| B79 | `b79` | D189 | Rent expense |
| B87 | `b87` | D194 | Bank accounts total |
| B88 | `b88` | D195 | Vehicles total |
| B90 | `b90` | D196 | Real estate total |
| AL4 | `al4` | E188 | Utilities expense |
| AL5 | `al5` | D187 | Food expense |
| AL7 | `al7` | D186 (sum) | Taxpayer monthly income |
| AL8 | `al8` | D186 (sum) | Spouse monthly income |
| AK7 | `ak7` | E186 (sum) | Taxpayer monthly expenses |
| AK8 | `ak8` | E186 (sum) | Spouse monthly expenses |

---

## 📝 Notes

1. **TRT Endpoint**: The tiparser `/analysis/trt/{case_id}` endpoint may not be implemented yet. Verify this endpoint exists before expecting TRT data.

2. **Interview Data Structure**: The actual structure of `InterviewDataResponse` may differ from the placeholder mappings. Update `save_logiqs_raw_data()` once you have the actual response structure.

3. **Error Handling**: Both TRT and interview data fetching are designed to fail gracefully (warnings, not errors) since they may not be available for all cases.

4. **Migration**: The migration file creates both tables. Make sure to run it in your Supabase instance.

---

## 🎯 Status

- ✅ Database schema created
- ✅ Backend services implemented
- ✅ API endpoints created
- ✅ Pipeline integration complete
- ⏳ Field mapping needs actual response structure
- ⏳ Frontend component pending
- ⏳ Testing pending

