# Complete API to Database Mapping Guide

**For Development Team: Send Data Directly to Database Instead of Google Sheets**

This document provides a complete mapping from API calls → API response fields → Database tables/columns → Calculated fields.

---

## Table of Contents

1. [TiParser AT API Mapping](#tiparser-at-api-mapping)
2. [TiParser WI API Mapping](#tiparser-wi-api-mapping)
3. [CaseHelper Interview API Mapping](#casehelper-interview-api-mapping)
4. [Calculated Fields Reference](#calculated-fields-reference)
5. [Quick Reference Tables](#quick-reference-tables)

---

## TiParser AT API Mapping

### API Endpoint
```
GET https://tiparser.onrender.com/analysis/at/{case_id}
Headers: x-api-key: sk_BIWGmwZeahwOyI9ytZNMnZmM_mY1SOcpl4OXlmFpJvA
```

### API Response Structure
```json
{
  "records": [
    {
      "tax_year": "2023",           // OR "year" OR "taxYear"
      "filing_status": "MFJ",       // OR "FilingStatus"
      "adjusted_gross_income": 50000.00,  // OR "adjustedGrossIncome"
      "tax_per_return": 7500.00,    // OR "TaxPerReturn"
      "account_balance": 12000.00,  // OR "accountBalance"
      "return_filed": true,         // OR "returnFiled"
      "return_filed_date": "2023-04-15",  // OR "returnFiledDate"
      "transactions": [
        {
          "code": "150",            // OR "Code" OR "transaction_code"
          "date": "2023-04-15",     // OR "Date" OR "activity_date"
          "explanation": "Return filed / tax assessed",  // OR "Explanation" OR "description"
          "amount": 7500.00         // OR "Amount" OR "data"
        }
      ]
    }
  ]
}
```

### Database Mapping

#### → `tax_years` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| `record.tax_year` | `year`, `taxYear` | `year` | INTEGER | Parse year from string (extract 4 digits) | Required |
| `record.filing_status` | `FilingStatus` | `filing_status` | TEXT | Direct copy | Default: "Single" |
| `record.adjusted_gross_income` | `adjustedGrossIncome` | `calculated_agi` | DECIMAL(15,2) | Convert to decimal, null if empty | |
| `record.tax_per_return` | `TaxPerReturn` | `calculated_tax_liability` | DECIMAL(15,2) | Convert to decimal, null if empty | |
| `record.account_balance` | `accountBalance` | `calculated_account_balance` | DECIMAL(15,2) | Convert to decimal, null if empty | |
| Transaction code 150 found | (calculated) | `return_filed` | BOOLEAN | Set to TRUE if transaction code 150 exists | |
| Transaction code 150 date | (calculated) | `return_filed_date` | DATE | Extract date from transaction with code 150 | |

**Code Reference**: `backend/app/services/data_saver.py:127-286`

#### → `account_activity` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| `txn.code` | `Code`, `transaction_code` | `irs_transaction_code` | TEXT | Direct copy | **Required** |
| `txn.date` | `Date`, `activity_date` | `activity_date` | DATE | Parse date string | **Required** |
| `txn.explanation` | `Explanation`, `description` | `explanation` | TEXT | Direct copy, fallback to rule.meaning | |
| `txn.amount` | `Amount`, `data` | `amount` | DECIMAL(15,2) | Convert to decimal | |
| (from `at_transaction_rules` lookup) | - | `calculated_transaction_type` | TEXT | Lookup `at_transaction_rules.transaction_type` by code | |
| (from `at_transaction_rules` lookup) | - | `affects_balance` | BOOLEAN | Lookup `at_transaction_rules.affects_balance` | Default: FALSE |
| (from `at_transaction_rules` lookup) | - | `affects_csed` | BOOLEAN | Lookup `at_transaction_rules.affects_csed` | Default: FALSE |
| (from `at_transaction_rules` lookup) | - | `indicates_collection_action` | BOOLEAN | Lookup `at_transaction_rules.indicates_collection_action` | Default: FALSE |

**Foreign Key**: `tax_year_id` → `tax_years.id` (from parent record)

**Code Reference**: `backend/app/services/data_saver.py:202-251`

#### → `csed_tolling_events` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| (from `at_transaction_rules` lookup) | - | `tolling_type` | TEXT | If `starts_csed` = TRUE, set to "assessment" | |
| (from `at_transaction_rules` lookup) | - | `additional_toll_days` | INTEGER | Lookup `at_transaction_rules.csed_toll_days` | |
| `txn.code` | - | `start_code` | TEXT | Transaction code that triggers CSED | |
| `txn.date` | - | `start_date` | DATE | Date of CSED event | |

**Foreign Key**: `tax_year_id` → `tax_years.id`

**Code Reference**: `backend/app/services/data_saver.py:253-272`

---

## TiParser WI API Mapping

### API Endpoint
```
GET https://tiparser.onrender.com/analysis/wi/{case_id}
Headers: x-api-key: sk_BIWGmwZeahwOyI9ytZNMnZmM_mY1SOcpl4OXlmFpJvA
```

### API Response Structure
```json
{
  "forms": [
    {
      "Year": "2023",              // OR "year" OR "tax_year"
      "Form": "W-2",               // OR "form" OR "form_type"
      "Category": "Non-SE",         // OR "category"
      "FilingStatus": "MFJ",        // OR "filing_status"
      "Issuer": {
        "ID": "12-3456789",        // OR "id"
        "Name": "Acme Corp",        // OR "name" OR "company"
        "Address": "123 Main St"    // OR "address"
      },
      "Recipient": {
        "ID": "123-45-6789",       // OR "id"
        "Name": "John Doe",        // OR "name"
        "Address": "456 Oak Ave"   // OR "address"
      },
      "Fields": {
        "Wages, Tips, and Other Compensation": 50000.00,
        "Federal income tax withheld": 5000.00
        // ... other form-specific fields
      },
      "Income": 50000.00,          // OR "income" OR "gross_income"
      "Withholding": 5000.00,     // OR "withholding" OR "federal_withholding"
      "combined_income": 55000.00
    }
  ]
}
```

### Database Mapping

#### → `tax_years` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| `form.Year` | `year`, `tax_year` | `year` | INTEGER | Parse year from string | |
| `form.FilingStatus` | `filing_status` | `filing_status` | TEXT | Direct copy | Default: "Single" |

**Code Reference**: `backend/app/services/data_saver.py:317-323`

#### → `income_documents` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| `form.Form` | `form`, `form_type` | `document_type` | TEXT | Direct copy | **Required** |
| `form.Income` | `income`, `gross_income` | `gross_amount` | DECIMAL(15,2) | Convert to decimal | |
| `form.Withholding` | `withholding`, `federal_withholding` | `federal_withholding` | DECIMAL(15,2) | Convert to decimal | |
| (from `wi_type_rules` lookup) | `form.Category` | `calculated_category` | TEXT | Lookup `wi_type_rules.category` by form_code | Values: "SE", "Non-SE", "Neither" |
| (from `wi_type_rules` lookup) | - | `is_self_employment` | BOOLEAN | Lookup `wi_type_rules.is_self_employment` | Default: FALSE |
| (from `wi_type_rules` lookup) | - | `include_in_projection` | BOOLEAN | Lookup `wi_type_rules.include_in_projection` | Default: TRUE |
| `issuer.id` | `issuer.ID` | `issuer_id` | TEXT | Extract from nested Issuer object | |
| `issuer.name` | `issuer.Name` | `issuer_name` | TEXT | Extract from nested Issuer object | |
| `issuer.address` | `issuer.Address` | `issuer_address` | TEXT | Extract from nested Issuer object | |
| `recipient.id` | `recipient.ID` | `recipient_id` | TEXT | Extract from nested Recipient object | |
| `recipient.name` | `recipient.Name` | `recipient_name` | TEXT | Extract from nested Recipient object | |
| `recipient.address` | `recipient.Address` | `recipient_address` | TEXT | Extract from nested Recipient object | |
| `form` (entire object) | - | `fields` | JSONB | Store entire form object as JSONB | |
| `gross_amount + withholding` (calculated) | - | `combined_income` | DECIMAL(15,2) | Sum of gross_amount + federal_withholding | |

**Foreign Key**: `tax_year_id` → `tax_years.id`

**Code Reference**: `backend/app/services/data_saver.py:348-377`

#### → `employment_information` Table (W-2 forms only)

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| (calculated from recipient) | - | `person_type` | TEXT | Detect if taxpayer or spouse from recipient SSN | Values: "taxpayer", "spouse" |
| `issuer.name` | `issuer.Name`, `issuer.company` | `employer_name` | TEXT | Extract from nested Issuer object | Only if Form = "W-2" |
| `issuer.address` | `issuer.Address` | `employer_address` | TEXT | Extract from nested Issuer object | Only if Form = "W-2" |
| `gross_amount` | - | `gross_annual_income` | DECIMAL(15,2) | Direct copy | Only if Form = "W-2" |
| `gross_annual_income / 12` (calculated) | - | `gross_monthly_income` | DECIMAL(15,2) | Divide annual by 12 | Only if Form = "W-2" |
| `is_self_employment` (from rule) | - | `is_self_employed` | BOOLEAN | From `wi_type_rules.is_self_employment` | Only if Form = "W-2" |

**Foreign Key**: `case_id` → `cases.id`

**Unique Constraint**: `(case_id, person_type)`

**Code Reference**: `backend/app/services/data_saver.py:456-502`

#### → `income_sources` Table

| API Response Field | Alternative Names | Database Column | Data Type | Transformation | Notes |
|-------------------|-------------------|-----------------|-----------|----------------|-------|
| (calculated from recipient) | - | `person_type` | TEXT | Detect if taxpayer or spouse | Values: "taxpayer", "spouse", "other" |
| (mapped from form_type) | - | `income_type` | TEXT | Map form to type: W-2→"wages", 1099-NEC→"self_employment", etc. | |
| `gross_amount` | - | `amount` | DECIMAL(15,2) | Direct copy | Annual amount |
| (hardcoded) | - | `frequency` | TEXT | Always "annual" | |
| `rule.category` (from lookup) | - | `description` | TEXT | From `wi_type_rules.category` | |

**Foreign Key**: `case_id` → `cases.id`

**Code Reference**: `backend/app/services/data_saver.py:520-547`

---

## CaseHelper Interview API Mapping

### API Endpoint
```
GET https://casehelper-backend.onrender.com/api/cases/{case_id}/interview
Headers: Authorization: Bearer {token}
         X-API-Key: {api_key} (optional)
```

### API Response Structure
```json
{
  "employment": {
    "clientEmployer": "Acme Corp",
    "clientStartWorkingDate": "2020-01-15",
    "clientGrossIncome": 60000.00,
    "clientNetIncome": 48000.00,
    "clientFrequentlyPaid": "biweekly",
    "clientHouseMembers": "4",
    "clientNextTaxReturn": "2024",
    "clientSpouseClaim": "Yes",
    "clientLengthofresidency": "10 years",
    "clientOccupancyStatus": "Own",
    "spouseEmployer": "Tech Inc",
    "spouseStartWorkingDate": "2019-06-01",
    "spouseGrossIncome": 45000.00,
    "spouseNetIncome": 36000.00,
    "spouseFrequentlyPaid": "monthly",
    "spouseHouseMembers": "4",
    "spouseNextTaxReturn": "2024",
    "spouseSpouseClaim": "Yes",
    "spouseLengthofresidency": "10 years",
    "spouseOccupancyStatus": "Own"
  },
  "assets": {
    "bankAccounts": {
      "accountsData": 5000.00,
      "accountsGrid": [
        {
          "type": "checking",
          "fullName": "Chase Checking",
          "balance": 3000.00
        }
      ]
    },
    "cashOnHand": 500.00,
    "investments": {
      "investmentMarketValue": 10000.00,
      "investmentLoan": 0.00
    },
    "lifeInsurance": {
      "insuranceMarketValue": 50000.00,
      "insuranceLoan": 0.00
    },
    "retirement": {
      "retirementMarketValue": 100000.00,
      "retirementLoan": 0.00
    },
    "realProperty": {
      "realEstateMarketValue": 300000.00,
      "realEstateLoan": 200000.00,
      "propertyGrid": [
        {
          "propertyAddress": "123 Main St",
          "currentValue": 300000.00,
          "purchasedDate": "2015-01-01",
          "purchasedPrice": 250000.00,
          "monthlyPayment": 1500.00,
          "loanBalance": 200000.00,
          "finalPaymentDate": "2045-01-01"
        }
      ]
    },
    "vehicles": {
      "vehicle1MarketValue": 25000.00,
      "vehicle1Loan": 15000.00,
      "vehicle2MarketValue": 15000.00,
      "vehicle2Loan": 0.00,
      "vehiclesGrid": [
        {
          "year": 2020,
          "make": "Toyota",
          "model": "Camry",
          "currentValue": 25000.00,
          "mileage": 50000,
          "monthlyPayment": 400.00,
          "loanBalance": 15000.00,
          "finalPaymentDate": "2025-12-01"
        }
      ]
    },
    "personalEffects": {
      "personalEffectsMarketValue": 5000.00,
      "personalEffectsLoan": 0.00
    },
    "otherAssets": {
      "otherAssetsMarketValue": 2000.00,
      "otherAssetsLoan": 0.00
    }
  },
  "income": {
    "taxpayerIncome": {
      "wages": 60000.00,
      "socialSecurity": 0.00,
      "pension": 0.00
    },
    "spouseIncome": {
      "wages": 45000.00,
      "socialSecurity": 0.00,
      "pension": 0.00
    },
    "otherIncome": {
      "dividendsInterest": 1000.00,
      "rentalGross": 12000.00,
      "rentalExpenses": 6000.00,
      "distributions": 0.00,
      "alimony": 0.00,
      "childSupport": 0.00,
      "other": 500.00
    }
  },
  "expenses": {
    "familySize": {
      "under65": "3",
      "over65": "1"
    },
    "location": {
      "state": "CA",
      "county": "Los Angeles"
    },
    "foodClothingMisc": {
      "food": 800.00,
      "housekeeping": 100.00,
      "apparel": 200.00,
      "personalCare": 100.00,
      "misc": 150.00
    },
    "housing": {
      "mortgageLien1": 1500.00,
      "mortgageLien2": 0.00,
      "rent": 0.00,
      "insurance": 200.00,
      "propertyTax": 300.00,
      "utilities": {
        "gas": 100.00,
        "electricity": 150.00,
        "water": 50.00,
        "sewer": 30.00,
        "cable": 100.00,
        "trash": 20.00,
        "phone": 80.00
      }
    },
    "transportation": {
      "vehicleCount": "2",
      "publicTransportation": 0.00,
      "autoInsurance": 200.00,
      "autoPayment1": 400.00,
      "autoPayment2": 300.00
    },
    "healthcare": {
      "healthInsurance": 500.00,
      "prescriptions": 100.00,
      "copays": 50.00
    },
    "taxes": 200.00,
    "otherExpenses": [
      {
        "name": "Court Payments",
        "amount": 200.00
      }
    ]
  },
  "raw_data": {
    "IncomeAdditional1": 0.00,
    "IncomeAdditional2": 0.00,
    "ExpenseCourtPayments": 200.00,
    "ExpenseChildCare": 500.00,
    "ExpenseWholeLifeInsurance": 100.00,
    "ExpenseTermLifeInsurance": 50.00,
    "ExpenseAutoTotal": 700.00
  },
  "Result": {
    "Food": 1200.00,
    "Housekeeping": 150.00,
    "Apparel": 250.00,
    "PersonalCare": 100.00,
    "Misc": 200.00,
    "FoodClothingMiscTotal": 1900.00,
    "HealthOutOfPocket": 650.00,
    "PublicTrans": 0.00
  }
}
```

### Database Mapping

#### → `logiqs_raw_data` Table (Denormalized - for backward compatibility)

**Employment Section (Taxpayer - Column B):**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `employment.clientEmployer` | `b3` | B3 | TEXT | Direct copy |
| `employment.clientStartWorkingDate` | `b4` | B4 | DATE | Parse date string |
| `employment.clientGrossIncome` | `b5` | B5 | DECIMAL(15,2) | Convert to decimal |
| `employment.clientNetIncome` | `b6` | B6 | DECIMAL(15,2) | Convert to decimal |
| `employment.clientFrequentlyPaid` | `b7` | B7 | TEXT | Direct copy |

**Employment Section (Spouse - Column C):**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `employment.spouseEmployer` | `c3` | C3 | TEXT | Direct copy |
| `employment.spouseStartWorkingDate` | `c4` | C4 | DATE | Parse date string |
| `employment.spouseGrossIncome` | `c5` | C5 | DECIMAL(15,2) | Convert to decimal |
| `employment.spouseNetIncome` | `c6` | C6 | DECIMAL(15,2) | Convert to decimal |
| `employment.spouseFrequentlyPaid` | `c7` | C7 | TEXT | Direct copy |

**Household Section:**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `employment.clientHouseMembers` | `b10` | B10 | TEXT | Direct copy |
| `employment.clientNextTaxReturn` | `b11` | B11 | TEXT | Direct copy |
| `employment.clientSpouseClaim` | `b12` | B12 | TEXT | Direct copy |
| `employment.clientLengthofresidency` | `b13` | B13 | TEXT | Direct copy |
| `employment.clientOccupancyStatus` | `b14` | B14 | TEXT | Direct copy |
| `employment.spouseHouseMembers` | `c10` | C10 | TEXT | Direct copy |
| `employment.spouseNextTaxReturn` | `c11` | C11 | TEXT | Direct copy |
| `employment.spouseSpouseClaim` | `c12` | C12 | TEXT | Direct copy |
| `employment.spouseLengthofresidency` | `c13` | C13 | TEXT | Direct copy |
| `employment.spouseOccupancyStatus` | `c14` | C14 | TEXT | Direct copy |

**Assets Section (Market Values - Column B):**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `assets.bankAccounts.accountsData` (sum) | `b18` | B18 | DECIMAL(15,2) | Sum all account balances |
| `assets.cashOnHand` | `b19` | B19 | DECIMAL(15,2) | Convert to decimal |
| `assets.investments.investmentMarketValue` | `b20` | B20 | DECIMAL(15,2) | Convert to decimal |
| `assets.lifeInsurance.insuranceMarketValue` | `b21` | B21 | DECIMAL(15,2) | Convert to decimal |
| `assets.retirement.retirementMarketValue` | `b22` | B22 | DECIMAL(15,2) | Convert to decimal |
| `assets.realProperty.realEstateMarketValue` | `b23` | B23 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle1MarketValue` | `b24` | B24 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle2MarketValue` | `b25` | B25 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle3MarketValue` | `b26` | B26 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle4MarketValue` | `b27` | B27 | DECIMAL(15,2) | Convert to decimal |
| `assets.personalEffects.personalEffectsMarketValue` | `b28` | B28 | DECIMAL(15,2) | Convert to decimal |
| `assets.otherAssets.otherAssetsMarketValue` | `b29` | B29 | DECIMAL(15,2) | Convert to decimal |

**Assets Section (Loans - Column D):**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `assets.investments.investmentLoan` | `d20` | D20 | DECIMAL(15,2) | Convert to decimal |
| `assets.lifeInsurance.insuranceLoan` | `d21` | D21 | DECIMAL(15,2) | Convert to decimal |
| `assets.retirement.retirementLoan` | `d22` | D22 | DECIMAL(15,2) | Convert to decimal |
| `assets.realProperty.realEstateLoan` | `d23` | D23 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle1Loan` | `d24` | D24 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle2Loan` | `d25` | D25 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle3Loan` | `d26` | D26 | DECIMAL(15,2) | Convert to decimal |
| `assets.vehicles.vehicle4Loan` | `d27` | D27 | DECIMAL(15,2) | Convert to decimal |
| `assets.personalEffects.personalEffectsLoan` | `d28` | D28 | DECIMAL(15,2) | Convert to decimal |
| `assets.otherAssets.otherAssetsLoan` | `d29` | D29 | DECIMAL(15,2) | Convert to decimal |

**Income Section (Column B):**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `income.taxpayerIncome.wages` | `b33` | B33 | DECIMAL(15,2) | Convert to decimal |
| `income.taxpayerIncome.socialSecurity` | `b34` | B34 | DECIMAL(15,2) | Convert to decimal |
| `income.taxpayerIncome.pension` | `b35` | B35 | DECIMAL(15,2) | Convert to decimal |
| `income.spouseIncome.wages` | `b36` | B36 | DECIMAL(15,2) | Convert to decimal |
| `income.spouseIncome.socialSecurity` | `b37` | B37 | DECIMAL(15,2) | Convert to decimal |
| `income.spouseIncome.pension` | `b38` | B38 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.dividendsInterest` | `b39` | B39 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.rentalGross` | `b40` | B40 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.rentalExpenses` | `b41` | B41 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.distributions` | `b42` | B42 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.alimony` | `b43` | B43 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.childSupport` | `b44` | B44 | DECIMAL(15,2) | Convert to decimal |
| `income.otherIncome.other` | `b45` | B45 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.IncomeAdditional1` | `b46` | B46 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.IncomeAdditional2` | `b47` | B47 | DECIMAL(15,2) | Convert to decimal |

**Expenses Section:**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `expenses.familySize.under65` | `b50` | B50 | TEXT | Direct copy |
| `expenses.familySize.over65` | `b51` | B51 | TEXT | Direct copy |
| `expenses.location.state` | `b52` | B52 | TEXT | Direct copy |
| `expenses.location.county` | `b53` | B53 | TEXT | Direct copy |
| `expenses.foodClothingMisc.food` | `b56` | B56 | DECIMAL(15,2) | Convert to decimal |
| `expenses.foodClothingMisc.housekeeping` | `b57` | B57 | DECIMAL(15,2) | Convert to decimal |
| `expenses.foodClothingMisc.apparel` | `b58` | B58 | DECIMAL(15,2) | Convert to decimal |
| `expenses.foodClothingMisc.personalCare` | `b59` | B59 | DECIMAL(15,2) | Convert to decimal |
| `expenses.foodClothingMisc.misc` | `b60` | B60 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.mortgageLien1` | `b64` | B64 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.mortgageLien2` | `b65` | B65 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.rent` | `b66` | B66 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.insurance` | `b67` | B67 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.propertyTax` | `b68` | B68 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.gas` | `b69` | B69 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.electricity` | `b70` | B70 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.water` | `b71` | B71 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.sewer` | `b72` | B72 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.cable` | `b73` | B73 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.trash` | `b74` | B74 | DECIMAL(15,2) | Convert to decimal |
| `expenses.housing.utilities.phone` | `b75` | B75 | DECIMAL(15,2) | Convert to decimal |
| `expenses.healthcare.healthInsurance` | `b79` | B79 | DECIMAL(15,2) | Convert to decimal |
| `expenses.healthcare.prescriptions` | `b80` | B80 | DECIMAL(15,2) | Convert to decimal |
| `expenses.healthcare.copays` | `b81` | B81 | DECIMAL(15,2) | Convert to decimal |
| `expenses.taxes` | `b84` | B84 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.ExpenseCourtPayments` | `b87` | B87 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.ExpenseChildCare` | `b88` | B88 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.ExpenseWholeLifeInsurance` | `b89` | B89 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.ExpenseTermLifeInsurance` | `b90` | B90 | DECIMAL(15,2) | Convert to decimal |
| `expenses.transportation.vehicleCount` | `ak2` | AK2 | TEXT | Direct copy |
| `expenses.transportation.publicTransportation` | `ak4` | AK4 | DECIMAL(15,2) | Convert to decimal |
| `raw_data.ExpenseAutoTotal` | `ak5` | AK5 | DECIMAL(15,2) | Convert to decimal |
| `expenses.transportation.autoInsurance` | `ak6` | AK6 | DECIMAL(15,2) | Convert to decimal |
| `expenses.transportation.autoPayment1` | `ak7` | AK7 | DECIMAL(15,2) | Convert to decimal |
| `expenses.transportation.autoPayment2` | `ak8` | AK8 | DECIMAL(15,2) | Convert to decimal |

**IRS Standards Section:**

| API Response Field | Database Column | Excel Cell | Data Type | Transformation |
|-------------------|-----------------|------------|-----------|----------------|
| `Result.Food` | `c56` | C56 | DECIMAL(15,2) | Convert to decimal |
| `Result.Housekeeping` | `c57` | C57 | DECIMAL(15,2) | Convert to decimal |
| `Result.Apparel` | `c58` | C58 | DECIMAL(15,2) | Convert to decimal |
| `Result.PersonalCare` | `c59` | C59 | DECIMAL(15,2) | Convert to decimal |
| `Result.Misc` | `c60` | C60 | DECIMAL(15,2) | Convert to decimal |
| `Result.FoodClothingMiscTotal` | `c61_irs` | C61 | DECIMAL(15,2) | Convert to decimal |
| `Result.HealthOutOfPocket` | `c80` | C80 | DECIMAL(15,2) | Convert to decimal |
| `Result.PublicTrans` | `al4` | AL4 | DECIMAL(15,2) | Convert to decimal |

**JSONB Sections (stored as-is):**

| API Response Field | Database Column | Data Type | Notes |
|-------------------|-----------------|-----------|-------|
| `employment` (entire object) | `employment` | JSONB | Full employment object |
| `household` (constructed) | `household` | JSONB | Constructed from employment fields |
| `assets` (entire object) | `assets` | JSONB | Full assets object |
| `income` (entire object) | `income` | JSONB | Full income object |
| `expenses` (entire object) | `expenses` | JSONB | Full expenses object |
| `Result` (IRS standards) | `irs_standards` | JSONB | Full Result object |
| `interview_data` (entire response) | `raw_response` | JSONB | Complete API response |

**Code Reference**: `backend/app/services/data_saver.py:681-1033`

#### → Grid Tables

**`logiqs_raw_data_vehicles`** (from `assets.vehicles.vehiclesGrid[]`):

| API Response Field | Database Column | Data Type | Transformation |
|-------------------|-----------------|-----------|----------------|
| `vehicle.year` | `year` | INTEGER | Convert to integer |
| `vehicle.make` | `make` | TEXT | Direct copy |
| `vehicle.model` | `model` | TEXT | Direct copy |
| `vehicle.currentValue` | `current_value` | DECIMAL(15,2) | Convert to decimal |
| `vehicle.mileage` | `mileage` | INTEGER | Convert to integer |
| `vehicle.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | Convert to decimal |
| `vehicle.loanBalance` | `loan_balance` | DECIMAL(15,2) | Convert to decimal |
| `vehicle.finalPaymentDate` | `final_payment_date` | DATE | Parse date string |

**Foreign Key**: `logiqs_raw_data_id` → `logiqs_raw_data.id`

**Code Reference**: `backend/app/services/data_saver.py:952-975`

**`logiqs_raw_data_real_property`** (from `assets.realProperty.propertyGrid[]`):

| API Response Field | Database Column | Data Type | Transformation |
|-------------------|-----------------|-----------|----------------|
| `property.propertyAddress` | `property_address` | TEXT | Direct copy |
| `property.currentValue` | `current_value` | DECIMAL(15,2) | Convert to decimal |
| `property.purchasedDate` | `purchased_date` | DATE | Parse date string |
| `property.purchasedPrice` | `purchased_price` | DECIMAL(15,2) | Convert to decimal |
| `property.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | Convert to decimal |
| `property.loanBalance` | `loan_balance` | DECIMAL(15,2) | Convert to decimal |
| `property.finalPaymentDate` | `final_payment_date` | DATE | Parse date string |

**Foreign Key**: `logiqs_raw_data_id` → `logiqs_raw_data.id`

**Code Reference**: `backend/app/services/data_saver.py:977-996`

**`logiqs_raw_data_bank_accounts`** (from `assets.bankAccounts.accountsGrid[]`):

| API Response Field | Database Column | Data Type | Transformation |
|-------------------|-----------------|-----------|----------------|
| `account.type` | `type` | TEXT | Direct copy |
| `account.fullName` | `full_name` | TEXT | Direct copy |
| `account.balance` | `balance` | DECIMAL(15,2) | Convert to decimal |

**Foreign Key**: `logiqs_raw_data_id` → `logiqs_raw_data.id`

**Code Reference**: `backend/app/services/data_saver.py:998-1013`

**`logiqs_raw_data_other_expenses`** (from `expenses.otherExpenses[]`):

| API Response Field | Database Column | Data Type | Transformation |
|-------------------|-----------------|-----------|----------------|
| `expense.name` | `name` | TEXT | Direct copy |
| `expense.amount` | `amount` | DECIMAL(15,2) | Convert to decimal |

**Foreign Key**: `logiqs_raw_data_id` → `logiqs_raw_data.id`

**Code Reference**: `backend/app/services/data_saver.py:1015-1023`

---

#### → Normalized V2 Tables (Populated Directly from API)

**`household_information`** Table:

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| `expenses.familySize.under65` | `members_under_65` | INTEGER | Convert to integer | Default: 0 |
| `expenses.familySize.over65` | `members_over_65` | INTEGER | Convert to integer | Default: 0 |
| `employment.clientHouseMembers` | `total_household_members` | INTEGER | Convert to integer | Default: 1 |
| `employment.clientNextTaxReturn` | `taxpayer_next_tax_return` | TEXT | Direct copy | |
| `employment.clientSpouseClaim` | `taxpayer_spouse_claim` | TEXT | Direct copy | |
| `employment.spouseNextTaxReturn` | `spouse_next_tax_return` | TEXT | Direct copy | |
| `employment.spouseSpouseClaim` | `spouse_spouse_claim` | TEXT | Direct copy | |
| `employment.clientLengthofresidency` | `taxpayer_length_of_residency` | TEXT | Direct copy | |
| `employment.clientOccupancyStatus` | `taxpayer_occupancy_status` | TEXT | Direct copy | |
| `employment.spouseLengthofresidency` | `spouse_length_of_residency` | TEXT | Direct copy | |
| `employment.spouseOccupancyStatus` | `spouse_occupancy_status` | TEXT | Direct copy | |
| `expenses.location.state` | `state` | TEXT | Direct copy | |
| `expenses.location.county` | `county` | TEXT | Direct copy | |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_household_information()`

**`financial_accounts`** Table (from `assets.bankAccounts.accountsGrid[]`):

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| `account.type` | `account_type` | TEXT | Convert to lowercase, map to enum | Values: "checking", "savings", "investment", "retirement", "crypto", "other" |
| `account.fullName` | `institution_name` | TEXT | Direct copy | |
| `account.fullName` | `account_holder_name` | TEXT | Direct copy | |
| `account.balance` | `current_balance` | DECIMAL(15,2) | Convert to decimal | |
| (current date) | `as_of_date` | DATE | Set to CURRENT_DATE | |
| (first account) | `is_primary` | BOOLEAN | TRUE for first account, FALSE for others | |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_financial_accounts()`

**`real_property_v2`** Table (from `assets.realProperty.propertyGrid[]`):

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| (first property) | `property_type` | TEXT | "primary_residence" for first, "rental" for others | Values: "primary_residence", "rental", "vacation", "commercial", "land", "other" |
| `property.propertyAddress` | `address` | TEXT | Direct copy | **Required** |
| `property.currentValue` | `current_market_value` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `property.purchasedDate` | `purchase_date` | DATE | Parse date string | |
| `property.purchasedPrice` | `purchase_price` | DECIMAL(15,2) | Convert to decimal | |
| `property.loanBalance` | `mortgage_balance` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `property.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `property.finalPaymentDate` | `final_payment_date` | DATE | Parse date string | |
| (calculated) | `equity` | DECIMAL(15,2) | GENERATED: `current_market_value - mortgage_balance` | **Calculated Column** |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_real_property_v2()`

**`vehicles_v2`** Table (from `assets.vehicles.vehiclesGrid[]`):

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| (from make/model) | `vehicle_type` | TEXT | Infer from make: "truck", "motorcycle", "rv", default "car" | Values: "car", "truck", "motorcycle", "rv", "boat", "aircraft", "other" |
| `vehicle.year` | `year` | INTEGER | Convert to integer | |
| `vehicle.make` | `make` | TEXT | Direct copy | |
| `vehicle.model` | `model` | TEXT | Direct copy | |
| `vehicle.currentValue` | `current_value` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `vehicle.mileage` | `mileage` | INTEGER | Convert to integer | |
| `vehicle.loanBalance` | `loan_balance` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `vehicle.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | Convert to decimal | Default: 0 |
| `vehicle.finalPaymentDate` | `final_payment_date` | DATE | Parse date string | |
| (hardcoded) | `primary_use` | TEXT | Default: "personal" | Values: "personal", "business", "mixed" |
| (calculated) | `equity` | DECIMAL(15,2) | GENERATED: `current_value - loan_balance` | **Calculated Column** |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_vehicles_v2()`

**`monthly_expenses`** Table:

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| (mapped) | `expense_category` | TEXT | Map to category enum | Values: "food", "housekeeping", "apparel", "personal_care", "misc", "housing", "utilities", "transportation", "healthcare", "taxes", "insurance", "child_care", "court_payments", "other" |
| (mapped) | `expense_subcategory` | TEXT | Map to subcategory | e.g., "mortgage_1", "gas", "insurance" |
| `expenses.foodClothingMisc.food` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="food" |
| `expenses.foodClothingMisc.housekeeping` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housekeeping" |
| `expenses.foodClothingMisc.apparel` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="apparel" |
| `expenses.foodClothingMisc.personalCare` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="personal_care" |
| `expenses.foodClothingMisc.misc` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="misc" |
| `expenses.housing.mortgageLien1` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housing", subcategory="mortgage_1" |
| `expenses.housing.mortgageLien2` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housing", subcategory="mortgage_2" |
| `expenses.housing.rent` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housing", subcategory="rent" |
| `expenses.housing.insurance` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housing", subcategory="insurance" |
| `expenses.housing.propertyTax` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="housing", subcategory="property_tax" |
| `expenses.housing.utilities.gas` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="gas" |
| `expenses.housing.utilities.electricity` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="electricity" |
| `expenses.housing.utilities.water` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="water" |
| `expenses.housing.utilities.sewer` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="sewer" |
| `expenses.housing.utilities.cable` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="cable" |
| `expenses.housing.utilities.trash` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="trash" |
| `expenses.housing.utilities.phone` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="utilities", subcategory="phone" |
| `expenses.healthcare.healthInsurance` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="healthcare", subcategory="insurance" |
| `expenses.healthcare.prescriptions` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="healthcare", subcategory="prescriptions" |
| `expenses.healthcare.copays` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="healthcare", subcategory="copays" |
| `expenses.transportation.autoPayment1` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="transportation", subcategory="auto_payment_1" |
| `expenses.transportation.autoPayment2` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="transportation", subcategory="auto_payment_2" |
| `expenses.transportation.autoInsurance` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="transportation", subcategory="auto_insurance" |
| `expenses.taxes` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="taxes" |
| `raw_data.ExpenseCourtPayments` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="court_payments" |
| `raw_data.ExpenseChildCare` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="child_care" |
| `raw_data.ExpenseWholeLifeInsurance` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="insurance", subcategory="whole_life" |
| `raw_data.ExpenseTermLifeInsurance` | `amount` | DECIMAL(15,2) | Convert to decimal | For category="insurance", subcategory="term_life" |
| (hardcoded) | `frequency` | TEXT | Always "monthly" | |
| (calculated) | `normalized_monthly_amount` | DECIMAL(15,2) | GENERATED: Based on frequency conversion | **Calculated Column** |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_monthly_expenses()`

**`income_sources`** Table:

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| (hardcoded) | `person_type` | TEXT | "taxpayer" for taxpayerIncome, "spouse" for spouseIncome, "joint" for otherIncome | Values: "taxpayer", "spouse", "joint", "other" |
| (mapped) | `income_type` | TEXT | Map field name to type enum | Values: "wages", "social_security", "pension", "dividends_interest", "rental_gross", "rental_expenses", "distributions", "alimony", "child_support", "other", "additional_1", "additional_2" |
| `income.taxpayerIncome.wages` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="taxpayer", income_type="wages" |
| `income.taxpayerIncome.socialSecurity` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="taxpayer", income_type="social_security" |
| `income.taxpayerIncome.pension` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="taxpayer", income_type="pension" |
| `income.spouseIncome.wages` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="spouse", income_type="wages" |
| `income.spouseIncome.socialSecurity` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="spouse", income_type="social_security" |
| `income.spouseIncome.pension` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="spouse", income_type="pension" |
| `income.otherIncome.dividendsInterest` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="dividends_interest" |
| `income.otherIncome.rentalGross` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="rental_gross" |
| `income.otherIncome.rentalExpenses` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="rental_expenses" |
| `income.otherIncome.distributions` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="distributions" |
| `income.otherIncome.alimony` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="alimony" |
| `income.otherIncome.childSupport` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="child_support" |
| `income.otherIncome.other` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="joint", income_type="other" |
| `raw_data.IncomeAdditional1` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="other", income_type="additional_1" |
| `raw_data.IncomeAdditional2` | `amount` | DECIMAL(15,2) | Convert to decimal | For person_type="other", income_type="additional_2" |
| (hardcoded) | `frequency` | TEXT | Always "annual" | |
| (calculated) | `normalized_monthly_amount` | DECIMAL(15,2) | GENERATED: Based on frequency conversion | **Calculated Column** |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_income_sources()`

**`irs_standards`** Table:

| API Response Field | Database Column | Data Type | Transformation | Notes |
|-------------------|-----------------|-----------|----------------|-------|
| (calculated) | `household_size` | INTEGER | Sum of under65 + over65 | Default: 1 |
| `expenses.location.state` | `state` | TEXT | Direct copy | **Required** |
| `expenses.location.county` | `county` | TEXT | Direct copy | |
| `Result.Food` | `food_standard` | DECIMAL(15,2) | Convert to decimal | |
| `Result.Housekeeping` | `housekeeping_standard` | DECIMAL(15,2) | Convert to decimal | |
| `Result.Apparel` | `apparel_standard` | DECIMAL(15,2) | Convert to decimal | |
| `Result.PersonalCare` | `personal_care_standard` | DECIMAL(15,2) | Convert to decimal | |
| `Result.Misc` | `misc_standard` | DECIMAL(15,2) | Convert to decimal | |
| (calculated) | `food_clothing_misc_total` | DECIMAL(15,2) | GENERATED: Sum of food + housekeeping + apparel + personal_care + misc | **Calculated Column** |
| `Result.PublicTrans` | `public_transportation_standard` | DECIMAL(15,2) | Convert to decimal | |
| `Result.HealthOutOfPocket` | `health_out_of_pocket_standard` | DECIMAL(15,2) | Convert to decimal | |

**Code Reference**: `backend/app/services/logiqs_v2_populator.py:populate_irs_standards()`

---

## Calculated Fields Reference

### Database Calculated Columns (GENERATED ALWAYS AS)

These columns are automatically calculated by the database:

#### `real_property_v2.equity`
```sql
GENERATED ALWAYS AS (current_market_value - mortgage_balance) STORED
```
**Excel Equivalent**: Manual calculation in Excel
**Source**: `supabase/migrations/20250127000014_normalized_schema_v2.sql:155`

#### `vehicles_v2.equity`
```sql
GENERATED ALWAYS AS (current_value - loan_balance) STORED
```
**Excel Equivalent**: Manual calculation in Excel
**Source**: `supabase/migrations/20250127000014_normalized_schema_v2.sql:181`

#### `monthly_expenses.normalized_monthly_amount`
```sql
GENERATED ALWAYS AS (
    CASE frequency
        WHEN 'weekly' THEN amount * 4.33
        WHEN 'biweekly' THEN amount * 2.17
        WHEN 'semimonthly' THEN amount * 2
        WHEN 'monthly' THEN amount
        WHEN 'quarterly' THEN amount / 3
        WHEN 'annual' THEN amount / 12
        ELSE amount
    END
) STORED
```
**Excel Equivalent**: Manual conversion in Excel
**Source**: `supabase/migrations/20250127000014_normalized_schema_v2.sql:204-214`

#### `income_sources.normalized_monthly_amount`
```sql
GENERATED ALWAYS AS (
    CASE frequency
        WHEN 'weekly' THEN amount * 4.33
        WHEN 'biweekly' THEN amount * 2.17
        WHEN 'semimonthly' THEN amount * 2
        WHEN 'monthly' THEN amount
        WHEN 'quarterly' THEN amount / 3
        WHEN 'annual' THEN amount / 12
        ELSE amount
    END
) STORED
```
**Excel Equivalent**: Manual conversion in Excel
**Source**: `supabase/migrations/20250127000014_normalized_schema_v2.sql:241-251`

#### `irs_standards.food_clothing_misc_total`
```sql
GENERATED ALWAYS AS (
    COALESCE(food_standard, 0) + 
    COALESCE(housekeeping_standard, 0) + 
    COALESCE(apparel_standard, 0) + 
    COALESCE(personal_care_standard, 0) + 
    COALESCE(misc_standard, 0)
) STORED
```
**Excel Equivalent**: `=SUM(C56:C60)` or `Result.FoodClothingMiscTotal`
**Source**: `supabase/migrations/20250127000014_normalized_schema_v2.sql:274-280`

---

### Database Functions (Replacing Excel Formulas)

#### `calculate_total_monthly_income(p_case_id UUID)`
**Excel Formula**: `=SUM('logiqs raw data'!AL7:AL8)`  
**What It Does**: Sums `gross_monthly_income` from `employment_information` for taxpayer + spouse  
**Returns**: `(taxpayer_income, spouse_income, other_income, total_income)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

**Usage**:
```sql
SELECT * FROM calculate_total_monthly_income('case-uuid-here');
```

#### `calculate_total_monthly_expenses(p_case_id UUID)`
**Excel Formula**: `=SUM('logiqs raw data'!AK7:AK8)`  
**What It Does**: Sums `normalized_monthly_amount` from `monthly_expenses`  
**Returns**: `(total_expenses, irs_standards_total, actual_expenses_total, allowable_expenses)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

**Usage**:
```sql
SELECT * FROM calculate_total_monthly_expenses('case-uuid-here');
```

#### `calculate_disposable_income(p_case_id UUID)`
**Excel Formula**: `D186 - E186` (Total Income - Total Expenses)  
**What It Does**: Calculates disposable income using `calculate_total_monthly_income()` - `calculate_total_monthly_expenses()`  
**Returns**: `(gross_income, total_expenses, irs_standards_total, actual_expenses_total, allowable_expenses, disposable_income)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

**Usage**:
```sql
SELECT * FROM calculate_disposable_income('case-uuid-here');
```

#### `get_irs_food_clothing_misc_total(p_case_id UUID)`
**Excel Formula**: `='Logiqs Raw Data'!c61`  
**What It Does**: Returns `food_clothing_misc_total` from `irs_standards` table  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_irs_housing_standard(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!C76`  
**What It Does**: Returns `housing_standard` from `irs_standards` table  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_health_insurance_expense(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!B79`  
**What It Does**: Sums `normalized_monthly_amount` from `monthly_expenses` where `category='healthcare'` and `subcategory='insurance'`  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_health_out_of_pocket(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!c80`  
**What It Does**: Returns `health_out_of_pocket_standard` from `irs_standards` table  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_court_payments_expense(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!B87`  
**What It Does**: Sums `normalized_monthly_amount` from `monthly_expenses` where `category='court_payments'`  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_child_care_expense(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!B88`  
**What It Does**: Sums `normalized_monthly_amount` from `monthly_expenses` where `category='child_care'`  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `get_term_life_insurance_expense(p_case_id UUID)`
**Excel Formula**: `='logiqs raw data'!B90`  
**What It Does**: Sums `normalized_monthly_amount` from `monthly_expenses` where `category='insurance'` and `subcategory='term_life'`  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

#### `calculate_estimated_agi(p_case_id UUID, p_year INTEGER)`
**Excel Formula**: `Total Income - (SE Income * 0.0765)`  
**What It Does**: Calculates estimated AGI from `income_documents` for a specific year  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

**Usage**:
```sql
SELECT calculate_estimated_agi('case-uuid-here', 2023);
```

#### `get_projected_balance(p_case_id UUID, p_tax_period TEXT)`
**Excel Formula**: `=iferror(if(B9>0,vlookup(B9,'Tax Projection'!$A$43:$B$57,2,False),"")`  
**What It Does**: Replaces VLOOKUP with direct lookup from `tax_projections` table  
**Returns**: `DECIMAL(15,2)`  
**Source**: `supabase/migrations/20250127000016_excel_formulas_to_database.sql`

**Usage**:
```sql
SELECT get_projected_balance('case-uuid-here', '2023');
```

---

### Other Calculated Fields

#### `income_documents.combined_income`
**Calculation**: `gross_amount + federal_withholding`  
**Excel Equivalent**: Manual sum in Excel  
**Source**: `backend/app/services/data_saver.py:364-365`

#### `employment_information.gross_monthly_income`
**Calculation**: `gross_annual_income / 12`  
**Excel Equivalent**: Manual division in Excel  
**Source**: `backend/app/services/data_saver.py:477`

#### `tax_projections.combined_income`
**Calculation**: `tp_income + spouse_income`  
**Excel Equivalent**: Manual sum in Excel  
**Source**: `backend/app/services/processing.py:146`

#### `tax_projections.combined_withholding`
**Calculation**: `tp_withholding + spouse_withholding`  
**Excel Equivalent**: Manual sum in Excel  
**Source**: `backend/app/services/processing.py:147`

---

## Quick Reference Tables

### API Endpoints Summary

| API | Endpoint | Method | Headers | Response Structure |
|-----|----------|--------|---------|-------------------|
| **TiParser AT** | `/analysis/at/{case_id}` | GET | `x-api-key: sk_...` | `{records: [{tax_year, transactions: [...]}]}` |
| **TiParser WI** | `/analysis/wi/{case_id}` | GET | `x-api-key: sk_...` | `{forms: [{Year, Form, Issuer, Recipient, Income, Withholding}]}` |
| **CaseHelper Interview** | `/api/cases/{case_id}/interview` | GET | `Authorization: Bearer {token}` | `{employment, assets, income, expenses, Result}` |

### Database Tables Summary

| Table | Primary Source | Key Fields | Foreign Keys |
|-------|---------------|------------|--------------|
| `cases` | Created from case_id | `case_number`, `status_code` | - |
| `tax_years` | AT API, WI API | `year`, `filing_status`, `calculated_agi` | `case_id` → `cases.id` |
| `account_activity` | AT API transactions | `irs_transaction_code`, `activity_date`, `amount` | `tax_year_id` → `tax_years.id` |
| `income_documents` | WI API forms | `document_type`, `gross_amount`, `federal_withholding` | `tax_year_id` → `tax_years.id` |
| `employment_information` | WI API (W-2 only) | `person_type`, `employer_name`, `gross_monthly_income` | `case_id` → `cases.id` |
| `income_sources` | WI API (all forms) | `person_type`, `income_type`, `amount` | `case_id` → `cases.id` |
| `logiqs_raw_data` | Interview API | 100+ cell reference columns + JSONB | `case_id` → `cases.id` |
| `household_information` | Interview API | `total_household_members`, `state`, `county` | `case_id` → `cases.id` |
| `financial_accounts` | Interview API (bankAccounts.accountsGrid) | `account_type`, `current_balance` | `case_id` → `cases.id` |
| `real_property_v2` | Interview API (realProperty.propertyGrid) | `address`, `current_market_value`, `mortgage_balance` | `case_id` → `cases.id` |
| `vehicles_v2` | Interview API (vehicles.vehiclesGrid) | `make`, `model`, `current_value`, `loan_balance` | `case_id` → `cases.id` |
| `monthly_expenses` | Interview API (expenses section) | `expense_category`, `amount`, `frequency` | `case_id` → `cases.id` |
| `income_sources` (V2) | Interview API (income section) | `person_type`, `income_type`, `amount` | `case_id` → `cases.id` |
| `irs_standards` | Interview API (Result section) | `food_standard`, `housing_standard`, etc. | `case_id` → `cases.id` |
| `tax_projections` | Calculated from `income_documents` | `tax_period`, `tp_income`, `spouse_income` | `case_id` → `cases.id` |
| `csed_tolling_events` | AT API (transaction rules) | `tolling_type`, `start_code`, `start_date` | `tax_year_id` → `tax_years.id` |

### Transformation Functions Reference

| Function | Purpose | Input | Output |
|----------|---------|-------|--------|
| `_parse_year(year_str)` | Extract year from string | `"2023"`, `"2023 TP"`, `2023` | `2023` (INTEGER) |
| `_to_decimal(value)` | Convert to DECIMAL(15,2) | `"5000.00"`, `5000`, `"$5,000.00"`, `None` | `5000.00` or `None` |
| `_parse_date(date_str)` | Parse date string | `"2023-04-15"`, `"04/15/2023"` | `DATE` or `None` |
| `_detect_person_type(recipient, form)` | Determine taxpayer vs spouse | Recipient object, Form object | `"taxpayer"` or `"spouse"` |
| `_income_type_from_form(form_type)` | Map form to income type | `"W-2"`, `"1099-NEC"` | `"wages"`, `"self_employment"`, etc. |
| `safe_get(data, *keys, default)` | Safely get nested dict values | Dict, key path, default | Value or default |
| `safe_decimal(value)` | Safely convert to decimal | Any value | `DECIMAL(15,2)` or `None` |
| `safe_date(value)` | Safely convert to date | Any value | `DATE` or `None` |
| `safe_int(value, default)` | Safely convert to integer | Any value | `INTEGER` or default |

---

## Implementation Guide for Dev Team

### Step 1: Call APIs
```python
# AT API
at_response = requests.get(
    f"https://tiparser.onrender.com/analysis/at/{case_id}",
    headers={"x-api-key": "sk_..."}
)
at_data = at_response.json()

# WI API
wi_response = requests.get(
    f"https://tiparser.onrender.com/analysis/wi/{case_id}",
    headers={"x-api-key": "sk_..."}
)
wi_data = wi_response.json()

# Interview API
interview_response = requests.get(
    f"https://casehelper-backend.onrender.com/api/cases/{case_id}/interview",
    headers={"Authorization": f"Bearer {token}"}
)
interview_data = interview_response.json()
```

### Step 2: Transform and Save to Database

**For AT Data:**
```python
# For each record in at_data["records"]:
# 1. Create/update tax_years
# 2. Insert account_activity for each transaction
# 3. Create csed_tolling_events if applicable

# See: backend/app/services/data_saver.py:save_at_data()
```

**For WI Data:**
```python
# For each form in wi_data["forms"]:
# 1. Create/update tax_years
# 2. Insert income_documents
# 3. If W-2, insert/update employment_information
# 4. Insert income_sources

# See: backend/app/services/data_saver.py:save_wi_data()
```

**For Interview Data:**
```python
# 1. Save to logiqs_raw_data (denormalized, for backward compatibility)
# 2. Populate normalized V2 tables:
#    - household_information
#    - financial_accounts (from assets.bankAccounts.accountsGrid)
#    - real_property_v2 (from assets.realProperty.propertyGrid)
#    - vehicles_v2 (from assets.vehicles.vehiclesGrid)
#    - monthly_expenses (from expenses section)
#    - income_sources (from income section)
#    - irs_standards (from Result section)

# See: backend/app/services/logiqs_v2_populator.py:populate_all_v2_tables()
```

### Step 3: Use Calculated Fields

**Instead of Excel formulas, use database functions:**
```python
# Instead of: =SUM('logiqs raw data'!AL7:AL8)
total_income = supabase.rpc('calculate_total_monthly_income', {'p_case_id': case_uuid}).execute()

# Instead of: =SUM('logiqs raw data'!AK7:AK8)
total_expenses = supabase.rpc('calculate_total_monthly_expenses', {'p_case_id': case_uuid}).execute()

# Instead of: D186 - E186
disposable_income = supabase.rpc('calculate_disposable_income', {'p_case_id': case_uuid}).execute()

# Instead of: ='Logiqs Raw Data'!c61
irs_total = supabase.rpc('get_irs_food_clothing_misc_total', {'p_case_id': case_uuid}).execute()
```

---

## Complete Field Count Summary

### TiParser AT API
- **Unique fields per record**: 8 (tax_year, filing_status, adjusted_gross_income, tax_per_return, account_balance, return_filed, return_filed_date, transactions)
- **Unique fields per transaction**: 4 (code, date, explanation, amount)
- **Total fields saved**: 
  - `tax_years`: 7 fields
  - `account_activity`: 8 fields per transaction
  - `csed_tolling_events`: 5 fields per CSED event

### TiParser WI API
- **Unique fields per form**: 12 (Year, Form, Category, Issuer{3}, Recipient{3}, Fields, Income, Withholding)
- **Total fields saved**:
  - `tax_years`: 2 fields (year, filing_status)
  - `income_documents`: 13 fields per form
  - `employment_information`: 6 fields (W-2 only)
  - `income_sources`: 4 fields per form

### CaseHelper Interview API
- **Total unique fields**: 100+ fields across employment, assets, income, expenses, IRS standards
- **Total fields saved**:
  - `logiqs_raw_data`: 100+ cell reference columns + 6 JSONB sections
  - `logiqs_raw_data_vehicles`: 8 fields per vehicle
  - `logiqs_raw_data_real_property`: 7 fields per property
  - `logiqs_raw_data_bank_accounts`: 3 fields per account
  - `logiqs_raw_data_other_expenses`: 2 fields per expense
  - `household_information`: 13 fields
  - `financial_accounts`: 8 fields per account
  - `real_property_v2`: 12 fields per property (+ 1 calculated)
  - `vehicles_v2`: 10 fields per vehicle (+ 1 calculated)
  - `monthly_expenses`: 8 fields per expense (+ 1 calculated)
  - `income_sources` (V2): 5 fields per income source (+ 1 calculated)
  - `irs_standards`: 10 fields (+ 1 calculated)

---

## Excel Formula → Database Function Mapping

| Excel Cell | Excel Formula | Database Function | Database Table/Column |
|------------|---------------|-------------------|----------------------|
| D184 | `='Logiqs Raw Data'!c61` | `get_irs_food_clothing_misc_total(case_id)` | `irs_standards.food_clothing_misc_total` |
| D185 | `='logiqs raw data'!C76` | `get_irs_housing_standard(case_id)` | `irs_standards.housing_standard` |
| D186 | `=SUM('logiqs raw data'!AL7:AL8)` | `calculate_total_monthly_income(case_id)` | `employment_information.gross_monthly_income` (sum) |
| E186 | `=SUM('logiqs raw data'!AK7:AK8)` | `calculate_total_monthly_expenses(case_id)` | `monthly_expenses.normalized_monthly_amount` (sum) |
| D186 - E186 | (Disposable Income) | `calculate_disposable_income(case_id)` | Calculated from income - expenses |
| D189 | `='logiqs raw data'!B79` | `get_health_insurance_expense(case_id)` | `monthly_expenses` where category='healthcare', subcategory='insurance' |
| D190 | `='logiqs raw data'!c80` | `get_health_out_of_pocket(case_id)` | `irs_standards.health_out_of_pocket_standard` |
| D194 | `='logiqs raw data'!B87` | `get_court_payments_expense(case_id)` | `monthly_expenses` where category='court_payments' |
| D195 | `='logiqs raw data'!B88` | `get_child_care_expense(case_id)` | `monthly_expenses` where category='child_care' |
| D196 | `='logiqs raw data'!B90` | `get_term_life_insurance_expense(case_id)` | `monthly_expenses` where category='insurance', subcategory='term_life' |
| Tax Projection | `=iferror(vlookup(...))` | `get_projected_balance(case_id, tax_period)` | `tax_projections.projected_tax` |
| Estimated AGI | `Total Income - (SE Income * 0.0765)` | `calculate_estimated_agi(case_id, year)` | Calculated from `income_documents` |

---

## Data Flow Summary

```
API Calls
  ↓
[TiParser AT] → tax_years, account_activity, csed_tolling_events
[TiParser WI] → tax_years, income_documents, employment_information, income_sources
[CaseHelper Interview] → logiqs_raw_data + V2 normalized tables
  ↓
Database Tables (Normalized)
  ↓
Database Functions (Replace Excel Formulas)
  ↓
Frontend/API Queries
```

---

## Key Points for Dev Team

1. **All data goes directly to database** - No Google Sheets intermediate step
2. **V2 normalized tables are populated immediately** - From API response, not from logiqs_raw_data
3. **Calculated fields are in database** - Use functions, not Excel formulas
4. **Field mappings are exact** - Use the tables above to map API fields to database columns
5. **Transformation functions handle edge cases** - Use `safe_decimal()`, `safe_date()`, etc.
6. **Foreign keys maintain relationships** - `tax_year_id`, `case_id` link related records
7. **JSONB stores full objects** - For backward compatibility and future use

---

**This document is the complete reference for mapping API calls to database schema. Use it to implement direct database saves instead of Google Sheets.**

