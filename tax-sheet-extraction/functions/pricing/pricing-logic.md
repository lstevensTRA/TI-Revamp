# Pricing Logic

## Current Status

⚠️ **INCOMPLETE** - Endpoint exists but returns placeholder

**Endpoint**: `GET /analysis/pricing-model/{case_id}`

**File**: `backend/app/routes/analysis_routes.py:341`

**Current Implementation**:
```python
@router.get("/pricing-model/{case_id}", tags=["Analysis"], response_model=PricingModelResponse)
def pricing_model(case_id: str):
    return {"message": "Pricing model endpoint - to be implemented"}
```

---

## Pricing Data Sources

### Services CSV

**File**: `backend/app/utils/services.csv`

**Structure**: Service ID, Service Name, Category, Active

**Purpose**: Maps service names to service IDs for Logiqs

**Example Services**:
- Tax Consultation Fee (ID: 1027)
- Cost Segregation (ID: 1031)
- Onboarding Fee (ID: 1034)
- Processing and Handling Fee (ID: 1035)
- Legal Filing Fee (ID: 1036)
- IRS Transcript Service Fee (ID: 1044)
- Tax Prep Personal with IRS Transcript Service Fee (ID: 1047)
- Tax Prep Fee 1099 (ID: 1049)
- Tax Prep Fee Personal W2 (ID: 1050)
- Tax Prep Fee 1099 2 (ID: 1051)

### Logiqs Case Data

**Fields Used**:
- `TotalDebt` / `TotalDebtAmount` - Total tax debt
- `ResolutionFee` / `ResolutionFees` / `ResolutionFeeAmount` - Resolution fees
- `Upsale Pricing Agent` - Agent who set pricing
- `Upsale Complete Date` - Date pricing was finalized

**Location**: Logiqs TPS API `/Case/Case` endpoint

---

## Pricing in TI Sheet

### Logiqs Upload Tab

**Fields**:
- `Total Assigned Fees` - Total fees for services
- `Upsale Pricing Agent` - Agent name
- `Upsale Complete Date` - Date pricing completed
- `Services Per TI Sheet` - List of selected services

**Purpose**: Read from TI sheet and upload to Logiqs

**Function**: `read_logiqs_upload(worksheet)` in `backend/app/utils/logiqs_fill.py`

---

## Service Mapping

### Function: `map_selected_services_to_ids()`

**File**: `backend/app/utils/logiqs_fill.py:291`

**Purpose**: Map service names from sheet to service IDs

**Process**:
1. Load service IDs from CSV
2. Normalize service names
3. Match selected services to IDs
4. Return list of service IDs (max 7)

**Logic**:
- Explicit selection (checkbox) takes priority
- Fallback to implicit selection
- Limit to 7 services

---

## Pricing Model Response Schema

**File**: `backend/app/models/response_models.py:942`

```python
class PricingModelResponse(BaseModel):
    case_id: str
    pricing_data: Dict[str, Any]
```

**Expected Structure** (to be implemented):
```json
{
  "case_id": "12345",
  "pricing_data": {
    "base_price": 500,
    "addons": [
      {"service": "Tax Consultation", "price": 200},
      {"service": "IRS Transcript Service", "price": 150}
    ],
    "total": 850,
    "pricing_agent": "Agent Name",
    "pricing_date": "2024-01-15"
  }
}
```

---

## Pricing Calculation Logic (To Be Implemented)

### Potential Factors

1. **Case Complexity**
   - Complexity Score (udf91 in Logiqs)
   - Number of tax years
   - Amount of debt
   - Number of forms/documents

2. **Services Required**
   - Base service fees
   - Add-on services
   - Service combinations

3. **Debt Amount**
   - May affect base pricing
   - May affect resolution fee structure

4. **Agent/Rep Assignment**
   - Different agents may have different pricing
   - Upsale pricing agent sets final price

---

## Logiqs Integration

### UpdateCase Payload

**Function**: `build_updatecase_payload()`

**File**: `backend/app/utils/logiqs_fill.py:381`

**Service Fields**:
- `ServiceID` - Primary service
- `ServiceID1` through `ServiceID6` - Additional services (max 7 total)

**UDF Fields**:
- `udf13` - TI Rep
- `udf28` - Upsale Complete Date
- `udf29` - Tax Liability
- `udf53` - Assigned SO
- `udf73` - Upsale Pricing Agent
- `udf91` - Complexity Score

---

## Missing Components

1. **Pricing Calculation Formula** - Not documented
2. **Pricing Rules** - Not documented
3. **Service Pricing Table** - Only IDs, no prices
4. **Complexity Score Calculation** - Referenced but not documented
5. **Pricing Agent Logic** - How agent affects pricing unclear

---

## Questions for Team

1. How is base pricing calculated?
2. How do add-on services affect pricing?
3. How does complexity score affect pricing?
4. How does debt amount affect pricing?
5. Are there pricing tiers or packages?
6. How is pricing agent assignment determined?
7. What is the pricing approval workflow?

---

## Related Files

- `backend/app/utils/services.csv` - Service IDs and names
- `backend/app/utils/logiqs_fill.py` - Logiqs pricing integration
- `backend/app/routes/analysis_routes.py:341` - Pricing endpoint (placeholder)
- `backend/app/models/response_models.py:942` - Pricing response model

