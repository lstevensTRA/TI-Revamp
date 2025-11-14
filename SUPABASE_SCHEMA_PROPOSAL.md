# Supabase Schema Proposal: TRT + Logiqs Raw Data

## Overview

This document proposes the Supabase schema for:
1. **TRT Records** - Tax Return Transcript data (expenses, deductions, schedules from PDFs)
2. **Logiqs Raw Data** - Pre-aggregated data from tiparser endpoint (separate from TRT transcripts)

---

## 1. TRT Records Table

**Purpose**: Store Tax Return Transcript data extracted from TRT PDF files
**Source**: TRT transcript PDFs parsed by tiparser
**Endpoint**: `tiparser.onrender.com/analysis/trt/{case_id}` (to be implemented)

### Table: `trt_records`

```sql
CREATE TABLE IF NOT EXISTS trt_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    
    -- TRT Record fields (from tiparser /analysis/trt response)
    response_date DATE,
    form_number TEXT, -- e.g., "1040", "Schedule A", "Schedule C", "Schedule E"
    tax_period_ending DATE,
    primary_ssn TEXT,
    spouse_ssn TEXT,
    type TEXT, -- "General", "Form", "Schedule"
    category TEXT, -- High-level: "Income", "Expenses", "Summary", "Cost of Goods Sold", "Adjustments to Income", "Tax and Credits", "Other Taxes", "Payments", "Refund or Amount Owed"
    sub_category TEXT, -- Detailed subcategory within category
    data TEXT, -- Field value or data (raw text)
    numeric_value DECIMAL(15, 2), -- Parsed numeric value if data is a number
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_trt_records_case_id ON trt_records(case_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_tax_year_id ON trt_records(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_trt_records_form_number ON trt_records(form_number);
CREATE INDEX IF NOT EXISTS idx_trt_records_category ON trt_records(category);
CREATE INDEX IF NOT EXISTS idx_trt_records_type ON trt_records(type);
CREATE INDEX IF NOT EXISTS idx_trt_records_case_year ON trt_records(case_id, tax_year_id);

-- Trigger
CREATE TRIGGER update_trt_records_updated_at BEFORE UPDATE ON trt_records
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
```

---

## 2. Logiqs Raw Data Table

**Purpose**: Store pre-aggregated "Logiqs Raw Data" from tiparser endpoint
**Source**: `tiparser.onrender.com/analysis/logiqs/{case_id}` or `/to-google/{case_id}` (exact endpoint TBD)
**Note**: This is SEPARATE from TRT - it's a different endpoint that returns structured data for the "Logiqs Raw Data" tab

### Table: `logiqs_raw_data`

```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Cell references from macros.gs (Logiqs Raw Data tab cells)
    -- These match the cell references used in ResoOptionsPatch macro:
    -- C61, C76, AL7, AK7, AL8, AK8, AL5, AL4, B79, C80, B87, B88, B90
    
    -- Row C (60s range)
    c61 TEXT, -- Used in D184: ='Logiqs Raw Data'!c61
    c76 TEXT, -- Used in D185: ='logiqs raw data'!C76
    c80 TEXT, -- Used in D190: ='logiqs raw data'!c80
    
    -- Row B (70s-90s range)
    b79 TEXT, -- Used in D189: ='logiqs raw data'!B79
    b87 TEXT, -- Used in D194: ='logiqs raw data'!b87
    b88 TEXT, -- Used in D195: ='logiqs raw data'!b88
    b90 TEXT, -- Used in D196: ='logiqs raw data'!b90
    
    -- Row AL (column AL)
    al4 TEXT, -- Used in E188: ='logiqs raw data'!AL4
    al5 TEXT, -- Used in D187: ='logiqs raw data'!AL5
    al7 DECIMAL(15, 2), -- Used in D186: =SUM('logiqs raw data'!AL7:AL8)
    al8 DECIMAL(15, 2), -- Used in D186: =SUM('logiqs raw data'!AL7:AL8)
    
    -- Row AK (column AK)
    ak7 DECIMAL(15, 2), -- Used in E186: =SUM('logiqs raw data'!AK7:AK8)
    ak8 DECIMAL(15, 2), -- Used in E186: =SUM('logiqs raw data'!AK7:AK8)
    
    -- Store full response as JSONB for flexibility (in case there are more fields)
    raw_response JSONB,
    
    -- Metadata
    extracted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- One record per case
    UNIQUE(case_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_case_id ON logiqs_raw_data(case_id);

-- Trigger
CREATE TRIGGER update_logiqs_raw_data_updated_at BEFORE UPDATE ON logiqs_raw_data
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
```

### Alternative: Key-Value Storage

If the tiparser endpoint returns a more dynamic structure, we could use a key-value approach:

```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data_cells (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    cell_reference TEXT NOT NULL, -- e.g., "C61", "AL7", "B79"
    cell_value TEXT, -- Raw value as string
    numeric_value DECIMAL(15, 2), -- Parsed numeric if applicable
    data_type TEXT, -- "text", "number", "formula", etc.
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, cell_reference)
);

CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_cells_case_id ON logiqs_raw_data_cells(case_id);
CREATE INDEX IF NOT EXISTS idx_logiqs_raw_data_cells_cell_ref ON logiqs_raw_data_cells(cell_reference);
```

---

## 3. Migration File

**File**: `supabase/migrations/20250127000011_create_trt_and_logiqs_raw_data.sql`

---

## 4. Data Saver Functions

### `save_trt_data()`
- Location: `backend/app/services/data_saver.py`
- Parses tiparser `/analysis/trt/{case_id}` response
- Saves to `trt_records` table

### `save_logiqs_raw_data()`
- Location: `backend/app/services/data_saver.py`
- Parses tiparser endpoint response (exact endpoint TBD)
- Saves to `logiqs_raw_data` or `logiqs_raw_data_cells` table

---

## 5. Questions to Resolve

1. **Tiparser Endpoint**: What is the exact endpoint for Logiqs Raw Data?
   - `/analysis/logiqs/{case_id}`?
   - `/to-google/{case_id}`?
   - `/analysis/raw/{case_id}`?
   - Other?

2. **Response Structure**: What does the tiparser Logiqs Raw Data endpoint return?
   - Flat object with cell references as keys?
   - Structured JSON with nested objects?
   - Array of cell data?

3. **Cell References**: Are C61, AL7, etc. fixed positions, or dynamic?
   - If dynamic, we should use the key-value table approach
   - If fixed, we can use the column-based table

4. **TRT Endpoint**: Does tiparser already have `/analysis/trt/{case_id}`?
   - If not, we need to implement TRT parsing in transcript_pipeline

---

## 6. Next Steps

1. ✅ Create migration file with TRT table
2. ⏳ Identify exact tiparser endpoint for Logiqs Raw Data
3. ⏳ Create migration file with Logiqs Raw Data table (structure depends on endpoint response)
4. ⏳ Update `transcript_pipeline.py` to support TRT
5. ⏳ Add `save_trt_data()` function
6. ⏳ Add `save_logiqs_raw_data()` function
7. ⏳ Update extraction router to call both endpoints
8. ⏳ Create backend tab endpoint for Logiqs Raw Data
9. ⏳ Create frontend Logiqs Raw Data tab component


