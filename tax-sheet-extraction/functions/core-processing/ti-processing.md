# TI (Tax Investigation) Processing

## Function: `create_ti_from_summary()`

**File**: `backend/app/utils/new_ti_utils.py`

**Purpose**: Generate comprehensive Tax Investigation sheet from AT/WI/TRT data.

### Flow

1. **Prerequisites Check**
   - Check for AT sheets in Hub folder
   - Check for WI sheets in Hub folder
   - Check for TRT sheets (optional)
   - Validate prerequisites exist

2. **Find or Create TI Sheets**
   - PUBLIC folder: `{case_id} TI 7.3a`
   - HUB folder: `{case_id} TI 7.3a`

3. **Read Prerequisites**
   - Read AT Raw Data from AT sheets
   - Read WI Raw Data from WI sheets
   - Read TRT data (if available)
   - Read ROA data (if available)
   - Cache all data

4. **Analyze Data**
   - Parse rules from AT data
   - Calculate tax projections
   - Identify split years (TP/Spouse)
   - Generate WI Raw Data structure
   - Build comprehensive analysis

5. **Populate TI Sheet**
   - Write "Tax Investigation" tab (main analysis)
   - Write "AT Raw Data" tab
   - Write "WI Raw Data" tabs (00-25, 89-99 per year)
   - Write "Tax Projection" tab
   - Write "Logiqs Upload" tab
   - Apply sheet protection

6. **WI-to-TI Transfer**
   - `perform_wi_to_ti_transfer(sh_ti, case_id)`
   - Read from "WI Raw Data XX" sheets
   - Match with "Tax Investigation" lookup column
   - Transfer data to Q-T columns

7. **Finalize**
   - Set sheet metadata
   - Apply final protection
   - Set version metadata

### Key Functions

- `_read_all_ti_prerequisites()` - Read all prerequisite data
- `_calculate_tax_projections()` - Calculate tax projections
- `_run_all_analyses_from_cache()` - Run analysis from cached data
- `perform_wi_to_ti_transfer()` - Transfer WI data to TI sheet
- `_clear_and_protect_all_wi_tabs_in_batch_fast()` - Protect sheets

### Sheet Structure

**Main Tabs**:
- **Tax Investigation**: Main analysis tab with rules, balances, projections
- **AT Raw Data**: Raw AT data structured for TI
- **WI Raw Data**: Base WI data tab
- **WI Raw Data 00-25**: Per-year WI data tabs (one per year)
- **WI Raw Data 89-99**: Additional year tabs
- **Tax Projection**: Tax projection calculations
- **Logiqs Upload**: Data formatted for Logiqs TPS API

### Tax Projection Calculations

**Function**: `_calculate_tax_projections()`

**Purpose**: Calculate tax projections for TP and Spouse separately

**Inputs**:
- Detail records from WI data
- Primary SSN
- Split years set

**Outputs**:
- Projection rows for sheet
- TP data summary
- Spouse data summary

### Protection Logic

**Purpose**: Protect WI Raw Data tabs from accidental edits

**Method**: Batch API calls to protect ranges A:I for each WI tab

**Version Metadata**: Track version of protection rules applied

