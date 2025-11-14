-- Migration: Add missing AT and WI fields from tiparser extraction
-- This ensures all fields from the original data structures are captured

-- ============================================================================
-- === ADD MISSING AT RECORD FIELDS TO TAX_YEARS =============================
-- ============================================================================

-- Add AT record metadata fields
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS owner TEXT CHECK (owner IN ('E', 'P')); -- E-filed or Paper
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS source_file TEXT; -- Source PDF filename
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS taxable_income DECIMAL(15, 2); -- Taxable income from AT
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS tax_per_return DECIMAL(15, 2); -- Tax per return from AT
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS accrued_interest DECIMAL(15, 2) DEFAULT 0; -- Accrued interest
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS accrued_penalty DECIMAL(15, 2) DEFAULT 0; -- Accrued penalty

-- Fix: calculated_tax_liability should be from tax_per_return, not account_balance
-- We'll keep calculated_account_balance for account_balance
-- But tax_per_return is the actual tax liability

COMMENT ON COLUMN tax_years.owner IS 'Return owner: E (E-filed) or P (Paper)';
COMMENT ON COLUMN tax_years.source_file IS 'Source AT PDF filename';
COMMENT ON COLUMN tax_years.taxable_income IS 'Taxable income from AT record';
COMMENT ON COLUMN tax_years.tax_per_return IS 'Tax per return from AT record (actual tax liability)';
COMMENT ON COLUMN tax_years.accrued_interest IS 'Accrued interest from AT record';
COMMENT ON COLUMN tax_years.accrued_penalty IS 'Accrued penalty from AT record';

-- ============================================================================
-- === ADD MISSING WI FORM FIELDS TO INCOME_DOCUMENTS ========================
-- ============================================================================

-- Add explicit issuer/recipient fields for easier querying (in addition to fields JSONB)
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS issuer_id TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS issuer_name TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS issuer_address TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS recipient_id TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS recipient_name TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS recipient_address TEXT;
ALTER TABLE income_documents ADD COLUMN IF NOT EXISTS combined_income DECIMAL(15, 2); -- Combined income from WI form

COMMENT ON COLUMN income_documents.issuer_id IS 'Issuer ID from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.issuer_name IS 'Issuer name from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.issuer_address IS 'Issuer address from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.recipient_id IS 'Recipient ID from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.recipient_name IS 'Recipient name from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.recipient_address IS 'Recipient address from WI form (also in fields JSONB)';
COMMENT ON COLUMN income_documents.combined_income IS 'Combined income from WI form';


