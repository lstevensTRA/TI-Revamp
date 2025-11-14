# Data Flow: Raw AT, Raw WI, Logiqs → Database Schema (ACTUAL CODE WORKFLOW)

**Based on actual code in `backend/app/services/transcript_pipeline.py` and `backend/app/services/data_saver.py`**

```mermaid
graph TB
    subgraph "TiParser API Calls (transcript_pipeline.py)"
        AT_API["/analysis/at/case_id<br/>parse_pdf_with_tiparser()"]
        WI_API["/analysis/wi/case_id<br/>parse_pdf_with_tiparser()"]
    end
    
    subgraph "CaseHelper API Call"
        LOGIQS_API["/api/cases/case_id/interview<br/>InterviewFetcher.fetch_interview_data()"]
    end
    
    subgraph "Raw AT Response Fields"
        AT_FIELDS["records[]:<br/>  - tax_year<br/>  - filing_status<br/>  - adjusted_gross_income<br/>  - tax_per_return<br/>  - account_balance<br/>  - transactions[]:<br/>    * code<br/>    * explanation<br/>    * date<br/>    * data (amount)"]
    end
    
    subgraph "Raw WI Response Fields"
        WI_FIELDS["forms[]:<br/>  - Year<br/>  - Form (W-2, 1099-*)<br/>  - Category<br/>  - Issuer {ID, Name, Address}<br/>  - Recipient {ID, Name, Address}<br/>  - Fields (JSONB)<br/>  - Income<br/>  - Withholding"]
    end
    
    subgraph "Logiqs Interview Response Fields"
        LOGIQS_FIELDS["employment {<br/>  clientEmployer,<br/>  clientGrossIncome,<br/>  spouseEmployer,<br/>  ...}<br/>assets {<br/>  bankAccounts,<br/>  vehicles,<br/>  realProperty,<br/>  ...}<br/>income {<br/>  taxpayerIncome,<br/>  spouseIncome,<br/>  otherIncome,<br/>  ...}<br/>expenses {<br/>  foodClothingMisc,<br/>  housing,<br/>  healthcare,<br/>  transportation,<br/>  ...}<br/>Result {<br/>  Food, Housekeeping,<br/>  Apparel, PersonalCare,<br/>  Misc, PublicTrans,<br/>  HealthOutOfPocket,<br/>  ...}"]
    end
    
    subgraph "Data Saver Functions (data_saver.py)"
        SAVE_AT["save_at_data()<br/>Lines 127-286"]
        SAVE_WI["save_wi_data()<br/>Lines 289-423"]
        SAVE_LOGIQS["save_logiqs_raw_data()<br/>Lines 681-1033"]
    end
    
    subgraph "Database Tables - ACTUALLY SAVED"
        TAX_YEARS["tax_years<br/>├─ year<br/>├─ return_filed<br/>├─ filing_status<br/>├─ calculated_agi<br/>├─ calculated_tax_liability<br/>├─ calculated_account_balance<br/>└─ return_filed_date"]
        
        ACCOUNT_ACTIVITY["account_activity<br/>├─ tax_year_id (FK)<br/>├─ activity_date<br/>├─ irs_transaction_code<br/>├─ explanation<br/>├─ amount<br/>├─ calculated_transaction_type<br/>├─ affects_balance<br/>├─ affects_csed<br/>└─ indicates_collection_action"]
        
        INCOME_DOCS["income_documents<br/>├─ tax_year_id (FK)<br/>├─ document_type<br/>├─ gross_amount<br/>├─ federal_withholding<br/>├─ calculated_category<br/>├─ is_self_employment<br/>├─ include_in_projection<br/>├─ issuer_id, issuer_name, issuer_address<br/>├─ recipient_id, recipient_name, recipient_address<br/>└─ fields (JSONB)"]
        
        EMPLOYMENT["employment_information<br/>├─ case_id (FK)<br/>├─ person_type<br/>├─ employer_name<br/>├─ employer_address<br/>├─ gross_annual_income<br/>├─ gross_monthly_income<br/>└─ is_self_employed<br/><br/>⚠️ Only from W-2 forms"]
        
        INCOME_SOURCES["income_sources<br/>├─ case_id (FK)<br/>├─ person_type<br/>├─ income_type<br/>├─ amount<br/>└─ frequency<br/><br/>⚠️ One row per income document"]
        
        LOGIQS_RAW["logiqs_raw_data<br/>├─ case_id (FK)<br/>├─ b3, b4, b5, b6, b7 (employment TP)<br/>├─ c3, c4, c5, c6, c7 (employment spouse)<br/>├─ b10-b14, c10-c14 (household)<br/>├─ b18-b29, d20-d29 (assets)<br/>├─ b33-b47 (income)<br/>├─ b50-b90, ak2-ak8 (expenses)<br/>├─ c56-c61, al4-al8 (IRS standards)<br/>├─ employment (JSONB)<br/>├─ household (JSONB)<br/>├─ assets (JSONB)<br/>├─ income (JSONB)<br/>├─ expenses (JSONB)<br/>├─ irs_standards (JSONB)<br/>└─ raw_response (JSONB)"]
        
        LOGIQS_GRIDS["Grid Tables:<br/>├─ logiqs_raw_data_vehicles<br/>├─ logiqs_raw_data_real_property<br/>├─ logiqs_raw_data_bank_accounts<br/>└─ logiqs_raw_data_other_expenses"]
        
        CSED_EVENTS["csed_tolling_events<br/>├─ tax_year_id (FK)<br/>├─ tolling_type<br/>├─ start_code<br/>├─ start_date<br/>└─ additional_toll_days"]
    end
    
    subgraph "Normalized Schema V2 - PARTIALLY POPULATED ⚠️"
        EMP_V2["employment_information<br/>✅ Migration function exists<br/>✅ Migrates from logiqs_raw_data<br/>⚠️ NOT auto-called"]
        HOUSEHOLD_V2["household_information<br/>✅ Migration function exists<br/>✅ Migrates from logiqs_raw_data<br/>⚠️ NOT auto-called"]
        FINANCIAL_V2["financial_accounts<br/>❌ NOT in migration function<br/>⚠️ Missing from migrate_logiqs_raw_data_to_v2()"]
        PROPERTY_V2["real_property_v2<br/>❌ NOT in migration function<br/>⚠️ Missing from migrate_logiqs_raw_data_to_v2()"]
        VEHICLES_V2["vehicles_v2<br/>❌ NOT in migration function<br/>⚠️ Missing from migrate_logiqs_raw_data_to_v2()"]
        EXPENSES_V2["monthly_expenses<br/>⚠️ PARTIAL - only 'food' category<br/>⚠️ Comment says 'Continue for other...'"]
        INCOME_V2["income_sources<br/>❌ NOT in migration function<br/>⚠️ Missing from migrate_logiqs_raw_data_to_v2()"]
        IRS_V2["irs_standards<br/>❌ NOT in migration function<br/>⚠️ Missing from migrate_logiqs_raw_data_to_v2()"]
    end
    
    subgraph "Migration Function (EXISTS but NOT CALLED)"
        MIGRATE_FUNC["migrate_logiqs_raw_data_to_v2()<br/>Location: phase2_improvements.sql:438<br/>✅ Migrates employment_information<br/>✅ Migrates household_information<br/>⚠️ PARTIAL: Only 'food' expense<br/>❌ Missing: financial_accounts<br/>❌ Missing: real_property_v2<br/>❌ Missing: vehicles_v2<br/>❌ Missing: income_sources<br/>❌ Missing: irs_standards<br/>⚠️ NOT called from save_logiqs_raw_data()"]
    end
    
    subgraph "Processing Functions (processing.py)"
        WI_TO_TI["process_wi_to_ti_transfer()<br/>Lines 23-192<br/>Creates tax_projections"]
    end
    
    subgraph "Tax Projections Table"
        TAX_PROJECTIONS["tax_projections<br/>├─ case_id (FK)<br/>├─ tax_period<br/>├─ tp_income<br/>├─ tp_withholding<br/>├─ spouse_income<br/>├─ spouse_withholding<br/>├─ combined_income<br/>└─ combined_withholding<br/><br/>⚠️ Populated by process_wi_to_ti_transfer()"]
    end
    
    %% Actual workflow from code
    AT_API -->|"Returns AT data"| AT_FIELDS
    AT_FIELDS -->|"save_at_data()"| SAVE_AT
    SAVE_AT -->|"Creates/updates"| TAX_YEARS
    SAVE_AT -->|"Inserts transactions"| ACCOUNT_ACTIVITY
    SAVE_AT -->|"Creates CSED events"| CSED_EVENTS
    
    WI_API -->|"Returns WI data"| WI_FIELDS
    WI_FIELDS -->|"save_wi_data()"| SAVE_WI
    SAVE_WI -->|"Creates/updates"| TAX_YEARS
    SAVE_WI -->|"Inserts forms"| INCOME_DOCS
    SAVE_WI -->|"If W-2 form"| EMPLOYMENT
    SAVE_WI -->|"All income forms"| INCOME_SOURCES
    
    LOGIQS_API -->|"Returns interview data"| LOGIQS_FIELDS
    LOGIQS_FIELDS -->|"save_logiqs_raw_data()"| SAVE_LOGIQS
    SAVE_LOGIQS -->|"Upserts cell refs"| LOGIQS_RAW
    SAVE_LOGIQS -->|"Inserts grid data"| LOGIQS_GRIDS
    
    %% WI to TI transfer (from processing.py)
    INCOME_DOCS -->|"process_wi_to_ti_transfer()"| WI_TO_TI
    TAX_YEARS -->|"Lookup by year"| WI_TO_TI
    WI_TO_TI -->|"Calculates & upserts"| TAX_PROJECTIONS
    
    %% Migration function exists but not called
    LOGIQS_RAW -->|"migrate_logiqs_raw_data_to_v2()<br/>EXISTS but NOT CALLED"| MIGRATE_FUNC
    MIGRATE_FUNC -->|"✅ Migrates"| EMP_V2
    MIGRATE_FUNC -->|"✅ Migrates"| HOUSEHOLD_V2
    MIGRATE_FUNC -.->|"❌ NOT IMPLEMENTED"| FINANCIAL_V2
    MIGRATE_FUNC -.->|"❌ NOT IMPLEMENTED"| PROPERTY_V2
    MIGRATE_FUNC -.->|"❌ NOT IMPLEMENTED"| VEHICLES_V2
    MIGRATE_FUNC -.->|"⚠️ PARTIAL - only 'food'"| EXPENSES_V2
    MIGRATE_FUNC -.->|"❌ NOT IMPLEMENTED"| INCOME_V2
    MIGRATE_FUNC -.->|"❌ NOT IMPLEMENTED"| IRS_V2
    
    %% Missing integration
    SAVE_LOGIQS -.->|"⚠️ SHOULD CALL<br/>migrate_logiqs_raw_data_to_v2()<br/>after saving logiqs_raw_data"| MIGRATE_FUNC
    
    %% Styling
    classDef apiCall fill:#e1f5ff,stroke:#01579b,stroke-width:2px
    classDef response fill:#fff3e0,stroke:#e65100,stroke-width:2px
    classDef function fill:#f3e5f5,stroke:#4a148c,stroke-width:2px
    classDef database fill:#e8f5e9,stroke:#1b5e20,stroke-width:2px
    classDef missing fill:#ffebee,stroke:#c62828,stroke-width:2px,stroke-dasharray: 5 5
    classDef partial fill:#fff3e0,stroke:#e65100,stroke-width:2px
    
    class AT_API,WI_API,LOGIQS_API apiCall
    class AT_FIELDS,WI_FIELDS,LOGIQS_FIELDS response
    class SAVE_AT,SAVE_WI,SAVE_LOGIQS,WI_TO_TI function
    class TAX_YEARS,ACCOUNT_ACTIVITY,INCOME_DOCS,EMPLOYMENT,INCOME_SOURCES,LOGIQS_RAW,LOGIQS_GRIDS,CSED_EVENTS,TAX_PROJECTIONS database
    class EMP_V2,HOUSEHOLD_V2,EXPENSES_V2,MIGRATE_FUNC partial
    class FINANCIAL_V2,PROPERTY_V2,VEHICLES_V2,INCOME_V2,IRS_V2 missing
```

## Complete Field Mapping (From Actual Code)

### Raw AT → Database Tables

#### `tax_years` table (from `save_at_data()` lines 173-194)

| Raw AT Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `record.tax_year` or `record.year` or `record.taxYear` | Line 159-163 | `year` | Parsed via `_parse_year()` |
| `record.filing_status` or `record.FilingStatus` | Line 167 | `filing_status` | Set in defaults |
| `record.adjusted_gross_income` or `record.adjustedGrossIncome` | Line 175-177 | `calculated_agi` | Converted via `_to_decimal()` |
| `record.tax_per_return` or `record.TaxPerReturn` | Line 178-182 | `calculated_tax_liability` | Converted via `_to_decimal()` |
| `record.account_balance` or `record.accountBalance` | Line 183-185 | `calculated_account_balance` | Converted via `_to_decimal()` |
| `record.return_filed` or `record.returnFiled` | Line 186-187 | `return_filed` | Boolean flag |
| `record.return_filed_date` or `record.returnFiledDate` | Line 188-190 | `return_filed_date` | Parsed via `_parse_date()` |
| Transaction code 150 (starts_csed) | Line 274-277 | `return_filed` = True, `return_filed_date` | Set when CSED starts |

#### `account_activity` table (from `save_at_data()` lines 202-251)

| Raw AT Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `txn.code` or `txn.Code` or `txn.transaction_code` | Line 203-208 | `irs_transaction_code` | Required field |
| `txn.date` or `txn.Date` or `txn.activity_date` | Line 209-211 | `activity_date` | Required field, parsed via `_parse_date()` |
| `txn.explanation` or `txn.Explanation` or `txn.description` or `rule.meaning` | Line 225-228 | `explanation` | Falls back to rule meaning |
| `txn.amount` or `txn.Amount` or `txn.data` | Line 216-218 | `amount` | Converted via `_to_decimal()` |
| `rule.transaction_type` | Line 230 | `calculated_transaction_type` | From `at_transaction_rules` lookup |
| `rule.affects_balance` | Line 231 | `affects_balance` | From `at_transaction_rules` lookup |
| `rule.affects_csed` | Line 232 | `affects_csed` | From `at_transaction_rules` lookup |
| `rule.indicates_collection_action` | Line 233 | `indicates_collection_action` | From `at_transaction_rules` lookup |

#### `csed_tolling_events` table (from `save_at_data()` lines 253-272)

| Raw AT Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `rule.starts_csed` | Line 254 | `tolling_type` = "assessment" | If true |
| `rule.csed_toll_days` | Line 255 | `additional_toll_days`, `total_toll_days` | If > 0 |
| `txn.code` | Line 260 | `start_code` | Transaction code that triggers CSED |
| `txn.date` | Line 261 | `start_date` | Date of CSED event |

---

### Raw WI → Database Tables

#### `tax_years` table (from `save_wi_data()` lines 317-323)

| Raw WI Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `form.Year` or `form.year` or `form.tax_year` | Line 317-319 | `year` | Parsed via `_parse_year()` |
| `form.FilingStatus` | Line 320 | `filing_status` | Defaults to "Single" |

#### `income_documents` table (from `save_wi_data()` lines 348-377)

| Raw WI Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `form.Form` or `form.form` or `form.form_type` | Line 325 | `document_type` | Required field |
| `form.Income` or `form.income` or `form.gross_income` | Line 339-341 | `gross_amount` | Converted via `_to_decimal()` |
| `form.Withholding` or `form.withholding` or `form.federal_withholding` | Line 342-346 | `federal_withholding` | Converted via `_to_decimal()` |
| `rule.category` or `form.Category` | Line 328-329 | `calculated_category` | From `wi_type_rules` lookup |
| `rule.is_self_employment` | Line 330 | `is_self_employment` | From `wi_type_rules` lookup |
| `rule.include_in_projection` | Line 355 | `include_in_projection` | From `wi_type_rules` lookup, defaults True |
| `issuer.id` or `issuer.ID` | Line 356 | `issuer_id` | From nested Issuer object |
| `issuer.name` or `issuer.Name` | Line 357 | `issuer_name` | From nested Issuer object |
| `issuer.address` or `issuer.Address` | Line 358 | `issuer_address` | From nested Issuer object |
| `recipient.id` or `recipient.ID` | Line 359 | `recipient_id` | From nested Recipient object |
| `recipient.name` or `recipient.Name` | Line 360 | `recipient_name` | From nested Recipient object |
| `recipient.address` or `recipient.Address` | Line 361 | `recipient_address` | From nested Recipient object |
| `form` (entire object) | Line 362 | `fields` (JSONB) | Full form stored as JSONB |
| `gross_amount + withholding` | Line 364-365 | `combined_income` | Calculated sum |

#### `employment_information` table (from `save_wi_data()` lines 381-390, `_upsert_employment_information()` lines 456-502)

| Raw WI Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `_detect_person_type(recipient, form)` | Line 379 | `person_type` | "taxpayer" or "spouse" |
| `issuer.name` or `issuer.Name` or `issuer.company` | Line 467-472 | `employer_name` | Only if W-2 form |
| `issuer.address` or `issuer.Address` | Line 481 | `employer_address` | Only if W-2 form |
| `gross_amount` | Line 476 | `gross_annual_income` | Only if W-2 form |
| `gross_annual / 12` | Line 477 | `gross_monthly_income` | Calculated |
| `is_self_employment` | Line 484 | `is_self_employed` | From rule lookup |

#### `income_sources` table (from `save_wi_data()` lines 392-400, `_insert_income_source()` lines 520-547)

| Raw WI Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| `_detect_person_type(recipient, form)` | Line 523 | `person_type` | "taxpayer" or "spouse" |
| `_income_type_from_form(form_type)` | Line 537 | `income_type` | Maps form to type (wages, self_employment, etc.) |
| `gross_amount` | Line 538 | `amount` | Annual amount |
| (hardcoded) | Line 539 | `frequency` | Always "annual" |
| `rule.category` | Line 540 | `description` | From `wi_type_rules` lookup |

#### `unfiled_return_classification` table (from `save_wi_data()` lines 402-413)

| Raw WI Field | Code Reference | Database Column | Notes |
|-------------|----------------|-----------------|-------|
| (hardcoded) | Line 408 | `classification` | "Tax Prep 1099" |
| (hardcoded) | Line 409 | `has_1099_keywords` | True |
| Only if `form_type.startswith("1099")` | Line 402 | N/A | Trigger condition |

---

### Logiqs Interview Data → Database Tables

#### `logiqs_raw_data` table (from `save_logiqs_raw_data()` lines 758-927)

**Employment Section (Taxpayer - Column B):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `employment.clientEmployer` | Line 785 | `b3` | B3 |
| `employment.clientStartWorkingDate` | Line 786 | `b4` | B4 |
| `employment.clientGrossIncome` | Line 787 | `b5` | B5 |
| `employment.clientNetIncome` | Line 788 | `b6` | B6 |
| `employment.clientFrequentlyPaid` | Line 789 | `b7` | B7 |

**Employment Section (Spouse - Column C):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `employment.spouseEmployer` | Line 792 | `c3` | C3 |
| `employment.spouseStartWorkingDate` | Line 793 | `c4` | C4 |
| `employment.spouseGrossIncome` | Line 794 | `c5` | C5 |
| `employment.spouseNetIncome` | Line 795 | `c6` | C6 |
| `employment.spouseFrequentlyPaid` | Line 796 | `c7` | C7 |

**Household Section (Taxpayer - Column B):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `employment.clientHouseMembers` | Line 799 | `b10` | B10 |
| `employment.clientNextTaxReturn` | Line 800 | `b11` | B11 |
| `employment.clientSpouseClaim` | Line 801 | `b12` | B12 |
| `employment.clientLengthofresidency` | Line 802 | `b13` | B13 |
| `employment.clientOccupancyStatus` | Line 803 | `b14` | B14 |

**Household Section (Spouse - Column C):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `employment.spouseHouseMembers` | Line 806 | `c10` | C10 |
| `employment.spouseNextTaxReturn` | Line 807 | `c11` | C11 |
| `employment.spouseSpouseClaim` | Line 808 | `c12` | C12 |
| `employment.spouseLengthofresidency` | Line 809 | `c13` | C13 |
| `employment.spouseOccupancyStatus` | Line 810 | `c14` | C14 |

**Assets Section (Column B - Market Values):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `assets.bankAccounts.accountsData` (sum) | Line 813 | `b18` | B18 |
| `assets.cashOnHand` | Line 814 | `b19` | B19 |
| `assets.investments.investmentMarketValue` | Line 815 | `b20` | B20 |
| `assets.lifeInsurance.insuranceMarketValue` | Line 816 | `b21` | B21 |
| `assets.retirement.retirementMarketValue` | Line 817 | `b22` | B22 |
| `assets.realProperty.realEstateMarketValue` | Line 818 | `b23` | B23 |
| `assets.vehicles.vehicle1MarketValue` | Line 819 | `b24` | B24 |
| `assets.vehicles.vehicle2MarketValue` | Line 820 | `b25` | B25 |
| `assets.vehicles.vehicle3MarketValue` | Line 821 | `b26` | B26 |
| `assets.vehicles.vehicle4MarketValue` | Line 822 | `b27` | B27 |
| `assets.personalEffects.personalEffectsMarketValue` | Line 823 | `b28` | B28 |
| `assets.otherAssets.otherAssetsMarketValue` | Line 824 | `b29` | B29 |

**Assets Section (Column D - Loans):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `assets.investments.investmentLoan` | Line 827 | `d20` | D20 |
| `assets.lifeInsurance.insuranceLoan` | Line 828 | `d21` | D21 |
| `assets.retirement.retirementLoan` | Line 829 | `d22` | D22 |
| `assets.realProperty.realEstateLoan` | Line 830 | `d23` | D23 |
| `assets.vehicles.vehicle1Loan` | Line 831 | `d24` | D24 |
| `assets.vehicles.vehicle2Loan` | Line 832 | `d25` | D25 |
| `assets.vehicles.vehicle3Loan` | Line 833 | `d26` | D26 |
| `assets.vehicles.vehicle4Loan` | Line 834 | `d27` | D27 |
| `assets.personalEffects.personalEffectsLoan` | Line 835 | `d28` | D28 |
| `assets.otherAssets.otherAssetsLoan` | Line 836 | `d29` | D29 |

**Income Section (Column B):**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `income.taxpayerIncome.wages` | Line 839 | `b33` | B33 |
| `income.taxpayerIncome.socialSecurity` | Line 840 | `b34` | B34 |
| `income.taxpayerIncome.pension` | Line 841 | `b35` | B35 |
| `income.spouseIncome.wages` | Line 844 | `b36` | B36 |
| `income.spouseIncome.socialSecurity` | Line 845 | `b37` | B37 |
| `income.spouseIncome.pension` | Line 846 | `b38` | B38 |
| `income.otherIncome.dividendsInterest` | Line 849 | `b39` | B39 |
| `income.otherIncome.rentalGross` | Line 850 | `b40` | B40 |
| `income.otherIncome.rentalExpenses` | Line 851 | `b41` | B41 |
| `income.otherIncome.distributions` | Line 852 | `b42` | B42 |
| `income.otherIncome.alimony` | Line 853 | `b43` | B43 |
| `income.otherIncome.childSupport` | Line 854 | `b44` | B44 |
| `income.otherIncome.other` | Line 855 | `b45` | B45 |
| `raw_data.IncomeAdditional1` | Line 856 | `b46` | B46 |
| `raw_data.IncomeAdditional2` | Line 857 | `b47` | B47 |

**Expenses Section:**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `expenses.familySize.under65` | Line 860 | `b50` | B50 |
| `expenses.familySize.over65` | Line 861 | `b51` | B51 |
| `expenses.location.state` | Line 862 | `b52` | B52 |
| `expenses.location.county` | Line 863 | `b53` | B53 |
| `expenses.foodClothingMisc.food` | Line 866 | `b56` | B56 |
| `expenses.foodClothingMisc.housekeeping` | Line 867 | `b57` | B57 |
| `expenses.foodClothingMisc.apparel` | Line 868 | `b58` | B58 |
| `expenses.foodClothingMisc.personalCare` | Line 869 | `b59` | B59 |
| `expenses.foodClothingMisc.misc` | Line 870 | `b60` | B60 |
| `expenses.housing.mortgageLien1` | Line 873 | `b64` | B64 |
| `expenses.housing.mortgageLien2` | Line 874 | `b65` | B65 |
| `expenses.housing.rent` | Line 875 | `b66` | B66 |
| `expenses.housing.insurance` | Line 876 | `b67` | B67 |
| `expenses.housing.propertyTax` | Line 877 | `b68` | B68 |
| `expenses.housing.utilities.gas` | Line 878 | `b69` | B69 |
| `expenses.housing.utilities.electricity` | Line 879 | `b70` | B70 |
| `expenses.housing.utilities.water` | Line 880 | `b71` | B71 |
| `expenses.housing.utilities.sewer` | Line 881 | `b72` | B72 |
| `expenses.housing.utilities.cable` | Line 882 | `b73` | B73 |
| `expenses.housing.utilities.trash` | Line 883 | `b74` | B74 |
| `expenses.housing.utilities.phone` | Line 884 | `b75` | B75 |
| `expenses.healthcare.healthInsurance` | Line 887 | `b79` | B79 |
| `expenses.healthcare.prescriptions` | Line 888 | `b80` | B80 |
| `expenses.healthcare.copays` | Line 889 | `b81` | B81 |
| `expenses.taxes` | Line 892 | `b84` | B84 |
| `raw_data.ExpenseCourtPayments` | Line 895 | `b87` | B87 |
| `raw_data.ExpenseChildCare` | Line 896 | `b88` | B88 |
| `raw_data.ExpenseWholeLifeInsurance` | Line 897 | `b89` | B89 |
| `raw_data.ExpenseTermLifeInsurance` | Line 898 | `b90` | B90 |
| `expenses.transportation.vehicleCount` | Line 901 | `ak2` | AK2 |
| `expenses.transportation.publicTransportation` | Line 902 | `ak4` | AK4 |
| `raw_data.ExpenseAutoTotal` | Line 903 | `ak5` | AK5 |
| `expenses.transportation.autoInsurance` | Line 904 | `ak6` | AK6 |
| `expenses.transportation.autoPayment1` | Line 905 | `ak7` | AK7 |
| `expenses.transportation.autoPayment2` | Line 906 | `ak8` | AK8 |

**IRS Standards Section:**
| Interview Field | Code Reference | Database Column | Excel Cell |
|----------------|----------------|-----------------|------------|
| `Result.Food` | Line 909 | `c56` | C56 |
| `Result.Housekeeping` | Line 910 | `c57` | C57 |
| `Result.Apparel` | Line 911 | `c58` | C58 |
| `Result.PersonalCare` | Line 912 | `c59` | C59 |
| `Result.Misc` | Line 913 | `c60` | C60 |
| `Result.FoodClothingMiscTotal` | Line 914 | `c61_irs` | C61 |
| `Result.HealthOutOfPocket` | Line 917 | `c80` | C80 |
| `Result.PublicTrans` | Line 920 | `al4` | AL4 |
| `employment.clientEmployer` | Line 915 | `c61` | C61 (formula reference) |
| `employment.spouseEmployer` | Line 916 | `c76` | C76 (formula reference) |

**JSONB Sections (stored as-is):**
| Interview Field | Code Reference | Database Column |
|----------------|----------------|-----------------|
| `employment` (entire object) | Line 762 | `employment` (JSONB) |
| `household` (constructed object) | Line 763-778 | `household` (JSONB) |
| `assets` (entire object) | Line 779 | `assets` (JSONB) |
| `income` (entire object) | Line 780 | `income` (JSONB) |
| `expenses` (entire object) | Line 781 | `expenses` (JSONB) |
| `Result` (IRS standards) | Line 782 | `irs_standards` (JSONB) |
| `interview_data` (entire response) | Line 926 | `raw_response` (JSONB) |

#### Grid Tables (from `save_logiqs_raw_data()` lines 952-1023)

**`logiqs_raw_data_vehicles`** (from `assets.vehicles.vehiclesGrid[]`):
| Interview Field | Code Reference | Database Column |
|----------------|----------------|-----------------|
| `vehicle.year` | Line 963 | `year` |
| `vehicle.make` | Line 964 | `make` |
| `vehicle.model` | Line 965 | `model` |
| `vehicle.currentValue` | Line 966 | `current_value` |
| `vehicle.mileage` | Line 967 | `mileage` |
| `vehicle.monthlyPayment` | Line 968 | `monthly_payment` |
| `vehicle.loanBalance` | Line 969 | `loan_balance` |
| `vehicle.finalPaymentDate` | Line 970 | `final_payment_date` |

**`logiqs_raw_data_real_property`** (from `assets.realProperty.propertyGrid[]`):
| Interview Field | Code Reference | Database Column |
|----------------|----------------|-----------------|
| `property.propertyAddress` | Line 984 | `property_address` |
| `property.currentValue` | Line 985 | `current_value` |
| `property.purchasedDate` | Line 986 | `purchased_date` |
| `property.purchasedPrice` | Line 987 | `purchased_price` |
| `property.monthlyPayment` | Line 988 | `monthly_payment` |
| `property.loanBalance` | Line 989 | `loan_balance` |
| `property.finalPaymentDate` | Line 990 | `final_payment_date` |

**`logiqs_raw_data_bank_accounts`** (from `assets.bankAccounts.accountsGrid[]`):
| Interview Field | Code Reference | Database Column |
|----------------|----------------|-----------------|
| `account.type` | Line 1004 | `type` |
| `account.fullName` | Line 1005 | `full_name` |
| `account.balance` | Line 1006 | `balance` |

**`logiqs_raw_data_other_expenses`** (from `expenses.otherExpenses[]`):
| Interview Field | Code Reference | Database Column |
|----------------|----------------|-----------------|
| `expense.name` | Line 1020 | `name` |
| `expense.amount` | Line 1021 | `amount` |

---

### Tax Projections (from `process_wi_to_ti_transfer()` lines 23-192)

#### `tax_projections` table

| Source | Code Reference | Database Column | Notes |
|--------|----------------|-----------------|-------|
| `tax_years.year` | Line 97 | `tax_period` | Lookup key |
| Sum of `income_documents.gross_amount` where `person_type='taxpayer'` | Line 113-142 | `tp_income` | Calculated from income_documents |
| Sum of `income_documents.federal_withholding` where `person_type='taxpayer'` | Line 114-142 | `tp_withholding` | Calculated from income_documents |
| Sum of `income_documents.gross_amount` where `person_type='spouse'` | Line 115-142 | `spouse_income` | Calculated from income_documents |
| Sum of `income_documents.federal_withholding` where `person_type='spouse'` | Line 116-142 | `spouse_withholding` | Calculated from income_documents |
| `tp_income + spouse_income` | Line 146 | `combined_income` | Calculated sum |
| `tp_withholding + spouse_withholding` | Line 147 | `combined_withholding` | Calculated sum |

---

## Summary: Unique Field Counts

- **Raw AT Response**: 8 unique fields per record + transactions array (4 fields each)
- **Raw WI Response**: 12 unique fields per form (Year, Form, Category, Issuer{3}, Recipient{3}, Fields, Income, Withholding)
- **Logiqs Interview Response**: 100+ unique fields across employment, assets, income, expenses, IRS standards
- **Database Tables Populated**:
  - `tax_years`: 7 fields from AT/WI
  - `account_activity`: 8 fields from AT transactions
  - `income_documents`: 13 fields from WI forms
  - `employment_information`: 6 fields from W-2 forms only
  - `income_sources`: 4 fields from all income forms
  - `logiqs_raw_data`: 100+ cell reference fields + 6 JSONB sections
  - `logiqs_raw_data_vehicles`: 8 fields per vehicle
  - `logiqs_raw_data_real_property`: 7 fields per property
  - `logiqs_raw_data_bank_accounts`: 3 fields per account
  - `logiqs_raw_data_other_expenses`: 2 fields per expense
  - `tax_projections`: 7 fields calculated from income_documents
  - `csed_tolling_events`: 5 fields from AT transaction rules

---

## Migration Status Summary

### ✅ What EXISTS:

1. **Migration Function**: `migrate_logiqs_raw_data_to_v2(p_case_id UUID)` 
   - **Location**: `supabase/migrations/20250127000015_phase2_improvements.sql:438-616`
   - **Status**: EXISTS in database but NOT automatically called
   - **What it migrates**:
     - ✅ `employment_information` (taxpayer and spouse) - Lines 455-533
     - ✅ `household_information` - Lines 535-580
     - ⚠️ `monthly_expenses` - PARTIAL (only 'food' category, line 582-605, comment says "Continue for other expense categories...")

2. **Validation Function**: `validate_migration(p_case_id UUID)`
   - **Location**: `supabase/migrations/20250127000015_phase2_improvements.sql:619-662`
   - **Status**: EXISTS, compares old vs new schema values

### ❌ What's MISSING:

1. **Migration function is incomplete** - Missing migrations for:
   - ❌ `financial_accounts` (from logiqs_raw_data_bank_accounts grid)
   - ❌ `real_property_v2` (from logiqs_raw_data_real_property grid)
   - ❌ `vehicles_v2` (from logiqs_raw_data_vehicles grid)
   - ❌ `income_sources` (from logiqs_raw_data income fields B33-B47)
   - ❌ `irs_standards` (from logiqs_raw_data IRS standards C56-C61, AL4-AL8, C80)
   - ⚠️ `monthly_expenses` - Only 'food' category implemented, missing all other expense categories (B56-B90, AK2-AK8)

2. **Migration function is NOT integrated** - Missing:
   - ❌ No call to `migrate_logiqs_raw_data_to_v2()` in `save_logiqs_raw_data()` function (backend/app/services/data_saver.py:681-1033)
   - ❌ No automatic trigger after Logiqs data is saved
   - ❌ No API endpoint to trigger migration manually

### 📋 What Needs to Be Done:

1. **Complete the migration function** - Add migrations for:
   - `financial_accounts` from `logiqs_raw_data_bank_accounts` grid
   - `real_property_v2` from `logiqs_raw_data_real_property` grid  
   - `vehicles_v2` from `logiqs_raw_data_vehicles` grid
   - `income_sources` from logiqs_raw_data income fields (B33-B47)
   - `irs_standards` from logiqs_raw_data IRS standards (C56-C61, AL4-AL8, C80)
   - Complete `monthly_expenses` for all categories (B56-B90, AK2-AK8)

2. **Integrate migration into workflow** - Add to `save_logiqs_raw_data()`:
   ```python
   # After saving logiqs_raw_data, call migration
   supabase.rpc('migrate_logiqs_raw_data_to_v2', {'p_case_id': case_uuid}).execute()
   ```

3. **Test migration** - Use `validate_migration()` function to verify data accuracy

