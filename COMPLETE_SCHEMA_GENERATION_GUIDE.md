# Complete Schema Generation Guide

**Single Source of Truth for Generating Database Schema from API Calls**

This document combines:
1. **Exact API Response Structures** - What the APIs actually return
2. **Complete Field Mappings** - How API fields map to database columns
3. **CREATE TABLE Statements** - Full database schema with data types
4. **Code References** - Where transformations happen

---

## Table of Contents

1. [API Response Structures](#api-response-structures)
2. [Database Schema (CREATE TABLE Statements)](#database-schema)
3. [Field Mappings (API → Database)](#field-mappings)
4. [Data Transformation Functions](#data-transformation-functions)
5. [Indexes and Constraints](#indexes-and-constraints)

---

## API Response Structures

### 1. TiParser AT API Response

**Endpoint**: `GET /analysis/at/{case_id}`  
**Location**: `backend/app/services/transcript_pipeline.py:64-102`

```json
{
  "records": [
    {
      "tax_year": "2023",
      "year": "2023",
      "taxYear": "2023",
      "filing_status": "MFJ",
      "FilingStatus": "MFJ",
      "adjusted_gross_income": 50000.00,
      "adjustedGrossIncome": 50000.00,
      "tax_per_return": 7500.00,
      "TaxPerReturn": 7500.00,
      "account_balance": 12000.00,
      "accountBalance": 12000.00,
      "return_filed": true,
      "returnFiled": true,
      "return_filed_date": "2023-04-15",
      "returnFiledDate": "2023-04-15",
      "transactions": [
        {
          "code": "150",
          "Code": "150",
          "transaction_code": "150",
          "date": "2023-04-15",
          "Date": "2023-04-15",
          "activity_date": "2023-04-15",
          "explanation": "Return filed / tax assessed",
          "Explanation": "Return filed / tax assessed",
          "description": "Return filed / tax assessed",
          "amount": 7500.00,
          "Amount": 7500.00,
          "data": 7500.00
        }
      ],
      "data": []  // Alternative transaction array
    }
  ],
  "at_records": [],  // Alternative records array
  "data": []  // Alternative records array
}
```

**Alternative Structure** (if no records array):
```json
{
  "tax_year": "2023",
  "transactions": [
    {
      "code": "150",
      "date": "2023-04-15",
      "explanation": "Return filed",
      "amount": 7500.00
    }
  ]
}
```

---

### 2. TiParser WI API Response

**Endpoint**: `GET /analysis/wi/{case_id}`  
**Location**: `backend/app/services/transcript_pipeline.py:64-102`

```json
{
  "forms": [
    {
      "Year": "2023",
      "year": "2023",
      "tax_year": "2023",
      "Form": "W-2",
      "form": "W-2",
      "form_type": "W-2",
      "Category": "Non-SE",
      "category": "Non-SE",
      "FilingStatus": "MFJ",
      "filing_status": "MFJ",
      "Issuer": {
        "ID": "12-3456789",
        "id": "12-3456789",
        "Name": "Acme Corp",
        "name": "Acme Corp",
        "company": "Acme Corp",
        "Address": "123 Main St, City, ST 12345",
        "address": "123 Main St, City, ST 12345"
      },
      "Recipient": {
        "ID": "123-45-6789",
        "id": "123-45-6789",
        "Name": "John Doe",
        "name": "John Doe",
        "Address": "456 Oak Ave, City, ST 67890",
        "address": "456 Oak Ave, City, ST 67890"
      },
      "Fields": {
        "Wages, Tips, and Other Compensation": 50000.00,
        "Federal income tax withheld": 5000.00,
        // ... other form-specific fields
      },
      "Income": 50000.00,
      "income": 50000.00,
      "gross_income": 50000.00,
      "Withholding": 5000.00,
      "withholding": 5000.00,
      "federal_withholding": 5000.00,
      "combined_income": 55000.00
    }
  ],
  "data": []  // Alternative forms array
}
```

**Alternative Structure** (nested by year):
```json
{
  "years_data": {
    "2023": [
      {
        "Form": "W-2",
        "Year": "2023",
        // ... same structure as above
      }
    ]
  }
}
```

---

### 3. CaseHelper Interview API Response

**Endpoint**: `GET /api/cases/{case_id}/interview`  
**Location**: `backend/app/services/interview_fetcher.py:22-63`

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
        },
        {
          "type": "savings",
          "fullName": "Chase Savings",
          "balance": 2000.00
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
      "vehicle3MarketValue": 0.00,
      "vehicle3Loan": 0.00,
      "vehicle4MarketValue": 0.00,
      "vehicle4Loan": 0.00,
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
      },
      {
        "name": "Child Care",
        "amount": 500.00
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

---

## Database Schema

### Core Tables

#### `cases`
```sql
CREATE TABLE IF NOT EXISTS cases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_number TEXT NOT NULL UNIQUE,
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    status_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### `tax_years`
```sql
CREATE TABLE IF NOT EXISTS tax_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    year INTEGER NOT NULL,
    filing_status TEXT,
    return_filed BOOLEAN DEFAULT FALSE,
    return_filed_date DATE,
    base_csed_date DATE,
    calculated_agi DECIMAL(15, 2),
    calculated_tax_liability DECIMAL(15, 2),
    calculated_account_balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, year)
);
```

#### `account_activity`
```sql
CREATE TABLE IF NOT EXISTS account_activity (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    activity_date DATE NOT NULL,
    irs_transaction_code TEXT NOT NULL,
    explanation TEXT,
    amount DECIMAL(15, 2),
    calculated_transaction_type TEXT,
    affects_balance BOOLEAN DEFAULT FALSE,
    affects_csed BOOLEAN DEFAULT FALSE,
    indicates_collection_action BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### `income_documents`
```sql
CREATE TABLE IF NOT EXISTS income_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    document_type TEXT NOT NULL,
    gross_amount DECIMAL(15, 2) DEFAULT 0,
    federal_withholding DECIMAL(15, 2) DEFAULT 0,
    calculated_category TEXT, -- SE, Non-SE, Neither
    is_self_employment BOOLEAN DEFAULT FALSE,
    include_in_projection BOOLEAN DEFAULT TRUE,
    issuer_id TEXT,
    issuer_name TEXT,
    issuer_address TEXT,
    recipient_id TEXT,
    recipient_name TEXT,
    recipient_address TEXT,
    fields JSONB, -- Additional form-specific fields
    combined_income DECIMAL(15, 2) DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### `employment_information`
```sql
CREATE TABLE IF NOT EXISTS employment_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse')),
    employer_name TEXT,
    employer_address TEXT,
    job_title TEXT,
    employment_start_date DATE,
    employment_end_date DATE,
    pay_frequency TEXT CHECK (pay_frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')),
    gross_monthly_income DECIMAL(15, 2),
    net_monthly_income DECIMAL(15, 2),
    gross_annual_income DECIMAL(15, 2),
    net_annual_income DECIMAL(15, 2),
    is_self_employed BOOLEAN DEFAULT FALSE,
    self_employment_tax_rate DECIMAL(5, 4) DEFAULT 0.0765,
    excel_reference_map JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, person_type)
);
```

#### `income_sources`
```sql
CREATE TABLE IF NOT EXISTS income_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse', 'other')),
    income_type TEXT NOT NULL, -- wages, self_employment, social_security, pension, etc.
    amount DECIMAL(15, 2) NOT NULL,
    frequency TEXT NOT NULL CHECK (frequency IN ('weekly', 'biweekly', 'monthly', 'quarterly', 'annual')),
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### `logiqs_raw_data`
```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- JSONB sections (full objects)
    employment JSONB,
    household JSONB,
    assets JSONB,
    income JSONB,
    expenses JSONB,
    irs_standards JSONB,
    raw_response JSONB,
    
    -- Employment (Taxpayer - Column B)
    b3 TEXT,  -- employment.clientEmployer
    b4 DATE,  -- employment.clientStartWorkingDate
    b5 DECIMAL(15, 2),  -- employment.clientGrossIncome
    b6 DECIMAL(15, 2),  -- employment.clientNetIncome
    b7 TEXT,  -- employment.clientFrequentlyPaid
    
    -- Employment (Spouse - Column C)
    c3 TEXT,  -- employment.spouseEmployer
    c4 DATE,  -- employment.spouseStartWorkingDate
    c5 DECIMAL(15, 2),  -- employment.spouseGrossIncome
    c6 DECIMAL(15, 2),  -- employment.spouseNetIncome
    c7 TEXT,  -- employment.spouseFrequentlyPaid
    
    -- Household (Taxpayer - Column B)
    b10 TEXT,  -- employment.clientHouseMembers
    b11 TEXT,  -- employment.clientNextTaxReturn
    b12 TEXT,  -- employment.clientSpouseClaim
    b13 TEXT,  -- employment.clientLengthofresidency
    b14 TEXT,  -- employment.clientOccupancyStatus
    
    -- Household (Spouse - Column C)
    c10 TEXT,  -- employment.spouseHouseMembers
    c11 TEXT,  -- employment.spouseNextTaxReturn
    c12 TEXT,  -- employment.spouseSpouseClaim
    c13 TEXT,  -- employment.spouseLengthofresidency
    c14 TEXT,  -- employment.spouseOccupancyStatus
    
    -- Assets (Column B - Market Values)
    b18 DECIMAL(15, 2),  -- assets.bankAccounts.accountsData (total)
    b19 DECIMAL(15, 2),  -- assets.cashOnHand
    b20 DECIMAL(15, 2),  -- assets.investments.investmentMarketValue
    b21 DECIMAL(15, 2),  -- assets.lifeInsurance.insuranceMarketValue
    b22 DECIMAL(15, 2),  -- assets.retirement.retirementMarketValue
    b23 DECIMAL(15, 2),  -- assets.realProperty.realEstateMarketValue
    b24 DECIMAL(15, 2),  -- assets.vehicles.vehicle1MarketValue
    b25 DECIMAL(15, 2),  -- assets.vehicles.vehicle2MarketValue
    b26 DECIMAL(15, 2),  -- assets.vehicles.vehicle3MarketValue
    b27 DECIMAL(15, 2),  -- assets.vehicles.vehicle4MarketValue
    b28 DECIMAL(15, 2),  -- assets.personalEffects.personalEffectsMarketValue
    b29 DECIMAL(15, 2),  -- assets.otherAssets.otherAssetsMarketValue
    
    -- Assets (Column D - Loans)
    d20 DECIMAL(15, 2),  -- assets.investments.investmentLoan
    d21 DECIMAL(15, 2),  -- assets.lifeInsurance.insuranceLoan
    d22 DECIMAL(15, 2),  -- assets.retirement.retirementLoan
    d23 DECIMAL(15, 2),  -- assets.realProperty.realEstateLoan
    d24 DECIMAL(15, 2),  -- assets.vehicles.vehicle1Loan
    d25 DECIMAL(15, 2),  -- assets.vehicles.vehicle2Loan
    d26 DECIMAL(15, 2),  -- assets.vehicles.vehicle3Loan
    d27 DECIMAL(15, 2),  -- assets.vehicles.vehicle4Loan
    d28 DECIMAL(15, 2),  -- assets.personalEffects.personalEffectsLoan
    d29 DECIMAL(15, 2),  -- assets.otherAssets.otherAssetsLoan
    
    -- Income (Column B)
    b33 DECIMAL(15, 2),  -- income.taxpayerIncome.wages
    b34 DECIMAL(15, 2),  -- income.taxpayerIncome.socialSecurity
    b35 DECIMAL(15, 2),  -- income.taxpayerIncome.pension
    b36 DECIMAL(15, 2),  -- income.spouseIncome.wages
    b37 DECIMAL(15, 2),  -- income.spouseIncome.socialSecurity
    b38 DECIMAL(15, 2),  -- income.spouseIncome.pension
    b39 DECIMAL(15, 2),  -- income.otherIncome.dividendsInterest
    b40 DECIMAL(15, 2),  -- income.otherIncome.rentalGross
    b41 DECIMAL(15, 2),  -- income.otherIncome.rentalExpenses
    b42 DECIMAL(15, 2),  -- income.otherIncome.distributions
    b43 DECIMAL(15, 2),  -- income.otherIncome.alimony
    b44 DECIMAL(15, 2),  -- income.otherIncome.childSupport
    b45 DECIMAL(15, 2),  -- income.otherIncome.other
    b46 DECIMAL(15, 2),  -- raw_data.IncomeAdditional1
    b47 DECIMAL(15, 2),  -- raw_data.IncomeAdditional2
    
    -- Expenses - Family Size & Location
    b50 TEXT,  -- expenses.familySize.under65
    b51 TEXT,  -- expenses.familySize.over65
    b52 TEXT,  -- expenses.location.state
    b53 TEXT,  -- expenses.location.county
    
    -- Expenses - Food/Clothing/Misc
    b56 DECIMAL(15, 2),  -- expenses.foodClothingMisc.food
    b57 DECIMAL(15, 2),  -- expenses.foodClothingMisc.housekeeping
    b58 DECIMAL(15, 2),  -- expenses.foodClothingMisc.apparel
    b59 DECIMAL(15, 2),  -- expenses.foodClothingMisc.personalCare
    b60 DECIMAL(15, 2),  -- expenses.foodClothingMisc.misc
    
    -- Expenses - Housing
    b64 DECIMAL(15, 2),  -- expenses.housing.mortgageLien1
    b65 DECIMAL(15, 2),  -- expenses.housing.mortgageLien2
    b66 DECIMAL(15, 2),  -- expenses.housing.rent
    b67 DECIMAL(15, 2),  -- expenses.housing.insurance
    b68 DECIMAL(15, 2),  -- expenses.housing.propertyTax
    b69 DECIMAL(15, 2),  -- expenses.housing.utilities.gas
    b70 DECIMAL(15, 2),  -- expenses.housing.utilities.electricity
    b71 DECIMAL(15, 2),  -- expenses.housing.utilities.water
    b72 DECIMAL(15, 2),  -- expenses.housing.utilities.sewer
    b73 DECIMAL(15, 2),  -- expenses.housing.utilities.cable
    b74 DECIMAL(15, 2),  -- expenses.housing.utilities.trash
    b75 DECIMAL(15, 2),  -- expenses.housing.utilities.phone
    
    -- Expenses - Healthcare
    b79 DECIMAL(15, 2),  -- expenses.healthcare.healthInsurance
    b80 DECIMAL(15, 2),  -- expenses.healthcare.prescriptions
    b81 DECIMAL(15, 2),  -- expenses.healthcare.copays
    
    -- Expenses - Taxes
    b84 DECIMAL(15, 2),  -- expenses.taxes
    
    -- Expenses - Other
    b87 DECIMAL(15, 2),  -- raw_data.ExpenseCourtPayments
    b88 DECIMAL(15, 2),  -- raw_data.ExpenseChildCare
    b89 DECIMAL(15, 2),  -- raw_data.ExpenseWholeLifeInsurance
    b90 DECIMAL(15, 2),  -- raw_data.ExpenseTermLifeInsurance
    
    -- Expenses - Transportation (Column AK)
    ak2 TEXT,  -- expenses.transportation.vehicleCount
    ak4 DECIMAL(15, 2),  -- expenses.transportation.publicTransportation
    ak5 DECIMAL(15, 2),  -- raw_data.ExpenseAutoTotal
    ak6 DECIMAL(15, 2),  -- expenses.transportation.autoInsurance
    ak7 DECIMAL(15, 2),  -- expenses.transportation.autoPayment1
    ak8 DECIMAL(15, 2),  -- expenses.transportation.autoPayment2
    
    -- IRS Standards (Column C)
    c56 DECIMAL(15, 2),  -- Result.Food
    c57 DECIMAL(15, 2),  -- Result.Housekeeping
    c58 DECIMAL(15, 2),  -- Result.Apparel
    c59 DECIMAL(15, 2),  -- Result.PersonalCare
    c60 DECIMAL(15, 2),  -- Result.Misc
    c61 DECIMAL(15, 2),  -- Result.FoodClothingMiscTotal (or employment.clientEmployer)
    c61_irs DECIMAL(15, 2),  -- Result.FoodClothingMiscTotal (separate from c61)
    c76 TEXT,  -- employment.spouseEmployer (formula reference)
    c80 DECIMAL(15, 2),  -- Result.HealthOutOfPocket
    
    -- IRS Standards (Column AL)
    al4 DECIMAL(15, 2),  -- Result.PublicTrans
    al7 DECIMAL(15, 2),  -- employment.clientGrossIncome (monthly, calculated)
    al8 DECIMAL(15, 2),  -- employment.spouseGrossIncome (monthly, calculated)
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);
```

#### Grid Tables

**`logiqs_raw_data_vehicles`**
```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data_vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    year INTEGER,
    make TEXT,
    model TEXT,
    current_value DECIMAL(15, 2),
    mileage INTEGER,
    monthly_payment DECIMAL(15, 2),
    loan_balance DECIMAL(15, 2),
    final_payment_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`logiqs_raw_data_real_property`**
```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data_real_property (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    property_address TEXT,
    current_value DECIMAL(15, 2),
    purchased_date DATE,
    purchased_price DECIMAL(15, 2),
    monthly_payment DECIMAL(15, 2),
    loan_balance DECIMAL(15, 2),
    final_payment_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`logiqs_raw_data_bank_accounts`**
```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data_bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    type TEXT,
    full_name TEXT,
    balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`logiqs_raw_data_other_expenses`**
```sql
CREATE TABLE IF NOT EXISTS logiqs_raw_data_other_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    name TEXT,
    amount DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### Normalized Schema V2 Tables

**`household_information`**
```sql
CREATE TABLE IF NOT EXISTS household_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    total_household_members INTEGER DEFAULT 1,
    members_under_65 INTEGER DEFAULT 0,
    members_over_65 INTEGER DEFAULT 0,
    taxpayer_next_tax_return TEXT,
    taxpayer_spouse_claim TEXT,
    spouse_next_tax_return TEXT,
    spouse_spouse_claim TEXT,
    taxpayer_length_of_residency TEXT,
    taxpayer_occupancy_status TEXT,
    spouse_length_of_residency TEXT,
    spouse_occupancy_status TEXT,
    state TEXT,
    county TEXT,
    zip_code TEXT,
    excel_reference_map JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);
```

**`financial_accounts`**
```sql
CREATE TABLE IF NOT EXISTS financial_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    account_type TEXT NOT NULL CHECK (account_type IN ('checking', 'savings', 'investment', 'retirement', 'crypto', 'other')),
    institution_name TEXT,
    account_number TEXT,
    account_holder_name TEXT,
    current_balance DECIMAL(15, 2) DEFAULT 0,
    as_of_date DATE DEFAULT CURRENT_DATE,
    is_joint BOOLEAN DEFAULT FALSE,
    is_primary BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`real_property_v2`**
```sql
CREATE TABLE IF NOT EXISTS real_property_v2 (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    property_type TEXT NOT NULL CHECK (property_type IN ('primary_residence', 'rental', 'vacation', 'commercial', 'land', 'other')),
    address TEXT NOT NULL,
    city TEXT,
    county TEXT,
    state TEXT,
    zip_code TEXT,
    current_market_value DECIMAL(15, 2) DEFAULT 0,
    purchase_date DATE,
    purchase_price DECIMAL(15, 2),
    mortgage_balance DECIMAL(15, 2) DEFAULT 0,
    monthly_payment DECIMAL(15, 2) DEFAULT 0,
    loan_interest_rate DECIMAL(5, 4),
    final_payment_date DATE,
    rental_income_monthly DECIMAL(15, 2) DEFAULT 0,
    rental_expenses_monthly DECIMAL(15, 2) DEFAULT 0,
    net_rental_income_monthly DECIMAL(15, 2) GENERATED ALWAYS AS (rental_income_monthly - rental_expenses_monthly) STORED,
    equity DECIMAL(15, 2) GENERATED ALWAYS AS (current_market_value - mortgage_balance) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`vehicles_v2`**
```sql
CREATE TABLE IF NOT EXISTS vehicles_v2 (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('car', 'truck', 'motorcycle', 'rv', 'boat', 'aircraft', 'other')),
    year INTEGER,
    make TEXT,
    model TEXT,
    vin TEXT,
    current_value DECIMAL(15, 2) DEFAULT 0,
    mileage INTEGER,
    loan_balance DECIMAL(15, 2) DEFAULT 0,
    monthly_payment DECIMAL(15, 2) DEFAULT 0,
    final_payment_date DATE,
    primary_use TEXT CHECK (primary_use IN ('personal', 'business', 'mixed')),
    business_use_percentage INTEGER CHECK (business_use_percentage BETWEEN 0 AND 100) DEFAULT 0,
    equity DECIMAL(15, 2) GENERATED ALWAYS AS (current_value - loan_balance) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`monthly_expenses`**
```sql
CREATE TABLE IF NOT EXISTS monthly_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    expense_category TEXT NOT NULL CHECK (expense_category IN (
        'food', 'housekeeping', 'apparel', 'personal_care', 'misc',
        'housing', 'utilities', 'transportation', 'healthcare', 'taxes',
        'insurance', 'child_care', 'court_payments', 'other'
    )),
    expense_subcategory TEXT,
    description TEXT,
    amount DECIMAL(15, 2) NOT NULL,
    frequency TEXT CHECK (frequency IN ('weekly', 'biweekly', 'monthly', 'quarterly', 'annual')),
    normalized_monthly_amount DECIMAL(15, 2) GENERATED ALWAYS AS (
        CASE frequency
            WHEN 'weekly' THEN amount * 4.33
            WHEN 'biweekly' THEN amount * 2.17
            WHEN 'monthly' THEN amount
            WHEN 'quarterly' THEN amount / 3
            WHEN 'annual' THEN amount / 12
        END
    ) STORED,
    is_irs_standard BOOLEAN DEFAULT FALSE,
    irs_standard_amount DECIMAL(15, 2),
    use_irs_standard BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`irs_standards`**
```sql
CREATE TABLE IF NOT EXISTS irs_standards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    household_size INTEGER NOT NULL,
    state TEXT NOT NULL,
    county TEXT NOT NULL,
    food DECIMAL(15, 2),
    housekeeping DECIMAL(15, 2),
    apparel DECIMAL(15, 2),
    personal_care DECIMAL(15, 2),
    misc DECIMAL(15, 2),
    food_clothing_misc_total DECIMAL(15, 2),
    health_out_of_pocket DECIMAL(15, 2),
    public_trans DECIMAL(15, 2),
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);
```

#### Other Tables

**`csed_tolling_events`**
```sql
CREATE TABLE IF NOT EXISTS csed_tolling_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    tolling_type TEXT NOT NULL,
    start_code TEXT,
    start_date DATE,
    end_code TEXT,
    end_date DATE,
    interval_days INTEGER DEFAULT 0,
    additional_toll_days INTEGER DEFAULT 0,
    total_toll_days INTEGER DEFAULT 0,
    is_open BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

**`tax_projections`**
```sql
CREATE TABLE IF NOT EXISTS tax_projections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_period TEXT NOT NULL,
    tp_income DECIMAL(15, 2) DEFAULT 0,
    tp_withholding DECIMAL(15, 2) DEFAULT 0,
    spouse_income DECIMAL(15, 2) DEFAULT 0,
    spouse_withholding DECIMAL(15, 2) DEFAULT 0,
    combined_income DECIMAL(15, 2) DEFAULT 0,
    combined_withholding DECIMAL(15, 2) DEFAULT 0,
    projected_tax DECIMAL(15, 2) DEFAULT 0,
    projected_refund_or_owed DECIMAL(15, 2) DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, tax_period)
);
```

---

## Field Mappings

### AT API → Database

#### `tax_years` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `record.tax_year` or `record.year` or `record.taxYear` | `year` | INTEGER | `data_saver.py:159-163` |
| `record.filing_status` or `record.FilingStatus` | `filing_status` | TEXT | `data_saver.py:167` |
| `record.adjusted_gross_income` or `record.adjustedGrossIncome` | `calculated_agi` | DECIMAL(15,2) | `data_saver.py:175-177` |
| `record.tax_per_return` or `record.TaxPerReturn` | `calculated_tax_liability` | DECIMAL(15,2) | `data_saver.py:178-182` |
| `record.account_balance` or `record.accountBalance` | `calculated_account_balance` | DECIMAL(15,2) | `data_saver.py:183-185` |
| Transaction code 150 found | `return_filed` | BOOLEAN | `data_saver.py:274-277` |
| Transaction code 150 date | `return_filed_date` | DATE | `data_saver.py:274-277` |

#### `account_activity` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `txn.code` or `txn.Code` or `txn.transaction_code` | `irs_transaction_code` | TEXT | `data_saver.py:203-208` |
| `txn.date` or `txn.Date` or `txn.activity_date` | `activity_date` | DATE | `data_saver.py:209-211` |
| `txn.explanation` or `txn.Explanation` or `txn.description` or `rule.meaning` | `explanation` | TEXT | `data_saver.py:225-228` |
| `txn.amount` or `txn.Amount` or `txn.data` | `amount` | DECIMAL(15,2) | `data_saver.py:216-218` |
| `rule.transaction_type` (from `at_transaction_rules`) | `calculated_transaction_type` | TEXT | `data_saver.py:230` |
| `rule.affects_balance` (from `at_transaction_rules`) | `affects_balance` | BOOLEAN | `data_saver.py:231` |
| `rule.affects_csed` (from `at_transaction_rules`) | `affects_csed` | BOOLEAN | `data_saver.py:232` |
| `rule.indicates_collection_action` (from `at_transaction_rules`) | `indicates_collection_action` | BOOLEAN | `data_saver.py:233` |

#### `csed_tolling_events` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `rule.starts_csed` (from `at_transaction_rules`) | `tolling_type` = "assessment" | TEXT | `data_saver.py:254` |
| `rule.csed_toll_days` (from `at_transaction_rules`) | `additional_toll_days` | INTEGER | `data_saver.py:255` |
| `txn.code` | `start_code` | TEXT | `data_saver.py:260` |
| `txn.date` | `start_date` | DATE | `data_saver.py:261` |

---

### WI API → Database

#### `tax_years` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `form.Year` or `form.year` or `form.tax_year` | `year` | INTEGER | `data_saver.py:317-319` |
| `form.FilingStatus` | `filing_status` | TEXT | `data_saver.py:320` |

#### `income_documents` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `form.Form` or `form.form` or `form.form_type` | `document_type` | TEXT | `data_saver.py:325` |
| `form.Income` or `form.income` or `form.gross_income` | `gross_amount` | DECIMAL(15,2) | `data_saver.py:339-341` |
| `form.Withholding` or `form.withholding` or `form.federal_withholding` | `federal_withholding` | DECIMAL(15,2) | `data_saver.py:342-346` |
| `rule.category` or `form.Category` (from `wi_type_rules`) | `calculated_category` | TEXT | `data_saver.py:328-329` |
| `rule.is_self_employment` (from `wi_type_rules`) | `is_self_employment` | BOOLEAN | `data_saver.py:330` |
| `rule.include_in_projection` (from `wi_type_rules`) | `include_in_projection` | BOOLEAN | `data_saver.py:355` |
| `issuer.id` or `issuer.ID` | `issuer_id` | TEXT | `data_saver.py:356` |
| `issuer.name` or `issuer.Name` | `issuer_name` | TEXT | `data_saver.py:357` |
| `issuer.address` or `issuer.Address` | `issuer_address` | TEXT | `data_saver.py:358` |
| `recipient.id` or `recipient.ID` | `recipient_id` | TEXT | `data_saver.py:359` |
| `recipient.name` or `recipient.Name` | `recipient_name` | TEXT | `data_saver.py:360` |
| `recipient.address` or `recipient.Address` | `recipient_address` | TEXT | `data_saver.py:361` |
| `form` (entire object) | `fields` (JSONB) | JSONB | `data_saver.py:362` |
| `gross_amount + withholding` (calculated) | `combined_income` | DECIMAL(15,2) | `data_saver.py:364-365` |

#### `employment_information` table (from W-2 forms only)
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `_detect_person_type(recipient, form)` | `person_type` | TEXT | `data_saver.py:379` |
| `issuer.name` or `issuer.Name` or `issuer.company` | `employer_name` | TEXT | `data_saver.py:467-472` |
| `issuer.address` or `issuer.Address` | `employer_address` | TEXT | `data_saver.py:481` |
| `gross_amount` | `gross_annual_income` | DECIMAL(15,2) | `data_saver.py:476` |
| `gross_annual / 12` (calculated) | `gross_monthly_income` | DECIMAL(15,2) | `data_saver.py:477` |
| `is_self_employment` (from rule) | `is_self_employed` | BOOLEAN | `data_saver.py:484` |

#### `income_sources` table
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `_detect_person_type(recipient, form)` | `person_type` | TEXT | `data_saver.py:523` |
| `_income_type_from_form(form_type)` | `income_type` | TEXT | `data_saver.py:537` |
| `gross_amount` | `amount` | DECIMAL(15,2) | `data_saver.py:538` |
| (hardcoded) | `frequency` | TEXT = "annual" | `data_saver.py:539` |
| `rule.category` (from `wi_type_rules`) | `description` | TEXT | `data_saver.py:540` |

---

### Logiqs Interview API → Database

#### `logiqs_raw_data` table

**Employment Section (Taxpayer - Column B):**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `employment.clientEmployer` | `b3` | B3 | TEXT | `data_saver.py:785` |
| `employment.clientStartWorkingDate` | `b4` | B4 | DATE | `data_saver.py:786` |
| `employment.clientGrossIncome` | `b5` | B5 | DECIMAL(15,2) | `data_saver.py:787` |
| `employment.clientNetIncome` | `b6` | B6 | DECIMAL(15,2) | `data_saver.py:788` |
| `employment.clientFrequentlyPaid` | `b7` | B7 | TEXT | `data_saver.py:789` |

**Employment Section (Spouse - Column C):**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `employment.spouseEmployer` | `c3` | C3 | TEXT | `data_saver.py:792` |
| `employment.spouseStartWorkingDate` | `c4` | C4 | DATE | `data_saver.py:793` |
| `employment.spouseGrossIncome` | `c5` | C5 | DECIMAL(15,2) | `data_saver.py:794` |
| `employment.spouseNetIncome` | `c6` | C6 | DECIMAL(15,2) | `data_saver.py:795` |
| `employment.spouseFrequentlyPaid` | `c7` | C7 | TEXT | `data_saver.py:796` |

**Household Section:**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `employment.clientHouseMembers` | `b10` | B10 | TEXT | `data_saver.py:799` |
| `employment.clientNextTaxReturn` | `b11` | B11 | TEXT | `data_saver.py:800` |
| `employment.clientSpouseClaim` | `b12` | B12 | TEXT | `data_saver.py:801` |
| `employment.clientLengthofresidency` | `b13` | B13 | TEXT | `data_saver.py:802` |
| `employment.clientOccupancyStatus` | `b14` | B14 | TEXT | `data_saver.py:803` |
| `employment.spouseHouseMembers` | `c10` | C10 | TEXT | `data_saver.py:806` |
| `employment.spouseNextTaxReturn` | `c11` | C11 | TEXT | `data_saver.py:807` |
| `employment.spouseSpouseClaim` | `c12` | C12 | TEXT | `data_saver.py:808` |
| `employment.spouseLengthofresidency` | `c13` | C13 | TEXT | `data_saver.py:809` |
| `employment.spouseOccupancyStatus` | `c14` | C14 | TEXT | `data_saver.py:810` |

**Assets Section (Market Values - Column B):**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `assets.bankAccounts.accountsData` (sum) | `b18` | B18 | DECIMAL(15,2) | `data_saver.py:813` |
| `assets.cashOnHand` | `b19` | B19 | DECIMAL(15,2) | `data_saver.py:814` |
| `assets.investments.investmentMarketValue` | `b20` | B20 | DECIMAL(15,2) | `data_saver.py:815` |
| `assets.lifeInsurance.insuranceMarketValue` | `b21` | B21 | DECIMAL(15,2) | `data_saver.py:816` |
| `assets.retirement.retirementMarketValue` | `b22` | B22 | DECIMAL(15,2) | `data_saver.py:817` |
| `assets.realProperty.realEstateMarketValue` | `b23` | B23 | DECIMAL(15,2) | `data_saver.py:818` |
| `assets.vehicles.vehicle1MarketValue` | `b24` | B24 | DECIMAL(15,2) | `data_saver.py:819` |
| `assets.vehicles.vehicle2MarketValue` | `b25` | B25 | DECIMAL(15,2) | `data_saver.py:820` |
| `assets.vehicles.vehicle3MarketValue` | `b26` | B26 | DECIMAL(15,2) | `data_saver.py:821` |
| `assets.vehicles.vehicle4MarketValue` | `b27` | B27 | DECIMAL(15,2) | `data_saver.py:822` |
| `assets.personalEffects.personalEffectsMarketValue` | `b28` | B28 | DECIMAL(15,2) | `data_saver.py:823` |
| `assets.otherAssets.otherAssetsMarketValue` | `b29` | B29 | DECIMAL(15,2) | `data_saver.py:824` |

**Assets Section (Loans - Column D):**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `assets.investments.investmentLoan` | `d20` | D20 | DECIMAL(15,2) | `data_saver.py:827` |
| `assets.lifeInsurance.insuranceLoan` | `d21` | D21 | DECIMAL(15,2) | `data_saver.py:828` |
| `assets.retirement.retirementLoan` | `d22` | D22 | DECIMAL(15,2) | `data_saver.py:829` |
| `assets.realProperty.realEstateLoan` | `d23` | D23 | DECIMAL(15,2) | `data_saver.py:830` |
| `assets.vehicles.vehicle1Loan` | `d24` | D24 | DECIMAL(15,2) | `data_saver.py:831` |
| `assets.vehicles.vehicle2Loan` | `d25` | D25 | DECIMAL(15,2) | `data_saver.py:832` |
| `assets.vehicles.vehicle3Loan` | `d26` | D26 | DECIMAL(15,2) | `data_saver.py:833` |
| `assets.vehicles.vehicle4Loan` | `d27` | D27 | DECIMAL(15,2) | `data_saver.py:834` |
| `assets.personalEffects.personalEffectsLoan` | `d28` | D28 | DECIMAL(15,2) | `data_saver.py:835` |
| `assets.otherAssets.otherAssetsLoan` | `d29` | D29 | DECIMAL(15,2) | `data_saver.py:836` |

**Income Section (Column B):**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `income.taxpayerIncome.wages` | `b33` | B33 | DECIMAL(15,2) | `data_saver.py:839` |
| `income.taxpayerIncome.socialSecurity` | `b34` | B34 | DECIMAL(15,2) | `data_saver.py:840` |
| `income.taxpayerIncome.pension` | `b35` | B35 | DECIMAL(15,2) | `data_saver.py:841` |
| `income.spouseIncome.wages` | `b36` | B36 | DECIMAL(15,2) | `data_saver.py:844` |
| `income.spouseIncome.socialSecurity` | `b37` | B37 | DECIMAL(15,2) | `data_saver.py:845` |
| `income.spouseIncome.pension` | `b38` | B38 | DECIMAL(15,2) | `data_saver.py:846` |
| `income.otherIncome.dividendsInterest` | `b39` | B39 | DECIMAL(15,2) | `data_saver.py:849` |
| `income.otherIncome.rentalGross` | `b40` | B40 | DECIMAL(15,2) | `data_saver.py:850` |
| `income.otherIncome.rentalExpenses` | `b41` | B41 | DECIMAL(15,2) | `data_saver.py:851` |
| `income.otherIncome.distributions` | `b42` | B42 | DECIMAL(15,2) | `data_saver.py:852` |
| `income.otherIncome.alimony` | `b43` | B43 | DECIMAL(15,2) | `data_saver.py:853` |
| `income.otherIncome.childSupport` | `b44` | B44 | DECIMAL(15,2) | `data_saver.py:854` |
| `income.otherIncome.other` | `b45` | B45 | DECIMAL(15,2) | `data_saver.py:855` |
| `raw_data.IncomeAdditional1` | `b46` | B46 | DECIMAL(15,2) | `data_saver.py:856` |
| `raw_data.IncomeAdditional2` | `b47` | B47 | DECIMAL(15,2) | `data_saver.py:857` |

**Expenses Section:**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `expenses.familySize.under65` | `b50` | B50 | TEXT | `data_saver.py:860` |
| `expenses.familySize.over65` | `b51` | B51 | TEXT | `data_saver.py:861` |
| `expenses.location.state` | `b52` | B52 | TEXT | `data_saver.py:862` |
| `expenses.location.county` | `b53` | B53 | TEXT | `data_saver.py:863` |
| `expenses.foodClothingMisc.food` | `b56` | B56 | DECIMAL(15,2) | `data_saver.py:866` |
| `expenses.foodClothingMisc.housekeeping` | `b57` | B57 | DECIMAL(15,2) | `data_saver.py:867` |
| `expenses.foodClothingMisc.apparel` | `b58` | B58 | DECIMAL(15,2) | `data_saver.py:868` |
| `expenses.foodClothingMisc.personalCare` | `b59` | B59 | DECIMAL(15,2) | `data_saver.py:869` |
| `expenses.foodClothingMisc.misc` | `b60` | B60 | DECIMAL(15,2) | `data_saver.py:870` |
| `expenses.housing.mortgageLien1` | `b64` | B64 | DECIMAL(15,2) | `data_saver.py:873` |
| `expenses.housing.mortgageLien2` | `b65` | B65 | DECIMAL(15,2) | `data_saver.py:874` |
| `expenses.housing.rent` | `b66` | B66 | DECIMAL(15,2) | `data_saver.py:875` |
| `expenses.housing.insurance` | `b67` | B67 | DECIMAL(15,2) | `data_saver.py:876` |
| `expenses.housing.propertyTax` | `b68` | B68 | DECIMAL(15,2) | `data_saver.py:877` |
| `expenses.housing.utilities.gas` | `b69` | B69 | DECIMAL(15,2) | `data_saver.py:878` |
| `expenses.housing.utilities.electricity` | `b70` | B70 | DECIMAL(15,2) | `data_saver.py:879` |
| `expenses.housing.utilities.water` | `b71` | B71 | DECIMAL(15,2) | `data_saver.py:880` |
| `expenses.housing.utilities.sewer` | `b72` | B72 | DECIMAL(15,2) | `data_saver.py:881` |
| `expenses.housing.utilities.cable` | `b73` | B73 | DECIMAL(15,2) | `data_saver.py:882` |
| `expenses.housing.utilities.trash` | `b74` | B74 | DECIMAL(15,2) | `data_saver.py:883` |
| `expenses.housing.utilities.phone` | `b75` | B75 | DECIMAL(15,2) | `data_saver.py:884` |
| `expenses.healthcare.healthInsurance` | `b79` | B79 | DECIMAL(15,2) | `data_saver.py:887` |
| `expenses.healthcare.prescriptions` | `b80` | B80 | DECIMAL(15,2) | `data_saver.py:888` |
| `expenses.healthcare.copays` | `b81` | B81 | DECIMAL(15,2) | `data_saver.py:889` |
| `expenses.taxes` | `b84` | B84 | DECIMAL(15,2) | `data_saver.py:892` |
| `raw_data.ExpenseCourtPayments` | `b87` | B87 | DECIMAL(15,2) | `data_saver.py:895` |
| `raw_data.ExpenseChildCare` | `b88` | B88 | DECIMAL(15,2) | `data_saver.py:896` |
| `raw_data.ExpenseWholeLifeInsurance` | `b89` | B89 | DECIMAL(15,2) | `data_saver.py:897` |
| `raw_data.ExpenseTermLifeInsurance` | `b90` | B90 | DECIMAL(15,2) | `data_saver.py:898` |
| `expenses.transportation.vehicleCount` | `ak2` | AK2 | TEXT | `data_saver.py:901` |
| `expenses.transportation.publicTransportation` | `ak4` | AK4 | DECIMAL(15,2) | `data_saver.py:902` |
| `raw_data.ExpenseAutoTotal` | `ak5` | AK5 | DECIMAL(15,2) | `data_saver.py:903` |
| `expenses.transportation.autoInsurance` | `ak6` | AK6 | DECIMAL(15,2) | `data_saver.py:904` |
| `expenses.transportation.autoPayment1` | `ak7` | AK7 | DECIMAL(15,2) | `data_saver.py:905` |
| `expenses.transportation.autoPayment2` | `ak8` | AK8 | DECIMAL(15,2) | `data_saver.py:906` |

**IRS Standards Section:**
| API Field | Database Column | Excel Cell | Type | Code Reference |
|-----------|----------------|------------|------|-----------------|
| `Result.Food` | `c56` | C56 | DECIMAL(15,2) | `data_saver.py:909` |
| `Result.Housekeeping` | `c57` | C57 | DECIMAL(15,2) | `data_saver.py:910` |
| `Result.Apparel` | `c58` | C58 | DECIMAL(15,2) | `data_saver.py:911` |
| `Result.PersonalCare` | `c59` | C59 | DECIMAL(15,2) | `data_saver.py:912` |
| `Result.Misc` | `c60` | C60 | DECIMAL(15,2) | `data_saver.py:913` |
| `Result.FoodClothingMiscTotal` | `c61_irs` | C61 | DECIMAL(15,2) | `data_saver.py:914` |
| `Result.HealthOutOfPocket` | `c80` | C80 | DECIMAL(15,2) | `data_saver.py:917` |
| `Result.PublicTrans` | `al4` | AL4 | DECIMAL(15,2) | `data_saver.py:920` |

**JSONB Sections:**
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `employment` (entire object) | `employment` (JSONB) | JSONB | `data_saver.py:762` |
| `household` (constructed object) | `household` (JSONB) | JSONB | `data_saver.py:763-778` |
| `assets` (entire object) | `assets` (JSONB) | JSONB | `data_saver.py:779` |
| `income` (entire object) | `income` (JSONB) | JSONB | `data_saver.py:780` |
| `expenses` (entire object) | `expenses` (JSONB) | JSONB | `data_saver.py:781` |
| `Result` (IRS standards) | `irs_standards` (JSONB) | JSONB | `data_saver.py:782` |
| `interview_data` (entire response) | `raw_response` (JSONB) | JSONB | `data_saver.py:926` |

#### Grid Tables

**`logiqs_raw_data_vehicles`** (from `assets.vehicles.vehiclesGrid[]`):
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `vehicle.year` | `year` | INTEGER | `data_saver.py:963` |
| `vehicle.make` | `make` | TEXT | `data_saver.py:964` |
| `vehicle.model` | `model` | TEXT | `data_saver.py:965` |
| `vehicle.currentValue` | `current_value` | DECIMAL(15,2) | `data_saver.py:966` |
| `vehicle.mileage` | `mileage` | INTEGER | `data_saver.py:967` |
| `vehicle.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | `data_saver.py:968` |
| `vehicle.loanBalance` | `loan_balance` | DECIMAL(15,2) | `data_saver.py:969` |
| `vehicle.finalPaymentDate` | `final_payment_date` | DATE | `data_saver.py:970` |

**`logiqs_raw_data_real_property`** (from `assets.realProperty.propertyGrid[]`):
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `property.propertyAddress` | `property_address` | TEXT | `data_saver.py:984` |
| `property.currentValue` | `current_value` | DECIMAL(15,2) | `data_saver.py:985` |
| `property.purchasedDate` | `purchased_date` | DATE | `data_saver.py:986` |
| `property.purchasedPrice` | `purchased_price` | DECIMAL(15,2) | `data_saver.py:987` |
| `property.monthlyPayment` | `monthly_payment` | DECIMAL(15,2) | `data_saver.py:988` |
| `property.loanBalance` | `loan_balance` | DECIMAL(15,2) | `data_saver.py:989` |
| `property.finalPaymentDate` | `final_payment_date` | DATE | `data_saver.py:990` |

**`logiqs_raw_data_bank_accounts`** (from `assets.bankAccounts.accountsGrid[]`):
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `account.type` | `type` | TEXT | `data_saver.py:1004` |
| `account.fullName` | `full_name` | TEXT | `data_saver.py:1005` |
| `account.balance` | `balance` | DECIMAL(15,2) | `data_saver.py:1006` |

**`logiqs_raw_data_other_expenses`** (from `expenses.otherExpenses[]`):
| API Field | Database Column | Type | Code Reference |
|-----------|----------------|------|-----------------|
| `expense.name` | `name` | TEXT | `data_saver.py:1020` |
| `expense.amount` | `amount` | DECIMAL(15,2) | `data_saver.py:1021` |

---

## Data Transformation Functions

### Helper Functions (from `data_saver.py`)

**`_parse_year(year_str)`** - Parses tax year from various formats
- Input: `"2023"`, `"2023 TP"`, `"2023 S"`, `2023` (int)
- Output: `2023` (INTEGER)

**`_to_decimal(value)`** - Converts various formats to DECIMAL(15,2)
- Input: `"5000.00"`, `5000`, `"$5,000.00"`, `None`
- Output: `5000.00` (DECIMAL) or `None`

**`_parse_date(date_str)`** - Parses dates from various formats
- Input: `"2023-04-15"`, `"04/15/2023"`, `"04-15-2023"`
- Output: `DATE` or `None`

**`_detect_person_type(recipient, form)`** - Determines if taxpayer or spouse
- Input: Recipient object, Form object
- Output: `"taxpayer"` or `"spouse"`

**`_income_type_from_form(form_type)`** - Maps form type to income type
- Input: `"W-2"`, `"1099-NEC"`, `"1099-MISC"`, etc.
- Output: `"wages"`, `"self_employment"`, `"other"`, etc.

**`safe_get(dict, *keys, default=None)`** - Safely gets nested dictionary values
- Input: `dict`, `"key1"`, `"key2"`, `default`
- Output: Value or `default`

**`safe_decimal(value)`** - Safely converts to DECIMAL
- Input: Any value
- Output: `DECIMAL(15,2)` or `None`

**`safe_date(value)`** - Safely converts to DATE
- Input: Any value
- Output: `DATE` or `None`

---

## Indexes and Constraints

### Primary Indexes

```sql
-- Core tables
CREATE INDEX idx_tax_years_case_id ON tax_years(case_id);
CREATE INDEX idx_tax_years_year ON tax_years(year);
CREATE INDEX idx_account_activity_tax_year_id ON account_activity(tax_year_id);
CREATE INDEX idx_account_activity_code ON account_activity(irs_transaction_code);
CREATE INDEX idx_income_documents_tax_year_id ON income_documents(tax_year_id);
CREATE INDEX idx_income_documents_type ON income_documents(document_type);
CREATE INDEX idx_employment_case_id ON employment_information(case_id);
CREATE INDEX idx_income_sources_case_id ON income_sources(case_id);
CREATE INDEX idx_logiqs_raw_data_case_id ON logiqs_raw_data(case_id);

-- Grid tables
CREATE INDEX idx_vehicles_logiqs_id ON logiqs_raw_data_vehicles(logiqs_raw_data_id);
CREATE INDEX idx_property_logiqs_id ON logiqs_raw_data_real_property(logiqs_raw_data_id);
CREATE INDEX idx_bank_logiqs_id ON logiqs_raw_data_bank_accounts(logiqs_raw_data_id);
CREATE INDEX idx_expenses_logiqs_id ON logiqs_raw_data_other_expenses(logiqs_raw_data_id);

-- V2 normalized tables
CREATE INDEX idx_household_case_id ON household_information(case_id);
CREATE INDEX idx_financial_case_id ON financial_accounts(case_id);
CREATE INDEX idx_property_v2_case_id ON real_property_v2(case_id);
CREATE INDEX idx_vehicles_v2_case_id ON vehicles_v2(case_id);
CREATE INDEX idx_expenses_case_id ON monthly_expenses(case_id);
CREATE INDEX idx_irs_standards_case_id ON irs_standards(case_id);
```

### Unique Constraints

```sql
-- Cases
UNIQUE(case_id, year) ON tax_years
UNIQUE(case_id, person_type) ON employment_information
UNIQUE(case_id) ON household_information
UNIQUE(case_id) ON logiqs_raw_data
UNIQUE(case_id, tax_period) ON tax_projections
UNIQUE(case_id) ON irs_standards
```

### Foreign Key Constraints

```sql
-- All tables reference cases(id) ON DELETE CASCADE
-- tax_years, account_activity, income_documents reference tax_years(id) ON DELETE CASCADE
-- Grid tables reference logiqs_raw_data(id) ON DELETE CASCADE
```

### Check Constraints

```sql
-- employment_information.person_type IN ('taxpayer', 'spouse')
-- employment_information.pay_frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')
-- income_sources.person_type IN ('taxpayer', 'spouse', 'other')
-- income_sources.frequency IN ('weekly', 'biweekly', 'monthly', 'quarterly', 'annual')
-- financial_accounts.account_type IN ('checking', 'savings', 'investment', 'retirement', 'crypto', 'other')
-- real_property_v2.property_type IN ('primary_residence', 'rental', 'vacation', 'commercial', 'land', 'other')
-- vehicles_v2.vehicle_type IN ('car', 'truck', 'motorcycle', 'rv', 'boat', 'aircraft', 'other')
-- monthly_expenses.expense_category IN ('food', 'housekeeping', 'apparel', 'personal_care', 'misc', 'housing', 'utilities', 'transportation', 'healthcare', 'taxes', 'insurance', 'child_care', 'court_payments', 'other')
```

---

## Summary

This document provides everything needed to:
1. **Understand API responses** - Exact JSON structures from all three APIs
2. **Map fields to database** - Complete field-by-field mappings with code references
3. **Generate schema** - Full CREATE TABLE statements with all data types
4. **Transform data** - Helper functions and transformation logic
5. **Create indexes** - Performance optimization indexes
6. **Enforce constraints** - Data integrity constraints

**Next Steps:**
- Use this document to generate database migrations
- Reference field mappings when writing data transformation code
- Use API response structures to validate incoming data
- Reference CREATE TABLE statements to understand the complete schema

