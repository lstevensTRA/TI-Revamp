-- ============================================================================
-- COMPLETE SUPABASE SCHEMA - TABLES ONLY (NO VIEWS)
-- ============================================================================
-- This document contains ALL CREATE TABLE statements from all migrations
-- Excludes: Views, Functions, Triggers, Indexes
-- Purpose: Complete reference for database table structure
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- ============================================================================
-- === CORE ENTITIES ==========================================================
-- ============================================================================

-- Clients table
CREATE TABLE IF NOT EXISTS clients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    primary_taxpayer_ssn TEXT NOT NULL UNIQUE,
    primary_taxpayer_name TEXT NOT NULL,
    spouse_ssn TEXT,
    spouse_name TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cases table
CREATE TABLE IF NOT EXISTS cases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_number TEXT NOT NULL UNIQUE,
    client_id UUID REFERENCES clients(id) ON DELETE CASCADE,
    status_code TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Tax Years table
CREATE TABLE IF NOT EXISTS tax_years (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- ============================================================================
-- === INCOME DOCUMENTS (WI Forms) ===========================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS income_documents (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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
    combined_income DECIMAL(15, 2),
    fields JSONB, -- Additional form-specific fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === ACCOUNT ACTIVITY (AT Transactions) ====================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS account_activity (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- ============================================================================
-- === TAX PROJECTIONS =======================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS tax_projections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- ============================================================================
-- === CSED TOLLING EVENTS ====================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS csed_tolling_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    tolling_type TEXT NOT NULL, -- bankruptcy, oic, cdp, penalty, etc.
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

-- ============================================================================
-- === RESOLUTION OPTIONS ====================================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS resolution_options (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    total_tax_liability DECIMAL(15, 2) NOT NULL,
    disposable_income_monthly DECIMAL(15, 2) NOT NULL,
    asset_equity DECIMAL(15, 2) DEFAULT 0,
    filing_status TEXT,
    months_remaining_csed INTEGER,
    
    -- Installment Agreement (IA)
    ia_eligible BOOLEAN DEFAULT FALSE,
    ia_monthly_payment DECIMAL(15, 2),
    ia_term_months INTEGER,
    
    -- Offer in Compromise (OIC)
    oic_eligible BOOLEAN DEFAULT FALSE,
    oic_offer_amount DECIMAL(15, 2),
    oic_rcp DECIMAL(15, 2), -- Reasonable Collection Potential
    oic_future_income_potential DECIMAL(15, 2),
    oic_savings DECIMAL(15, 2),
    
    -- Currently Not Collectible (CNC)
    cnc_eligible BOOLEAN DEFAULT FALSE,
    cnc_reason TEXT,
    
    -- ResoOptionsPatch formula fields
    d184 TEXT, -- Taxpayer Employer (='Logiqs Raw Data'!C61)
    d185 TEXT, -- Spouse Employer (='logiqs raw data'!C76)
    d186 DECIMAL(15, 2), -- Monthly Income Total (=SUM('logiqs raw data'!AL7:AL8))
    e186 DECIMAL(15, 2), -- Monthly Expenses Total (=SUM('logiqs raw data'!AK7:AK8))
    d187 DECIMAL(15, 2), -- Food Expense (='logiqs raw data'!AL5)
    e188 DECIMAL(15, 2), -- Public Transportation (='logiqs raw data'!AL4)
    d189 DECIMAL(15, 2), -- Health Insurance (='logiqs raw data'!B79)
    d190 DECIMAL(15, 2), -- Health Out of Pocket (='logiqs raw data'!C80)
    d194 DECIMAL(15, 2), -- Court Ordered Payments (='logiqs raw data'!B87)
    d195 DECIMAL(15, 2), -- Child Care (='logiqs raw data'!B88)
    d196 DECIMAL(15, 2), -- Term Life Insurance (='logiqs raw data'!B90)
    
    -- Metadata
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);

-- ============================================================================
-- === BUSINESS RULE CONFIGURATION TABLES ====================================
-- ============================================================================

-- WI Type Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS wi_type_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    form_code TEXT NOT NULL UNIQUE,
    form_name TEXT NOT NULL,
    category TEXT NOT NULL, -- SE, Non-SE, Neither
    is_self_employment BOOLEAN DEFAULT FALSE,
    include_in_projection BOOLEAN DEFAULT TRUE,
    affects_resolution_options BOOLEAN DEFAULT FALSE,
    resolution_income_asset TEXT,
    line_item_for_ti TEXT,
    form_433_line TEXT,
    income_fields JSONB,
    withholding_fields JSONB,
    threshold_amount DECIMAL(15, 2),
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AT Transaction Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS at_transaction_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code TEXT NOT NULL UNIQUE,
    meaning TEXT NOT NULL,
    transaction_type TEXT NOT NULL,
    affects_balance BOOLEAN DEFAULT FALSE,
    affects_csed BOOLEAN DEFAULT FALSE,
    indicates_collection_action BOOLEAN DEFAULT FALSE,
    starts_csed BOOLEAN DEFAULT FALSE,
    csed_toll_days INTEGER DEFAULT 0,
    good_code TEXT,
    bad_code TEXT,
    file_status_rules JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- CSED Calculation Rules (from AI Glossary)
CREATE TABLE IF NOT EXISTS csed_calculation_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    event_category TEXT NOT NULL,
    start_code TEXT,
    start_description TEXT,
    end_code TEXT,
    end_description TEXT,
    standard_days INTEGER DEFAULT 3652, -- 10 years
    additional_toll_days INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Status Definitions (from AI Glossary)
CREATE TABLE IF NOT EXISTS status_definitions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    status_code TEXT NOT NULL UNIQUE,
    description TEXT NOT NULL,
    next_actions TEXT[],
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === TRT RECORDS (Tax Return Transcript) ====================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS trt_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    response_date DATE,
    form_number TEXT, -- e.g., "1040", "Schedule A", "Schedule C", "Schedule E"
    tax_period_ending DATE,
    primary_ssn TEXT,
    spouse_ssn TEXT,
    type TEXT, -- "General", "Form", "Schedule"
    category TEXT, -- High-level: "Income", "Expenses", "Summary", etc.
    sub_category TEXT, -- Detailed subcategory within category
    data TEXT, -- Field value or data (raw text)
    numeric_value DECIMAL(15, 2), -- Parsed numeric value if data is a number
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === LOGIQS RAW DATA (Interview Data) ======================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS logiqs_raw_data (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Structured JSONB columns for major sections
    employment JSONB,
    household JSONB,
    assets JSONB,
    income JSONB,
    expenses JSONB,
    irs_standards JSONB,
    
    -- Employment Section (Taxpayer - Column B)
    b3 TEXT, -- employment.clientEmployer
    b4 DATE, -- employment.clientStartWorkingDate
    b5 DECIMAL(15, 2), -- employment.clientGrossIncome
    b6 DECIMAL(15, 2), -- employment.clientNetIncome
    b7 TEXT, -- employment.clientFrequentlyPaid
    
    -- Employment Section (Spouse - Column C)
    c3 TEXT, -- employment.spouseEmployer
    c4 DATE, -- employment.spouseStartWorkingDate
    c5 DECIMAL(15, 2), -- employment.spouseGrossIncome
    c6 DECIMAL(15, 2), -- employment.spouseNetIncome
    c7 TEXT, -- employment.spouseFrequentlyPaid
    
    -- Household Section (Taxpayer - Column B)
    b10 TEXT, -- employment.clientHouseMembers
    b11 TEXT, -- employment.clientNextTaxReturn
    b12 TEXT, -- employment.clientSpouseClaim
    b13 TEXT, -- employment.clientLengthofresidency
    b14 TEXT, -- employment.clientOccupancyStatus
    
    -- Household Section (Spouse - Column C)
    c10 TEXT, -- employment.spouseHouseMembers
    c11 TEXT, -- employment.spouseNextTaxReturn
    c12 TEXT, -- employment.spouseSpouseClaim
    c13 TEXT, -- employment.spouseLengthofresidency
    c14 TEXT, -- employment.spouseOccupancyStatus
    
    -- Assets Section (Column B - Market Values)
    b18 DECIMAL(15, 2), -- assets.bankAccounts.accountsData (total)
    b19 DECIMAL(15, 2), -- assets.cashOnHand
    b20 DECIMAL(15, 2), -- assets.investments.investmentMarketValue
    b21 DECIMAL(15, 2), -- assets.lifeInsurance.insuranceMarketValue
    b22 DECIMAL(15, 2), -- assets.retirement.retirementMarketValue
    b23 DECIMAL(15, 2), -- assets.realProperty.realEstateMarketValue
    b24 DECIMAL(15, 2), -- assets.vehicles.vehicle1MarketValue
    b25 DECIMAL(15, 2), -- assets.vehicles.vehicle2MarketValue
    b26 DECIMAL(15, 2), -- assets.vehicles.vehicle3MarketValue
    b27 DECIMAL(15, 2), -- assets.vehicles.vehicle4MarketValue
    b28 DECIMAL(15, 2), -- assets.personalEffects.personalEffectsMarketValue
    b29 DECIMAL(15, 2), -- assets.otherAssets.otherAssetsMarketValue
    
    -- Assets Section (Column D - Loans)
    d20 DECIMAL(15, 2), -- assets.investments.investmentLoan
    d21 DECIMAL(15, 2), -- assets.lifeInsurance.insuranceLoan
    d22 DECIMAL(15, 2), -- assets.retirement.retirementLoan
    d23 DECIMAL(15, 2), -- assets.realProperty.realEstateLoan
    d24 DECIMAL(15, 2), -- assets.vehicles.vehicle1Loan
    d25 DECIMAL(15, 2), -- assets.vehicles.vehicle2Loan
    d26 DECIMAL(15, 2), -- assets.vehicles.vehicle3Loan
    d27 DECIMAL(15, 2), -- assets.vehicles.vehicle4Loan
    d28 DECIMAL(15, 2), -- assets.personalEffects.personalEffectsLoan
    d29 DECIMAL(15, 2), -- assets.otherAssets.otherAssetsLoan
    
    -- Income Section (Taxpayer - Column B)
    b33 DECIMAL(15, 2), -- income.taxpayerIncome.wages
    b34 DECIMAL(15, 2), -- income.taxpayerIncome.socialSecurity
    b35 DECIMAL(15, 2), -- income.taxpayerIncome.pension
    
    -- Income Section (Spouse - Column B)
    b36 DECIMAL(15, 2), -- income.spouseIncome.wages
    b37 DECIMAL(15, 2), -- income.spouseIncome.socialSecurity
    b38 DECIMAL(15, 2), -- income.spouseIncome.pension
    
    -- Income Section (Other - Column B)
    b39 DECIMAL(15, 2), -- income.otherIncome.dividendsInterest
    b40 DECIMAL(15, 2), -- income.otherIncome.rentalGross
    b41 DECIMAL(15, 2), -- income.otherIncome.rentalExpenses
    b42 DECIMAL(15, 2), -- income.otherIncome.distributions
    b43 DECIMAL(15, 2), -- income.otherIncome.alimony
    b44 DECIMAL(15, 2), -- income.otherIncome.childSupport
    b45 DECIMAL(15, 2), -- income.otherIncome.other
    b46 DECIMAL(15, 2), -- raw_data.IncomeAdditional1
    b47 DECIMAL(15, 2), -- raw_data.IncomeAdditional2
    
    -- Expenses Section - Family Size & Location
    b50 TEXT, -- expenses.familySize.under65
    b51 TEXT, -- expenses.familySize.over65
    b52 TEXT, -- expenses.location.state
    b53 TEXT, -- expenses.location.county
    
    -- Expenses Section - Food/Clothing/Misc
    b56 DECIMAL(15, 2), -- expenses.foodClothingMisc.food
    b57 DECIMAL(15, 2), -- expenses.foodClothingMisc.housekeeping
    b58 DECIMAL(15, 2), -- expenses.foodClothingMisc.apparel
    b59 DECIMAL(15, 2), -- expenses.foodClothingMisc.personalCare
    b60 DECIMAL(15, 2), -- expenses.foodClothingMisc.misc
    
    -- Expenses Section - Housing
    b64 DECIMAL(15, 2), -- expenses.housing.mortgageLien1
    b65 DECIMAL(15, 2), -- expenses.housing.mortgageLien2
    b66 DECIMAL(15, 2), -- expenses.housing.rent
    b67 DECIMAL(15, 2), -- expenses.housing.insurance
    b68 DECIMAL(15, 2), -- expenses.housing.propertyTax
    b69 DECIMAL(15, 2), -- expenses.housing.utilities.gas
    b70 DECIMAL(15, 2), -- expenses.housing.utilities.electricity
    b71 DECIMAL(15, 2), -- expenses.housing.utilities.water
    b72 DECIMAL(15, 2), -- expenses.housing.utilities.sewer
    b73 DECIMAL(15, 2), -- expenses.housing.utilities.cable
    b74 DECIMAL(15, 2), -- expenses.housing.utilities.trash
    b75 DECIMAL(15, 2), -- expenses.housing.utilities.phone
    
    -- Expenses Section - Healthcare
    b79 DECIMAL(15, 2), -- expenses.healthcare.healthInsurance
    b80 DECIMAL(15, 2), -- expenses.healthcare.prescriptions
    b81 DECIMAL(15, 2), -- expenses.healthcare.copays
    
    -- Expenses Section - Taxes
    b84 DECIMAL(15, 2), -- expenses.taxes
    
    -- Expenses Section - Other Expenses
    b87 DECIMAL(15, 2), -- raw_data.ExpenseCourtPayments
    b88 DECIMAL(15, 2), -- raw_data.ExpenseChildCare
    b89 DECIMAL(15, 2), -- raw_data.ExpenseWholeLifeInsurance
    b90 DECIMAL(15, 2), -- raw_data.ExpenseTermLifeInsurance
    
    -- Expenses Section - Transportation (Column AK)
    ak2 TEXT, -- expenses.transportation.vehicleCount
    ak4 DECIMAL(15, 2), -- expenses.transportation.publicTransportation
    ak5 DECIMAL(15, 2), -- raw_data.ExpenseAutoTotal
    ak6 DECIMAL(15, 2), -- expenses.transportation.autoInsurance
    ak7 DECIMAL(15, 2), -- expenses.transportation.autoPayment1
    ak8 DECIMAL(15, 2), -- expenses.transportation.autoPayment2
    
    -- IRS Standards (Column C)
    c56 DECIMAL(15, 2), -- Result.Food
    c57 DECIMAL(15, 2), -- Result.Housekeeping
    c58 DECIMAL(15, 2), -- Result.Apparel
    c59 DECIMAL(15, 2), -- Result.PersonalCare
    c60 DECIMAL(15, 2), -- Result.Misc
    c61_irs DECIMAL(15, 2), -- Result.FoodClothingMiscTotal
    c76 TEXT, -- Additional C column
    c80 DECIMAL(15, 2), -- Result.HealthOutOfPocket
    
    -- IRS Standards (Column AL)
    al4 DECIMAL(15, 2), -- Result.PublicTrans
    al5 TEXT, -- Additional AL column
    al6 DECIMAL(15, 2), -- Additional AL column
    al7 DECIMAL(15, 2), -- Taxpayer monthly income
    al8 DECIMAL(15, 2), -- Spouse monthly income
    
    -- Store full response as JSONB for flexibility
    raw_response JSONB,
    
    -- Metadata
    extracted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- One record per case (upsert on case_id)
    UNIQUE(case_id)
);

-- ============================================================================
-- === LOGIQS RAW DATA GRID TABLES ============================================
-- ============================================================================

-- Vehicles Grid Table
CREATE TABLE IF NOT EXISTS logiqs_raw_data_vehicles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    year TEXT,
    make TEXT,
    model TEXT,
    current_value DECIMAL(15, 2),
    mileage TEXT,
    monthly_payment DECIMAL(15, 2),
    loan_balance DECIMAL(15, 2),
    final_payment_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Real Property Grid Table
CREATE TABLE IF NOT EXISTS logiqs_raw_data_real_property (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    property_address TEXT,
    current_value DECIMAL(15, 2),
    purchased_date DATE,
    purchased_price DECIMAL(15, 2),
    monthly_payment DECIMAL(15, 2),
    loan_balance DECIMAL(15, 2),
    final_payment_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Bank Accounts Grid Table
CREATE TABLE IF NOT EXISTS logiqs_raw_data_bank_accounts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    type TEXT,
    full_name TEXT,
    balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Other Expenses Grid Table
CREATE TABLE IF NOT EXISTS logiqs_raw_data_other_expenses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    name TEXT,
    amount DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === NORMALIZED SCHEMA V2 (Semantic Naming) =================================
-- ============================================================================

-- Employment Information
CREATE TABLE IF NOT EXISTS employment_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse')),
    
    -- Employment Details
    employer_name TEXT,
    employer_address TEXT,
    job_title TEXT,
    employment_start_date DATE,
    employment_end_date DATE,
    pay_frequency TEXT CHECK (pay_frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')),
    
    -- Income Details
    gross_monthly_income DECIMAL(15, 2),
    net_monthly_income DECIMAL(15, 2),
    gross_annual_income DECIMAL(15, 2),
    net_annual_income DECIMAL(15, 2),
    
    -- Self-Employment
    is_self_employed BOOLEAN DEFAULT FALSE,
    self_employment_tax_rate DECIMAL(5, 4) DEFAULT 0.0765, -- 7.65%
    
    -- Excel Reference Mapping (for migration tracking)
    excel_reference_map JSONB,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(case_id, person_type)
);

-- Household Information
CREATE TABLE IF NOT EXISTS household_information (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Household Size
    total_household_members INTEGER DEFAULT 1,
    members_under_65 INTEGER DEFAULT 0,
    members_over_65 INTEGER DEFAULT 0,
    
    -- Tax Filing
    taxpayer_next_tax_return TEXT,
    taxpayer_spouse_claim TEXT,
    spouse_next_tax_return TEXT,
    spouse_spouse_claim TEXT,
    
    -- Residency
    taxpayer_length_of_residency TEXT,
    taxpayer_occupancy_status TEXT,
    spouse_length_of_residency TEXT,
    spouse_occupancy_status TEXT,
    
    -- Location (for IRS standards)
    state TEXT,
    county TEXT,
    zip_code TEXT,
    
    -- Excel Reference Mapping
    excel_reference_map JSONB,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(case_id)
);

-- Household Members
CREATE TABLE IF NOT EXISTS household_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    relationship TEXT NOT NULL CHECK (relationship IN ('self', 'spouse', 'child', 'dependent', 'other')),
    full_name TEXT,
    date_of_birth DATE,
    ssn TEXT, -- Should be encrypted in production
    age INTEGER GENERATED ALWAYS AS (EXTRACT(YEAR FROM AGE(date_of_birth))) STORED,
    is_dependent BOOLEAN DEFAULT FALSE,
    is_over_65 BOOLEAN GENERATED ALWAYS AS (EXTRACT(YEAR FROM AGE(date_of_birth)) >= 65) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Financial Accounts
CREATE TABLE IF NOT EXISTS financial_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    account_type TEXT NOT NULL CHECK (account_type IN ('checking', 'savings', 'investment', 'retirement', 'crypto', 'other')),
    institution_name TEXT,
    account_number TEXT, -- Should be encrypted in production
    account_holder_name TEXT,
    current_balance DECIMAL(15, 2) DEFAULT 0,
    as_of_date DATE DEFAULT CURRENT_DATE,
    is_joint BOOLEAN DEFAULT FALSE,
    is_primary BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Real Property V2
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

-- Vehicles V2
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

-- Monthly Expenses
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
    amount DECIMAL(15, 2) NOT NULL DEFAULT 0,
    frequency TEXT CHECK (frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')) DEFAULT 'monthly',
    normalized_monthly_amount DECIMAL(15, 2) GENERATED ALWAYS AS (
        CASE frequency
            WHEN 'weekly' THEN amount * 4.33
            WHEN 'biweekly' THEN amount * 2.17
            WHEN 'semimonthly' THEN amount * 2
            WHEN 'monthly' THEN amount
            WHEN 'quarterly' THEN amount / 3
            WHEN 'annual' THEN amount / 12
            ELSE amount
        END
    ) STORED,
    is_irs_standard BOOLEAN DEFAULT FALSE,
    irs_standard_amount DECIMAL(15, 2),
    use_irs_standard BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Income Sources (V2 - from interview data)
CREATE TABLE IF NOT EXISTS income_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    person_type TEXT NOT NULL CHECK (person_type IN ('taxpayer', 'spouse', 'joint', 'other')),
    income_type TEXT NOT NULL CHECK (income_type IN (
        'wages', 'social_security', 'pension', 'dividends_interest',
        'rental_gross', 'rental_expenses', 'distributions', 'alimony',
        'child_support', 'other', 'additional_1', 'additional_2'
    )),
    description TEXT,
    amount DECIMAL(15, 2) NOT NULL DEFAULT 0,
    frequency TEXT CHECK (frequency IN ('weekly', 'biweekly', 'semimonthly', 'monthly', 'quarterly', 'annual')) DEFAULT 'annual',
    normalized_monthly_amount DECIMAL(15, 2) GENERATED ALWAYS AS (
        CASE frequency
            WHEN 'weekly' THEN amount * 4.33
            WHEN 'biweekly' THEN amount * 2.17
            WHEN 'semimonthly' THEN amount * 2
            WHEN 'monthly' THEN amount
            WHEN 'quarterly' THEN amount / 3
            WHEN 'annual' THEN amount / 12
            ELSE amount
        END
    ) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- IRS Standards
CREATE TABLE IF NOT EXISTS irs_standards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    household_size INTEGER NOT NULL,
    county TEXT,
    state TEXT,
    food_standard DECIMAL(15, 2),
    housekeeping_standard DECIMAL(15, 2),
    apparel_standard DECIMAL(15, 2),
    personal_care_standard DECIMAL(15, 2),
    misc_standard DECIMAL(15, 2),
    food_clothing_misc_total DECIMAL(15, 2) GENERATED ALWAYS AS (
        COALESCE(food_standard, 0) + 
        COALESCE(housekeeping_standard, 0) + 
        COALESCE(apparel_standard, 0) + 
        COALESCE(personal_care_standard, 0) + 
        COALESCE(misc_standard, 0)
    ) STORED,
    public_transportation_standard DECIMAL(15, 2),
    operating_cost_car DECIMAL(15, 2),
    ownership_cost_car_one DECIMAL(15, 2),
    ownership_cost_car_two DECIMAL(15, 2),
    housing_standard DECIMAL(15, 2),
    health_out_of_pocket_standard DECIMAL(15, 2),
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);

-- ============================================================================
-- === MACRO-DERIVED TABLES (from macros.gs) ==================================
-- ============================================================================

-- WI Transfer Data (from runWITransfers macro)
CREATE TABLE IF NOT EXISTS wi_transfer_data (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    source_sheet TEXT NOT NULL, -- WI Raw Data {YY} sheet name
    lookup_key TEXT NOT NULL, -- AK3, AK28, or AK53 value (normalized tax period)
    lookup_cell TEXT NOT NULL, -- 'AK3', 'AK28', or 'AK53'
    q_value DECIMAL(15, 2), -- From AR7, AR32, or AR57
    r_value DECIMAL(15, 2), -- From AR8, AR33, or AR58
    s_value DECIMAL(15, 2), -- From AR9, AR34, or AR59
    t_value DECIMAL(15, 2), -- From AR10, AR35, or AR60
    source_cells TEXT, -- 'AR7:AR10', 'AR32:AR35', or 'AR57:AR60'
    transfer_order INTEGER NOT NULL, -- Processing order (last-wins overwrite mode)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Unfiled Return Classification (from NoAmendmentABC/Congrats macros)
CREATE TABLE IF NOT EXISTS unfiled_return_classification (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    classification TEXT NOT NULL, -- "Tax Prep 1099" or "Tax Prep W2"
    has_1099_keywords BOOLEAN DEFAULT FALSE,
    is_first_for_year BOOLEAN DEFAULT FALSE,
    service_labels JSONB, -- Array: ["COMPLIANCE", "1040 – W2", "RESO", "ABC", "NOTES"]
    service_values JSONB, -- Array: ["1", "1", "2", "2", "Info"] (mapped from L_MAP)
    extra_labels JSONB, -- G53: "Tax Planning (General Withholdings)", G54: "Federal Resolution (ABC)"
    extra_values JSONB, -- I53: 1, I54: 1
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Blurbs (from Blurb/Blurbs macros)
CREATE TABLE IF NOT EXISTS blurbs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    source_cell TEXT NOT NULL, -- U52, U53, or U150
    destination_range TEXT NOT NULL, -- J53:S57 or J53:S63
    content TEXT,
    values JSONB, -- Array of values for destination range (J:S columns)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Quick Set Values (from QS1-QS30 macros)
CREATE TABLE IF NOT EXISTS quick_set_values (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    row_number INTEGER NOT NULL CHECK (row_number BETWEEN 87 AND 116),
    source_cell TEXT NOT NULL, -- AC87-AC116
    destination_range TEXT NOT NULL, -- J87:U87 through J116:U116
    values JSONB NOT NULL, -- Array of 12 values for columns J-U
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id, row_number)
);

-- AUR Analysis (from AURcheck macro)
CREATE TABLE IF NOT EXISTS aur_analysis (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    tax_period TEXT NOT NULL, -- From Tax Investigation D9:D49
    filing_status TEXT, -- VLOOKUP from AT Raw Data column C
    return_filed TEXT, -- VLOOKUP from AT Raw Data column B
    account_balance DECIMAL(15, 2), -- VLOOKUP from AT Raw Data column G
    is_bold BOOLEAN DEFAULT FALSE, -- For hide/show logic (hideBoldRowsInD)
    row_number INTEGER, -- Original row number (9-49)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Duplicate Detections (from DupeCheck macro)
CREATE TABLE IF NOT EXISTS duplicate_detections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    sheet_name TEXT NOT NULL, -- WI Raw Data {YY}
    duplicate_count INTEGER NOT NULL DEFAULT 0,
    matching_values TEXT[] NOT NULL, -- Array of matching A-values
    first_location TEXT, -- Cell reference (e.g., "D5")
    first_location_row INTEGER, -- Row number for hyperlink
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- === ADDITIONAL TABLES (from other migrations) ==============================
-- ============================================================================

-- Extraction Progress Tracking
CREATE TABLE IF NOT EXISTS extraction_progress (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    extraction_type TEXT NOT NULL, -- 'at', 'wi', 'trt', 'logiqs', 'full'
    status TEXT NOT NULL, -- 'pending', 'processing', 'completed', 'failed'
    progress_percentage INTEGER DEFAULT 0,
    current_step TEXT,
    error_message TEXT,
    started_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    completed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Resolution Calculations
CREATE TABLE IF NOT EXISTS resolution_calculations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    calculation_type TEXT NOT NULL, -- 'ia', 'oic', 'cnc'
    monthly_payment DECIMAL(15, 2),
    term_months INTEGER,
    total_amount DECIMAL(15, 2),
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Resolution Analyses
CREATE TABLE IF NOT EXISTS resolution_analyses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    analysis_date DATE DEFAULT CURRENT_DATE,
    total_liability DECIMAL(15, 2),
    disposable_income DECIMAL(15, 2),
    asset_equity DECIMAL(15, 2),
    recommended_resolution TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- DI Calculations (Disposable Income)
CREATE TABLE IF NOT EXISTS di_calculations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    calculation_date DATE DEFAULT CURRENT_DATE,
    gross_income DECIMAL(15, 2),
    total_expenses DECIMAL(15, 2),
    irs_standards_total DECIMAL(15, 2),
    actual_expenses_total DECIMAL(15, 2),
    allowable_expenses DECIMAL(15, 2),
    disposable_income DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Resolution Scenarios
CREATE TABLE IF NOT EXISTS resolution_scenarios (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    scenario_name TEXT NOT NULL,
    resolution_type TEXT NOT NULL, -- 'ia', 'oic', 'cnc'
    monthly_payment DECIMAL(15, 2),
    term_months INTEGER,
    total_cost DECIMAL(15, 2),
    savings DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Cost of Inaction Projections
CREATE TABLE IF NOT EXISTS cost_of_inaction_projections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    projection_date DATE DEFAULT CURRENT_DATE,
    months_projected INTEGER,
    current_balance DECIMAL(15, 2),
    projected_balance DECIMAL(15, 2),
    interest_penalty_cost DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Interest Penalty Monthly Schedule
CREATE TABLE IF NOT EXISTS interest_penalty_monthly_schedule (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    month_start DATE NOT NULL,
    month_end DATE NOT NULL,
    beginning_balance DECIMAL(15, 2),
    interest_rate DECIMAL(5, 4),
    interest_amount DECIMAL(15, 2),
    penalty_amount DECIMAL(15, 2),
    ending_balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Interest Penalty Daily Schedule
CREATE TABLE IF NOT EXISTS interest_penalty_daily_schedule (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tax_year_id UUID REFERENCES tax_years(id) ON DELETE CASCADE,
    date DATE NOT NULL,
    beginning_balance DECIMAL(15, 2),
    interest_rate DECIMAL(5, 4),
    interest_amount DECIMAL(15, 2),
    penalty_amount DECIMAL(15, 2),
    ending_balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- IRS Interest Rates
CREATE TABLE IF NOT EXISTS irs_interest_rates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    effective_date DATE NOT NULL,
    rate DECIMAL(5, 4) NOT NULL,
    rate_type TEXT NOT NULL, -- 'underpayment', 'overpayment', 'corporate'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(effective_date, rate_type)
);

-- Penalty Configuration
CREATE TABLE IF NOT EXISTS penalty_configuration (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    penalty_type TEXT NOT NULL UNIQUE, -- 'failure_to_file', 'failure_to_pay', 'accuracy_related'
    rate_per_month DECIMAL(5, 4),
    max_rate DECIMAL(5, 4),
    min_amount DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Interest Rates (standalone)
CREATE TABLE IF NOT EXISTS interest_rates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    effective_date DATE NOT NULL,
    rate DECIMAL(5, 4) NOT NULL,
    rate_type TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(effective_date, rate_type)
);

-- ============================================================================
-- === SUMMARY ===============================================================
-- ============================================================================
-- Total Tables: 40+
-- 
-- Core Entities: 3 (clients, cases, tax_years)
-- Income/Activity: 2 (income_documents, account_activity)
-- Projections/CSED: 2 (tax_projections, csed_tolling_events)
-- Resolution: 1 (resolution_options)
-- Business Rules: 4 (wi_type_rules, at_transaction_rules, csed_calculation_rules, status_definitions)
-- TRT: 1 (trt_records)
-- Logiqs Raw Data: 1 (logiqs_raw_data) + 4 grid tables
-- Normalized V2: 9 (employment_information, household_information, household_members, financial_accounts, real_property_v2, vehicles_v2, monthly_expenses, income_sources, irs_standards)
-- Macro-Derived: 6 (wi_transfer_data, unfiled_return_classification, blurbs, quick_set_values, aur_analysis, duplicate_detections)
-- Additional: 8 (extraction_progress, resolution_calculations, resolution_analyses, di_calculations, resolution_scenarios, cost_of_inaction_projections, interest_penalty_monthly_schedule, interest_penalty_daily_schedule, irs_interest_rates, penalty_configuration, interest_rates)
-- ============================================================================

