# Excel Cell Reference to Database Schema Mapping

**Purpose**: Complete mapping from Excel cell references (B3, C61, AL7, etc.) to normalized database schema with semantic column names.

**Based on**: Architecture Review Recommendations - Semantic Naming Strategy

---

## 1. Logiqs Raw Data Tab → Normalized Tables

### Employment Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| B3 | `logiqs_raw_data.b3` | `employment_information.employer_name` | `employment_information` | `employer_name` | Taxpayer employer |
| B4 | `logiqs_raw_data.b4` | `employment_information.employment_start_date` | `employment_information` | `employment_start_date` | Taxpayer start date |
| B5 | `logiqs_raw_data.b5` | `employment_information.gross_annual_income` | `employment_information` | `gross_annual_income` | Taxpayer gross (annual) |
| B6 | `logiqs_raw_data.b6` | `employment_information.net_annual_income` | `employment_information` | `net_annual_income` | Taxpayer net (annual) |
| B7 | `logiqs_raw_data.b7` | `employment_information.pay_frequency` | `employment_information` | `pay_frequency` | Taxpayer pay frequency |
| C3 | `logiqs_raw_data.c3` | `employment_information.employer_name` | `employment_information` | `employer_name` | Spouse employer (person_type='spouse') |
| C4 | `logiqs_raw_data.c4` | `employment_information.employment_start_date` | `employment_information` | `employment_start_date` | Spouse start date |
| C5 | `logiqs_raw_data.c5` | `employment_information.gross_annual_income` | `employment_information` | `gross_annual_income` | Spouse gross (annual) |
| C6 | `logiqs_raw_data.c6` | `employment_information.net_annual_income` | `employment_information` | `net_annual_income` | Spouse net (annual) |
| C7 | `logiqs_raw_data.c7` | `employment_information.pay_frequency` | `employment_information` | `pay_frequency` | Spouse pay frequency |
| **AL7** | `logiqs_raw_data.al7` | `employment_information.gross_monthly_income` | `employment_information` | `gross_monthly_income` | Taxpayer monthly (calculated from annual) |
| **AL8** | `logiqs_raw_data.al8` | `employment_information.gross_monthly_income` | `employment_information` | `gross_monthly_income` | Spouse monthly (calculated from annual) |
| **C61** | `logiqs_raw_data.c61` | `employment_information.employer_name` | `employment_information` | `employer_name` | Used in ResoOptionsPatch D184 |
| **C76** | `logiqs_raw_data.c76` | `employment_information.employer_name` | `employment_information` | `employer_name` | Used in ResoOptionsPatch D185 |

### Household Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| B10 | `logiqs_raw_data.b10` | `household_information.total_household_members` | `household_information` | `total_household_members` | Household size |
| B11 | `logiqs_raw_data.b11` | `household_information.taxpayer_next_tax_return` | `household_information` | `taxpayer_next_tax_return` | Dependents (TP) |
| B12 | `logiqs_raw_data.b12` | `household_information.taxpayer_spouse_claim` | `household_information` | `taxpayer_spouse_claim` | Dependents (Spouse) |
| B13 | `logiqs_raw_data.b13` | `household_information.taxpayer_length_of_residency` | `household_information` | `taxpayer_length_of_residency` | Length of residency |
| B14 | `logiqs_raw_data.b14` | `household_information.taxpayer_occupancy_status` | `household_information` | `taxpayer_occupancy_status` | Occupancy status |
| C10 | `logiqs_raw_data.c10` | `household_information.total_household_members` | `household_information` | `total_household_members` | (Same as B10) |
| C11 | `logiqs_raw_data.c11` | `household_information.spouse_next_tax_return` | `household_information` | `spouse_next_tax_return` | Spouse dependents |
| C12 | `logiqs_raw_data.c12` | `household_information.spouse_spouse_claim` | `household_information` | `spouse_spouse_claim` | Spouse claim |
| C13 | `logiqs_raw_data.c13` | `household_information.spouse_length_of_residency` | `household_information` | `spouse_length_of_residency` | Spouse residency |
| C14 | `logiqs_raw_data.c14` | `household_information.spouse_occupancy_status` | `household_information` | `spouse_occupancy_status` | Spouse occupancy |
| B50 | `logiqs_raw_data.b50` | `household_information.members_under_65` | `household_information` | `members_under_65` | Family size under 65 |
| B51 | `logiqs_raw_data.b51` | `household_information.members_over_65` | `household_information` | `members_over_65` | Family size over 65 |
| B52 | `logiqs_raw_data.b52` | `household_information.state` | `household_information` | `state` | State |
| B53 | `logiqs_raw_data.b53` | `household_information.county` | `household_information` | `county` | County |

### Assets Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| B18 | `logiqs_raw_data.b18` | `SUM(financial_accounts.current_balance)` | `financial_accounts` | `current_balance` | Bank accounts total (calculated) |
| B19 | `logiqs_raw_data.b19` | `financial_accounts.current_balance` | `financial_accounts` | `current_balance` | Cash on hand (account_type='other') |
| B20 | `logiqs_raw_data.b20` | `financial_accounts.current_balance` | `financial_accounts` | `current_balance` | Investments (account_type='investment') |
| B21 | `logiqs_raw_data.b21` | `financial_accounts.current_balance` | `financial_accounts` | `current_balance` | Life insurance (account_type='other') |
| B22 | `logiqs_raw_data.b22` | `financial_accounts.current_balance` | `financial_accounts` | `current_balance` | Retirement (account_type='retirement') |
| B23 | `logiqs_raw_data.b23` | `real_property_v2.current_market_value` | `real_property_v2` | `current_market_value` | Real estate market value |
| B24-B27 | `logiqs_raw_data.b24-b27` | `vehicles_v2.current_value` | `vehicles_v2` | `current_value` | Vehicle 1-4 market values |
| B28 | `logiqs_raw_data.b28` | (Other assets) | `financial_accounts` | `current_balance` | Personal effects (account_type='other') |
| B29 | `logiqs_raw_data.b29` | (Other assets) | `financial_accounts` | `current_balance` | Other assets (account_type='other') |
| D20-D29 | `logiqs_raw_data.d20-d29` | Various loan balances | `real_property_v2.mortgage_balance`, `vehicles_v2.loan_balance` | `mortgage_balance`, `loan_balance` | Loans on assets |

### Income Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| B33 | `logiqs_raw_data.b33` | `income_sources.amount` | `income_sources` | `amount` | Taxpayer wages (income_type='wages', person_type='taxpayer') |
| B34 | `logiqs_raw_data.b34` | `income_sources.amount` | `income_sources` | `amount` | Taxpayer social security |
| B35 | `logiqs_raw_data.b35` | `income_sources.amount` | `income_sources` | `amount` | Taxpayer pension |
| B36 | `logiqs_raw_data.b36` | `income_sources.amount` | `income_sources` | `amount` | Spouse wages |
| B37 | `logiqs_raw_data.b37` | `income_sources.amount` | `income_sources` | `amount` | Spouse social security |
| B38 | `logiqs_raw_data.b38` | `income_sources.amount` | `income_sources` | `amount` | Spouse pension |
| B39 | `logiqs_raw_data.b39` | `income_sources.amount` | `income_sources` | `amount` | Dividends/Interest (person_type='joint') |
| B40 | `logiqs_raw_data.b40` | `income_sources.amount` | `income_sources` | `amount` | Rental gross (income_type='rental_gross') |
| B41 | `logiqs_raw_data.b41` | `income_sources.amount` | `income_sources` | `amount` | Rental expenses (income_type='rental_expenses') |
| B42 | `logiqs_raw_data.b42` | `income_sources.amount` | `income_sources` | `amount` | Distributions |
| B43 | `logiqs_raw_data.b43` | `income_sources.amount` | `income_sources` | `amount` | Alimony |
| B44 | `logiqs_raw_data.b44` | `income_sources.amount` | `income_sources` | `amount` | Child support |
| B45 | `logiqs_raw_data.b45` | `income_sources.amount` | `income_sources` | `amount` | Other income |
| B46 | `logiqs_raw_data.b46` | `income_sources.amount` | `income_sources` | `amount` | Additional income 1 |
| B47 | `logiqs_raw_data.b47` | `income_sources.amount` | `income_sources` | `amount` | Additional income 2 |

### Expenses Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| B56 | `logiqs_raw_data.b56` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Food (expense_category='food') |
| B57 | `logiqs_raw_data.b57` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Housekeeping (expense_category='housekeeping') |
| B58 | `logiqs_raw_data.b58` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Apparel (expense_category='apparel') |
| B59 | `logiqs_raw_data.b59` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Personal care (expense_category='personal_care') |
| B60 | `logiqs_raw_data.b60` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Misc (expense_category='misc') |
| B64-B75 | `logiqs_raw_data.b64-b75` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Housing expenses (expense_category='housing' or 'utilities') |
| **B79** | `logiqs_raw_data.b79` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Health insurance (expense_category='healthcare', used in ResoOptionsPatch D189) |
| B80-B81 | `logiqs_raw_data.b80-b81` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Healthcare expenses |
| B84 | `logiqs_raw_data.b84` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Taxes (expense_category='taxes') |
| **B87** | `logiqs_raw_data.b87` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Court payments (expense_category='court_payments', used in ResoOptionsPatch D194) |
| **B88** | `logiqs_raw_data.b88` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Child care (expense_category='child_care', used in ResoOptionsPatch D195) |
| B89 | `logiqs_raw_data.b89` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Whole life insurance |
| **B90** | `logiqs_raw_data.b90` | `monthly_expenses.amount` | `monthly_expenses` | `monthly_expenses` | Term life insurance (used in ResoOptionsPatch D196) |
| AK2 | `logiqs_raw_data.ak2` | `COUNT(vehicles_v2.id)` | `vehicles_v2` | (calculated) | Vehicle count |
| AK4 | `logiqs_raw_data.ak4` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Public transportation |
| AK5 | `logiqs_raw_data.ak5` | `SUM(monthly_expenses.amount)` | `monthly_expenses` | (calculated) | Auto expense total |
| AK6 | `logiqs_raw_data.ak6` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Auto insurance |
| **AK7** | `logiqs_raw_data.ak7` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Auto payment 1 (used in ResoOptionsPatch E186) |
| **AK8** | `logiqs_raw_data.ak8` | `monthly_expenses.amount` | `monthly_expenses` | `amount` | Auto payment 2 (used in ResoOptionsPatch E186) |

### IRS Standards Section

| Excel Cell | Old Schema | New Schema | Table | Column | Notes |
|------------|------------|------------|-------|--------|-------|
| C56 | `logiqs_raw_data.c56` | `irs_standards.food_standard` | `irs_standards` | `food_standard` | Food standard |
| C57 | `logiqs_raw_data.c57` | `irs_standards.housekeeping_standard` | `irs_standards` | `housekeeping_standard` | Housekeeping standard |
| C58 | `logiqs_raw_data.c58` | `irs_standards.apparel_standard` | `irs_standards` | `apparel_standard` | Apparel standard |
| C59 | `logiqs_raw_data.c59` | `irs_standards.personal_care_standard` | `irs_standards` | `personal_care_standard` | Personal care standard |
| C60 | `logiqs_raw_data.c60` | `irs_standards.misc_standard` | `irs_standards` | `misc_standard` | Misc standard |
| C61 (IRS) | `logiqs_raw_data.c61_irs` | `irs_standards.food_clothing_misc_total` | `irs_standards` | `food_clothing_misc_total` | Total (calculated) |
| **AL4** | `logiqs_raw_data.al4` | `irs_standards.public_transportation_standard` | `irs_standards` | `public_transportation_standard` | Public trans (used in ResoOptionsPatch E188) |
| **AL5** | `logiqs_raw_data.al5` | `irs_standards.food_standard` | `irs_standards` | `food_standard` | Food (used in ResoOptionsPatch D187) |
| **AL7** | `logiqs_raw_data.al7` | `employment_information.gross_monthly_income` | `employment_information` | `gross_monthly_income` | Taxpayer monthly (used in ResoOptionsPatch D186) |
| **AL8** | `logiqs_raw_data.al8` | `employment_information.gross_monthly_income` | `employment_information` | `gross_monthly_income` | Spouse monthly (used in ResoOptionsPatch D186) |
| C76 | `logiqs_raw_data.c76` | `irs_standards.housing_standard` | `irs_standards` | `housing_standard` | Housing standard |
| **C80** | `logiqs_raw_data.c80` | `irs_standards.health_out_of_pocket_standard` | `irs_standards` | `health_out_of_pocket_standard` | Health OOP (used in ResoOptionsPatch D190) |

---

## 2. ResoOptionsPatch Formula Mappings

| Formula Cell | Excel Formula | Database Implementation | Function/View |
|--------------|---------------|------------------------|---------------|
| D184 | `='Logiqs Raw Data'!C61` | `employment_information.employer_name WHERE person_type='taxpayer'` | Direct lookup |
| D185 | `='logiqs raw data'!C76` | `employment_information.employer_name WHERE person_type='spouse'` | Direct lookup |
| D186 | `=SUM('logiqs raw data'!AL7:AL8)` | `calculate_total_monthly_income(case_id).total_income` | `calculate_total_monthly_income()` |
| E186 | `=SUM('logiqs raw data'!AK7:AK8)` | `SUM(monthly_expenses.amount WHERE expense_category='transportation' AND description LIKE '%payment%')` | Direct query |
| D187 | `='logiqs raw data'!AL5` | `irs_standards.food_standard` | Direct lookup |
| E188 | `='logiqs raw data'!AL4` | `irs_standards.public_transportation_standard` | Direct lookup |
| D189 | `='logiqs raw data'!B79` | `monthly_expenses.amount WHERE expense_category='healthcare' AND description LIKE '%insurance%'` | Direct query |
| D190 | `='logiqs raw data'!C80` | `irs_standards.health_out_of_pocket_standard` | Direct lookup |
| D194 | `='logiqs raw data'!B87` | `monthly_expenses.amount WHERE expense_category='court_payments'` | Direct query |
| D195 | `='logiqs raw data'!B88` | `monthly_expenses.amount WHERE expense_category='child_care'` | Direct query |
| D196 | `='logiqs raw data'!B90` | `monthly_expenses.amount WHERE expense_category='insurance' AND description LIKE '%term%'` | Direct query |

---

## 3. Grid Tables Mapping

### Vehicles Grid (Columns I-P)

| Excel Column | Old Schema | New Schema | Table | Column |
|--------------|------------|------------|-------|--------|
| I (Year) | `logiqs_raw_data_vehicles.year` | `vehicles_v2.year` | `vehicles_v2` | `year` |
| J (Make) | `logiqs_raw_data_vehicles.make` | `vehicles_v2.make` | `vehicles_v2` | `make` |
| K (Model) | `logiqs_raw_data_vehicles.model` | `vehicles_v2.model` | `vehicles_v2` | `model` |
| L (Current Value) | `logiqs_raw_data_vehicles.current_value` | `vehicles_v2.current_value` | `vehicles_v2` | `current_value` |
| M (Mileage) | `logiqs_raw_data_vehicles.mileage` | `vehicles_v2.mileage` | `vehicles_v2` | `mileage` |
| N (Monthly Payment) | `logiqs_raw_data_vehicles.monthly_payment` | `vehicles_v2.monthly_payment` | `vehicles_v2` | `monthly_payment` |
| O (Loan Balance) | `logiqs_raw_data_vehicles.loan_balance` | `vehicles_v2.loan_balance` | `vehicles_v2` | `loan_balance` |
| P (Final Payment Date) | `logiqs_raw_data_vehicles.final_payment_date` | `vehicles_v2.final_payment_date` | `vehicles_v2` | `final_payment_date` |

### Real Property Grid (Columns S-Y)

| Excel Column | Old Schema | New Schema | Table | Column |
|--------------|------------|------------|-------|--------|
| S (Property Address) | `logiqs_raw_data_real_property.property_address` | `real_property_v2.address` | `real_property_v2` | `address` |
| T (Current Value) | `logiqs_raw_data_real_property.current_value` | `real_property_v2.current_market_value` | `real_property_v2` | `current_market_value` |
| U (Purchased Date) | `logiqs_raw_data_real_property.purchased_date` | `real_property_v2.purchase_date` | `real_property_v2` | `purchase_date` |
| V (Purchased Price) | `logiqs_raw_data_real_property.purchased_price` | `real_property_v2.purchase_price` | `real_property_v2` | `purchase_price` |
| W (Monthly Payment) | `logiqs_raw_data_real_property.monthly_payment` | `real_property_v2.monthly_payment` | `real_property_v2` | `monthly_payment` |
| X (Loan Balance) | `logiqs_raw_data_real_property.loan_balance` | `real_property_v2.mortgage_balance` | `real_property_v2` | `mortgage_balance` |
| Y (Final Payment Date) | `logiqs_raw_data_real_property.final_payment_date` | `real_property_v2.final_payment_date` | `real_property_v2` | `final_payment_date` |

### Bank Accounts Grid (Columns AB-AD)

| Excel Column | Old Schema | New Schema | Table | Column |
|--------------|------------|------------|-------|--------|
| AB (Type) | `logiqs_raw_data_bank_accounts.type` | `financial_accounts.account_type` | `financial_accounts` | `account_type` |
| AC (Full Name) | `logiqs_raw_data_bank_accounts.full_name` | `financial_accounts.account_holder_name` | `financial_accounts` | `account_holder_name` |
| AD (Balance) | `logiqs_raw_data_bank_accounts.balance` | `financial_accounts.current_balance` | `financial_accounts` | `current_balance` |

---

## 4. Migration Strategy

### Phase 1: Data Mapping
1. Extract all data from `logiqs_raw_data` table
2. Map cell references to new normalized tables using this mapping
3. Transform data according to business rules

### Phase 2: Data Migration
1. Insert into `employment_information` (from B3-B7, C3-C7, AL7, AL8)
2. Insert into `household_information` (from B10-B14, C10-C14, B50-B53)
3. Insert into `financial_accounts` (from B18-B19, B20-B22, bank accounts grid)
4. Insert into `real_property_v2` (from B23, D23, real property grid)
5. Insert into `vehicles_v2` (from B24-B27, D24-D27, vehicles grid)
6. Insert into `income_sources` (from B33-B47)
7. Insert into `monthly_expenses` (from B56-B90, AK2-AK8)
8. Insert into `irs_standards` (from C56-C61, AL4-AL8, C76, C80)

### Phase 3: Validation
1. Verify all formulas calculate correctly
2. Compare results with original Excel calculations
3. Test ResoOptionsPatch formulas
4. Validate data integrity constraints

---

**Last Updated**: 2025-01-27  
**Status**: Ready for implementation

