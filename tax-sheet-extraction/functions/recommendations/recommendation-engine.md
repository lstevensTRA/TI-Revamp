# Recommendation Engine

## Function: `get_comprehensive_analysis()`

**File**: `backend/app/routes/analysis_routes.py:166`

**Purpose**: Generate comprehensive analysis with recommendations based on income trends, filing patterns, and tax data.

### Flow

1. **Get Analysis Data**
   - Get WI analysis (`wi_analysis()`)
   - Get AT analysis (`at_analysis()`)

2. **Calculate Income Trends**
   - Extract income by year
   - Calculate trends (increasing/decreasing/stable)
   - Track Estimated AGI changes

3. **Calculate Filing Patterns**
   - Extract filing status by year
   - Track filing status changes
   - Identify inconsistencies

4. **Generate Recommendations**
   - Based on income trends
   - Based on filing patterns
   - Based on tax liability changes

### Recommendation Logic

#### Income Trend Recommendations

**Increasing Income**:
- "Income has increased significantly - consider adjusting withholdings"
- "Consider increasing estimated tax payments"

**Decreasing Income**:
- "Income has decreased - review payment plan affordability"
- "Consider adjusting payment plan terms"

**Stable Income**:
- "Income is stable - current payment plan may be appropriate"

#### Filing Pattern Recommendations

**Filing Status Changed**:
- "Filing status has changed - review tax planning strategies"
- "Update withholding allowances for new filing status"

**Missing Years**:
- "Missing tax years detected - review filing requirements"

#### Tax Liability Recommendations

**High Tax Liability**:
- "High tax liability - consider tax resolution options"
- "Review deductions and credits"

**Interest/Penalties High**:
- "Significant interest and penalties - consider resolution options"
- "Negotiate penalty abatement if applicable"

### Implementation

```python
recommendations = []

# Income trend recommendations
if income_trends:
    recent_years = sorted(income_trends.keys())[-2:]
    if len(recent_years) >= 2:
        recent_income = income_trends[recent_years[-1]]['total_income']
        prev_income = income_trends[recent_years[-2]]['total_income']
        
        if recent_income > prev_income * 1.1:  # 10% increase
            recommendations.append("Income has increased significantly - consider adjusting withholdings")
        elif recent_income < prev_income * 0.9:  # 10% decrease
            recommendations.append("Income has decreased - review payment plan affordability")

# Filing pattern recommendations
if filing_patterns:
    # Check for filing status changes
    # Check for missing years
    # Generate recommendations
```

### Output Format

```json
{
  "case_id": "12345",
  "wi_analysis": {...},
  "at_analysis": {...},
  "income_trends": {
    "2020": {"total_income": 50000, "estimated_agi": 48000},
    "2021": {"total_income": 55000, "estimated_agi": 53000}
  },
  "filing_patterns": {
    "2020": {"filing_status": "Single", "agi": 48000},
    "2021": {"filing_status": "Married Filing Jointly", "agi": 53000}
  },
  "recommendations": [
    "Income has increased significantly - consider adjusting withholdings",
    "Filing status has changed - review tax planning strategies"
  ]
}
```

### Related Functions

- `wi_analysis()` - Get WI data for analysis
- `at_analysis()` - Get AT data for analysis
- `calculate_summary()` - Calculate summary statistics

### Integration Points

- **WI Data**: Used for income trends
- **AT Data**: Used for filing patterns and tax liability
- **TRT Data**: Can be used for additional filing pattern analysis

### Future Enhancements

- Machine learning-based recommendations
- Pattern learning integration
- Personalized recommendations based on case history

