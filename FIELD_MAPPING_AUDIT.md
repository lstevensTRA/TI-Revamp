# Field Mapping Audit: data_saver.py → Supabase Schema

This document verifies that every field being saved in `data_saver.py` exists in the Supabase schema.

## ✅ AT Data (save_at_data) → tax_years table

| Code Field | Schema Column | Status | Notes |
|------------|---------------|--------|-------|
| `case_id` | `case_id` | ✅ | UUID reference |
| `year` | `year` | ✅ | INTEGER |
| `filing_status` | `filing_status` | ✅ | TEXT |
| `return_filed` | `return_filed` | ✅ | BOOLEAN |
| `return_filed_date` | `return_filed_date` | ✅ | DATE |
| `owner` | `owner` | ✅ | TEXT (E/P) - from migration 20250127000006 |
| `source_file` | `source_file` | ✅ | TEXT - from migration 20250127000006 |
| `adjusted_gross_income` → `calculated_agi` | `calculated_agi` | ✅ | DECIMAL(15,2) |
| `taxable_income` | `taxable_income` | ✅ | DECIMAL(15,2) - from migration 20250127000006 |
| `tax_per_return` | `tax_per_return` | ✅ | DECIMAL(15,2) - from migration 20250127000006 |
| `tax_per_return` → `calculated_tax_liability` | `calculated_tax_liability` | ✅ | DECIMAL(15,2) |
| `account_balance` → `calculated_account_balance` | `calculated_account_balance` | ✅ | DECIMAL(15,2) |
| `accrued_interest` | `accrued_interest` | ✅ | DECIMAL(15,2) - from migration 20250127000006 |
| `accrued_penalty` | `accrued_penalty` | ✅ | DECIMAL(15,2) - from migration 20250127000006 |

## ✅ AT Data (save_at_data) → account_activity table

| Code Field | Schema Column | Status | Notes |
|------------|---------------|--------|-------|
| `tax_year_id` | `tax_year_id` | ✅ | UUID reference |
| `date` → `activity_date` | `activity_date` | ✅ | DATE |
| `code` → `irs_transaction_code` | `irs_transaction_code` | ✅ | TEXT |
| `explanation` | `explanation` | ✅ | TEXT |
| `amount` | `amount` | ✅ | DECIMAL(15,2) |

## ✅ WI Data (save_wi_data) → tax_years table

| Code Field | Schema Column | Status | Notes |
|------------|---------------|--------|-------|
| `case_id` | `case_id` | ✅ | UUID reference |
| `year` | `year` | ✅ | INTEGER |
| `FilingStatus` → `filing_status` | `filing_status` | ✅ | TEXT |

## ✅ WI Data (save_wi_data) → income_documents table

| Code Field | Schema Column | Status | Notes |
|------------|---------------|--------|-------|
| `tax_year_id` | `tax_year_id` | ✅ | UUID reference |
| `form_type` → `document_type` | `document_type` | ✅ | TEXT - **FIXED: was using 'form_type'** |
| `category` | `category` | ✅ | TEXT |
| `calculated_category` (derived) | `calculated_category` | ✅ | TEXT |
| `is_self_employment` (derived) | `is_self_employment` | ✅ | BOOLEAN |
| `Income` → `gross_amount` | `gross_amount` | ✅ | DECIMAL(15,2) - **FIXED: was using 'income_amount'** |
| `Withholding` → `federal_withholding` | `federal_withholding` | ✅ | DECIMAL(15,2) - **FIXED: was using 'withholding_amount'** |
| `Issuer.id` → `issuer_id` | `issuer_id` | ✅ | TEXT - from migration 20250127000006 |
| `Issuer.name` → `issuer_name` | `issuer_name` | ✅ | TEXT - from migration 20250127000006 |
| `Issuer.address` → `issuer_address` | `issuer_address` | ✅ | TEXT - from migration 20250127000006 |
| `Recipient.id` → `recipient_id` | `recipient_id` | ✅ | TEXT - from migration 20250127000006 |
| `Recipient.name` → `recipient_name` | `recipient_name` | ✅ | TEXT - from migration 20250127000006 |
| `Recipient.address` → `recipient_address` | `recipient_address` | ✅ | TEXT - from migration 20250127000006 |
| `combined_income` (calculated) | `combined_income` | ✅ | DECIMAL(15,2) - from migration 20250127000006 |

## Summary

**Total Fields Checked:** 30
**✅ All Fields Match:** Yes (after fixes)
**❌ Mismatches Found:** 3 (now fixed)

### Fixes Applied:
1. `form_type` → `document_type` in income_documents
2. `income_amount` → `gross_amount` in income_documents  
3. `withholding_amount` → `federal_withholding` in income_documents

All fields from `data_saver.py` now correctly map to Supabase schema columns.
