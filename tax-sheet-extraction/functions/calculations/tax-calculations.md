# Tax Calculations

## Summary Calculations

### Function: `calculate_summary()`

**File**: `backend/app/services/wi_service.py:205`

**Purpose**: Calculate summary statistics from parsed WI data.

**Input**: `all_data` - Dict[str, List[Dict]] - Years → Forms

**Output**: Summary with:
- Total years analyzed
- Years list (sorted)
- Total forms
- By-year breakdown:
  - SE income & withholding
  - Non-SE income & withholding
  - Other income & withholding
  - Total income
  - Total withholding
  - Estimated AGI (Total Income - SE Tax Adjustment)
  - Number of forms

**Formula**: 
- `Estimated AGI = Total Income - (SE Income * 0.0765)`
- 7.65% is the SE tax adjustment factor

---

## Tax Projection Calculations

### Function: `_calculate_tax_projections()`

**File**: `backend/app/utils/new_ti_utils.py:1817`

**Purpose**: Calculate tax projections for Tax Investigation sheet.

**Inputs**:
- `detail_records`: List of detailed records from WI data
- `logiqs_primary_ssn`: Primary SSN for filtering

**Process**:
1. Filter records by SSN (TP vs Spouse)
2. Group by tax period
3. Calculate income/withholding per period
4. Apply tax projection formulas
5. Generate output rows

**Outputs**:
- `output_rows`: List of rows for "Tax Projection" tab
- `tp_data`: Taxpayer data summary
- `spouse_data`: Spouse data summary

**Complexity**: High - handles multiple years, split returns, SE income, etc.

---

## Income Calculations

### WI Form Income Calculations

**File**: `backend/app/utils/wi_patterns.py`

**Pattern-Specific Calculations**:

**W-2**:
- Income: Wages + Tips
- Withholding: Federal tax withheld

**1099-B**:
- Income: Proceeds - Cost or Basis (Gain/Loss)
- Withholding: None typically

**1099-MISC**:
- Income: Various fields (Attorney Fees, etc.)
- Withholding: None typically

**1099-R**:
- Income: Taxable amount
- Withholding: Federal tax withheld

**SE Income**:
- Adjusted for SE tax (7.65%)
- Used in AGI calculations

**Calculation Functions**: Lambda functions in `form_patterns` dict

---

## Disposable Income Calculations

### Function: `calculate_disposable_income()`

**File**: `backend/app/routes/disposable_income_routes.py:36`

**Flow**:
1. Get client financial data (monthly income, expenses)
2. Get IRS Standards for case
3. Calculate total allowable expenses
4. Calculate disposable income

**Formula**:
```
Disposable Income = Monthly Income - Total Allowable Expenses
```

**Total Allowable Expenses**:
- Uses IRS Standards OR actual expenses (whichever is higher)
- Includes: Housing, Food, Transportation, Health, Personal Care, etc.

### Function: `calculate_total_allowable_expenses()`

**Purpose**: Calculate total using IRS standards or actual expenses.

**Logic**: 
- For each expense category: `max(IRS Standard, Actual Expense)`
- Sum all categories

---

## Form-Specific Calculations

### 1099-B (Capital Gains)

```
Income = Proceeds - Cost or Basis
```

### 1099-R (Retirement)

```
Income = Taxable Amount
```

### SE Income Adjustment

```
Adjusted SE Income = SE Income * (1 - 0.0765)
```

Used in AGI calculation.

---

## AGI (Adjusted Gross Income) Estimation

### Formula

```
Estimated AGI = Total Income - SE Tax Adjustment
```

Where:
- `Total Income = SE Income + Non-SE Income + Other Income`
- `SE Tax Adjustment = SE Income * 0.0765`

**Purpose**: Approximate AGI for tax planning and analysis.

---

## Tax Liability Calculations

### From AT Data

**Extracted from AT transcripts**:
- Current Balance (accrued + penalties)
- Tax per Return
- Accrued Interest
- Accrued Penalty

**Used in**: TI sheet calculations, tax projections

---

## Year-by-Year Analysis

### Income Trends

**Calculation**: Track income by year to identify trends:
- Increasing income
- Decreasing income
- Stable income

**Used in**: Recommendations generation

### Withholding Trends

**Calculation**: Track withholding by year to identify:
- Over-withholding
- Under-withholding
- Changes in withholding

---

## Notes

- All calculations assume USD currency
- Dates are in MM-DD-YYYY format
- Percentages are decimal (0.0765 = 7.65%)
- Rounding rules: Typically 2 decimal places for currency

