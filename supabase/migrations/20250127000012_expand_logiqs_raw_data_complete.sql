-- Migration: Expand Logiqs Raw Data to include ALL fields from interview endpoint
-- Based on COMPLETE_FIELD_INVENTORY.md - Logiqs Raw Data Tab section

-- ============================================================================
-- === EXPAND LOGIQS_RAW_DATA TABLE ==========================================
-- ============================================================================

-- Add structured JSONB columns for major sections
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS employment JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS household JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS assets JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS income JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS expenses JSONB;
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS irs_standards JSONB;

-- Add individual cell reference columns for commonly used fields
-- Employment Section (Taxpayer - Column B)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b3 TEXT; -- employment.clientEmployer
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b4 DATE; -- employment.clientStartWorkingDate
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b5 DECIMAL(15, 2); -- employment.clientGrossIncome
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b6 DECIMAL(15, 2); -- employment.clientNetIncome
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b7 TEXT; -- employment.clientFrequentlyPaid

-- Employment Section (Spouse - Column C)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c3 TEXT; -- employment.spouseEmployer
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c4 DATE; -- employment.spouseStartWorkingDate
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c5 DECIMAL(15, 2); -- employment.spouseGrossIncome
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c6 DECIMAL(15, 2); -- employment.spouseNetIncome
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c7 TEXT; -- employment.spouseFrequentlyPaid

-- Household Section (Taxpayer - Column B)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b10 TEXT; -- employment.clientHouseMembers
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b11 TEXT; -- employment.clientNextTaxReturn
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b12 TEXT; -- employment.clientSpouseClaim
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b13 TEXT; -- employment.clientLengthofresidency
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b14 TEXT; -- employment.clientOccupancyStatus

-- Household Section (Spouse - Column C)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c10 TEXT; -- employment.spouseHouseMembers
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c11 TEXT; -- employment.spouseNextTaxReturn
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c12 TEXT; -- employment.spouseSpouseClaim
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c13 TEXT; -- employment.spouseLengthofresidency
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c14 TEXT; -- employment.spouseOccupancyStatus

-- Assets Section (Column B - Market Values)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b18 DECIMAL(15, 2); -- assets.bankAccounts.accountsData (total)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b19 DECIMAL(15, 2); -- assets.cashOnHand
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b20 DECIMAL(15, 2); -- assets.investments.investmentMarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b21 DECIMAL(15, 2); -- assets.lifeInsurance.insuranceMarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b22 DECIMAL(15, 2); -- assets.retirement.retirementMarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b23 DECIMAL(15, 2); -- assets.realProperty.realEstateMarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b24 DECIMAL(15, 2); -- assets.vehicles.vehicle1MarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b25 DECIMAL(15, 2); -- assets.vehicles.vehicle2MarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b26 DECIMAL(15, 2); -- assets.vehicles.vehicle3MarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b27 DECIMAL(15, 2); -- assets.vehicles.vehicle4MarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b28 DECIMAL(15, 2); -- assets.personalEffects.personalEffectsMarketValue
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b29 DECIMAL(15, 2); -- assets.otherAssets.otherAssetsMarketValue

-- Assets Section (Column D - Loans)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d20 DECIMAL(15, 2); -- assets.investments.investmentLoan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d21 DECIMAL(15, 2); -- assets.lifeInsurance.insuranceLoan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d22 DECIMAL(15, 2); -- assets.retirement.retirementLoan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d23 DECIMAL(15, 2); -- assets.realProperty.realEstateLoan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d24 DECIMAL(15, 2); -- assets.vehicles.vehicle1Loan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d25 DECIMAL(15, 2); -- assets.vehicles.vehicle2Loan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d26 DECIMAL(15, 2); -- assets.vehicles.vehicle3Loan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d27 DECIMAL(15, 2); -- assets.vehicles.vehicle4Loan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d28 DECIMAL(15, 2); -- assets.personalEffects.personalEffectsLoan
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS d29 DECIMAL(15, 2); -- assets.otherAssets.otherAssetsLoan

-- Income Section (Taxpayer - Column B)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b33 DECIMAL(15, 2); -- income.taxpayerIncome.wages
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b34 DECIMAL(15, 2); -- income.taxpayerIncome.socialSecurity
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b35 DECIMAL(15, 2); -- income.taxpayerIncome.pension

-- Income Section (Spouse - Column B)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b36 DECIMAL(15, 2); -- income.spouseIncome.wages
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b37 DECIMAL(15, 2); -- income.spouseIncome.socialSecurity
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b38 DECIMAL(15, 2); -- income.spouseIncome.pension

-- Income Section (Other - Column B)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b39 DECIMAL(15, 2); -- income.otherIncome.dividendsInterest
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b40 DECIMAL(15, 2); -- income.otherIncome.rentalGross
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b41 DECIMAL(15, 2); -- income.otherIncome.rentalExpenses
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b42 DECIMAL(15, 2); -- income.otherIncome.distributions
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b43 DECIMAL(15, 2); -- income.otherIncome.alimony
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b44 DECIMAL(15, 2); -- income.otherIncome.childSupport
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b45 DECIMAL(15, 2); -- income.otherIncome.other
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b46 DECIMAL(15, 2); -- raw_data.IncomeAdditional1
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b47 DECIMAL(15, 2); -- raw_data.IncomeAdditional2

-- Expenses Section - Family Size & Location
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b50 TEXT; -- expenses.familySize.under65
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b51 TEXT; -- expenses.familySize.over65
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b52 TEXT; -- expenses.location.state
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b53 TEXT; -- expenses.location.county

-- Expenses Section - Food/Clothing/Misc
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b56 DECIMAL(15, 2); -- expenses.foodClothingMisc.food
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b57 DECIMAL(15, 2); -- expenses.foodClothingMisc.housekeeping
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b58 DECIMAL(15, 2); -- expenses.foodClothingMisc.apparel
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b59 DECIMAL(15, 2); -- expenses.foodClothingMisc.personalCare
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b60 DECIMAL(15, 2); -- expenses.foodClothingMisc.misc

-- Expenses Section - Housing
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b64 DECIMAL(15, 2); -- expenses.housing.mortgageLien1
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b65 DECIMAL(15, 2); -- expenses.housing.mortgageLien2
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b66 DECIMAL(15, 2); -- expenses.housing.rent
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b67 DECIMAL(15, 2); -- expenses.housing.insurance
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b68 DECIMAL(15, 2); -- expenses.housing.propertyTax
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b69 DECIMAL(15, 2); -- expenses.housing.utilities.gas
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b70 DECIMAL(15, 2); -- expenses.housing.utilities.electricity
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b71 DECIMAL(15, 2); -- expenses.housing.utilities.water
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b72 DECIMAL(15, 2); -- expenses.housing.utilities.sewer
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b73 DECIMAL(15, 2); -- expenses.housing.utilities.cable
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b74 DECIMAL(15, 2); -- expenses.housing.utilities.trash
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b75 DECIMAL(15, 2); -- expenses.housing.utilities.phone

-- Expenses Section - Healthcare
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b80 DECIMAL(15, 2); -- expenses.healthcare.prescriptions
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b81 DECIMAL(15, 2); -- expenses.healthcare.copays

-- Expenses Section - Taxes
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b84 DECIMAL(15, 2); -- expenses.taxes

-- Expenses Section - Other Expenses
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS b89 DECIMAL(15, 2); -- raw_data.ExpenseWholeLifeInsurance
-- Note: b87, b88, b90 already exist (assets and other expenses)

-- Expenses Section - Transportation (Column AK)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS ak2 TEXT; -- expenses.transportation.vehicleCount
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS ak4 DECIMAL(15, 2); -- expenses.transportation.publicTransportation
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS ak5 DECIMAL(15, 2); -- raw_data.ExpenseAutoTotal
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS ak6 DECIMAL(15, 2); -- expenses.transportation.autoInsurance
-- Note: ak7, ak8 already exist (auto payments)

-- IRS Standards (Column C)
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c56 DECIMAL(15, 2); -- Result.Food
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c57 DECIMAL(15, 2); -- Result.Housekeeping
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c58 DECIMAL(15, 2); -- Result.Apparel
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c59 DECIMAL(15, 2); -- Result.PersonalCare
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c60 DECIMAL(15, 2); -- Result.Misc
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS c61_irs DECIMAL(15, 2); -- Result.FoodClothingMiscTotal (separate from c61 employment)
-- Note: c61 already exists for employment.clientEmployer, we'll use c61_irs for IRS standards

-- IRS Standards (Column AL)
-- Note: al4, al5, al7, al8 already exist
ALTER TABLE logiqs_raw_data ADD COLUMN IF NOT EXISTS al6 DECIMAL(15, 2); -- Additional AL column if needed

-- Add comments for documentation
COMMENT ON COLUMN logiqs_raw_data.employment IS 'Employment data (taxpayer and spouse) - JSONB structure';
COMMENT ON COLUMN logiqs_raw_data.household IS 'Household data (size, dependents, residency) - JSONB structure';
COMMENT ON COLUMN logiqs_raw_data.assets IS 'Assets data (bank accounts, vehicles, real estate, etc.) - JSONB structure';
COMMENT ON COLUMN logiqs_raw_data.income IS 'Income data (taxpayer, spouse, other) - JSONB structure';
COMMENT ON COLUMN logiqs_raw_data.expenses IS 'Expenses data (housing, transportation, healthcare, etc.) - JSONB structure';
COMMENT ON COLUMN logiqs_raw_data.irs_standards IS 'IRS standards data - JSONB structure';

-- ============================================================================
-- === CREATE GRID TABLES ====================================================
-- ============================================================================

-- Vehicles Grid Table (Columns I-P, starting row 3)
CREATE TABLE IF NOT EXISTS logiqs_raw_data_vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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

CREATE INDEX IF NOT EXISTS idx_logiqs_vehicles_logiqs_id ON logiqs_raw_data_vehicles(logiqs_raw_data_id);

CREATE TRIGGER update_logiqs_vehicles_updated_at BEFORE UPDATE ON logiqs_raw_data_vehicles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE logiqs_raw_data_vehicles IS 'Vehicles grid table from Logiqs Raw Data tab (Columns I-P)';

-- Real Property Grid Table (Columns S-Y, starting row 3)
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
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_logiqs_real_property_logiqs_id ON logiqs_raw_data_real_property(logiqs_raw_data_id);

CREATE TRIGGER update_logiqs_real_property_updated_at BEFORE UPDATE ON logiqs_raw_data_real_property
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE logiqs_raw_data_real_property IS 'Real property grid table from Logiqs Raw Data tab (Columns S-Y)';

-- Bank Accounts Grid Table (Columns AB-AD, starting row 3)
CREATE TABLE IF NOT EXISTS logiqs_raw_data_bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    type TEXT,
    full_name TEXT,
    balance DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_logiqs_bank_accounts_logiqs_id ON logiqs_raw_data_bank_accounts(logiqs_raw_data_id);

CREATE TRIGGER update_logiqs_bank_accounts_updated_at BEFORE UPDATE ON logiqs_raw_data_bank_accounts
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE logiqs_raw_data_bank_accounts IS 'Bank accounts grid table from Logiqs Raw Data tab (Columns AB-AD)';

-- Other Expenses Grid Table (Starting row 91)
CREATE TABLE IF NOT EXISTS logiqs_raw_data_other_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logiqs_raw_data_id UUID REFERENCES logiqs_raw_data(id) ON DELETE CASCADE,
    name TEXT,
    amount DECIMAL(15, 2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_logiqs_other_expenses_logiqs_id ON logiqs_raw_data_other_expenses(logiqs_raw_data_id);

CREATE TRIGGER update_logiqs_other_expenses_updated_at BEFORE UPDATE ON logiqs_raw_data_other_expenses
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE logiqs_raw_data_other_expenses IS 'Other expenses grid table from Logiqs Raw Data tab (starting row 91)';

