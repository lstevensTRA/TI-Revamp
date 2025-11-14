-- Migration: Add integrated analysis fields and resolution calculations
-- This supports the smart dashboard approach, not just Excel copy

-- ============================================================================
-- === ADD LEVY AND AUR TRACKING TO ACCOUNT ACTIVITY ========================
-- ============================================================================

-- Add computed columns for levy detection
ALTER TABLE account_activity ADD COLUMN IF NOT EXISTS is_levy BOOLEAN DEFAULT FALSE;
ALTER TABLE account_activity ADD COLUMN IF NOT EXISTS is_garnishment BOOLEAN DEFAULT FALSE;
ALTER TABLE account_activity ADD COLUMN IF NOT EXISTS is_aur BOOLEAN DEFAULT FALSE;

-- Update existing records
UPDATE account_activity 
SET is_levy = COALESCE((irs_transaction_code IN ('668', '669', '670', '971', '972', '973')), FALSE),
    is_garnishment = COALESCE((irs_transaction_code IN ('668', '669', '670')), FALSE),
    is_aur = COALESCE((irs_transaction_code LIKE '%AUR%' OR explanation ILIKE '%AUR%'), FALSE)
WHERE is_levy IS NULL OR is_garnishment IS NULL OR is_aur IS NULL;

-- ============================================================================
-- === ADD MISSING TI SHEET FIELDS TO TAX_YEARS ==============================
-- ============================================================================

ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS reason TEXT;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS status TEXT;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS levy_status TEXT;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS lien_filed BOOLEAN DEFAULT FALSE;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS projected_balance DECIMAL(15, 2) DEFAULT 0;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS exam_aur_analysis BOOLEAN DEFAULT FALSE;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS aur_projected DECIMAL(15, 2) DEFAULT 0;
ALTER TABLE tax_years ADD COLUMN IF NOT EXISTS notes TEXT;

-- ============================================================================
-- === ADD CASE-LEVEL METADATA ================================================
-- ============================================================================

ALTER TABLE cases ADD COLUMN IF NOT EXISTS opening_investigator TEXT;
ALTER TABLE cases ADD COLUMN IF NOT EXISTS ti_completed_date DATE;
ALTER TABLE cases ADD COLUMN IF NOT EXISTS resolution_plan_completed_by TEXT;
ALTER TABLE cases ADD COLUMN IF NOT EXISTS resolution_plan_completed_date DATE;
ALTER TABLE cases ADD COLUMN IF NOT EXISTS settlement_officer TEXT;
ALTER TABLE cases ADD COLUMN IF NOT EXISTS tra_code TEXT;

-- ============================================================================
-- === RESOLUTION CALCULATIONS TABLE =========================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS resolution_calculations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
    
    -- Inputs (editable)
    monthly_income DECIMAL(15, 2) NOT NULL,
    monthly_expenses DECIMAL(15, 2) NOT NULL,
    asset_equity DECIMAL(15, 2) DEFAULT 0,
    
    -- IA (Installment Agreement) calculation
    ia_monthly_payment DECIMAL(15, 2),
    ia_term_months INTEGER,
    ia_qualifies BOOLEAN DEFAULT FALSE,
    ia_total_cost DECIMAL(15, 2),
    
    -- OIC (Offer in Compromise) calculation
    oic_rcp DECIMAL(15, 2), -- Reasonable Collection Potential
    oic_offer_amount DECIMAL(15, 2),
    oic_savings DECIMAL(15, 2),
    oic_qualifies BOOLEAN DEFAULT FALSE,
    
    -- CNC (Currently Not Collectible) calculation
    cnc_monthly_disposable DECIMAL(15, 2),
    cnc_qualifies BOOLEAN DEFAULT FALSE,
    cnc_revisit_date DATE,
    
    -- Recommendation
    recommended_option TEXT, -- 'IA', 'OIC', 'CNC', or null
    recommendation_reason TEXT,
    
    -- Metadata
    calculated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id)
);

CREATE INDEX IF NOT EXISTS idx_resolution_calculations_case_id ON resolution_calculations(case_id);

-- ============================================================================
-- === COMPLETE CASE ANALYSIS FUNCTION ========================================
-- ============================================================================

CREATE OR REPLACE FUNCTION analyze_case_complete(p_case_id UUID)
RETURNS JSON AS $$
DECLARE
  result JSON;
  case_uuid UUID;
BEGIN
  -- Get case UUID if case_id is a case_number
  SELECT id INTO case_uuid FROM cases WHERE id = p_case_id OR case_number = p_case_id::TEXT;
  
  IF case_uuid IS NULL THEN
    RETURN json_build_object('error', 'Case not found');
  END IF;

  result = json_build_object(
    'case_id', case_uuid,
    'taxYears', (
      SELECT json_agg(
        json_build_object(
          'year', ty.year,
          'return_filed', ty.return_filed,
          'filing_status', ty.filing_status,
          'balance', ty.calculated_account_balance,
          'tax_liability', ty.calculated_tax_liability,
          'agi', ty.calculated_agi,
          'csed_date', ty.base_csed_date,
          'reason', ty.reason,
          'status', ty.status,
          'levy_status', ty.levy_status,
          'lien_filed', ty.lien_filed,
          'projected_balance', ty.projected_balance,
          'exam_aur_analysis', ty.exam_aur_analysis,
          'aur_projected', ty.aur_projected,
          'notes', ty.notes,
          'has_levy', EXISTS(
            SELECT 1 FROM account_activity 
            WHERE tax_year_id = ty.id 
            AND (irs_transaction_code IN ('668', '669', '670', '971', '972', '973') OR is_levy = TRUE)
          ),
          'has_garnishment', EXISTS(
            SELECT 1 FROM account_activity 
            WHERE tax_year_id = ty.id 
            AND (irs_transaction_code IN ('668', '669', '670') OR is_garnishment = TRUE)
          ),
          'has_aur', EXISTS(
            SELECT 1 FROM account_activity 
            WHERE tax_year_id = ty.id 
            AND (is_aur = TRUE OR irs_transaction_code LIKE '%AUR%')
          ),
          'wage_income_summary', (
            SELECT json_agg(
              json_build_object(
                'document_type', document_type,
                'count', COUNT(*),
                'total_income', SUM(gross_amount),
                'total_withholding', SUM(federal_withholding)
              )
            )
            FROM income_documents
            WHERE tax_year_id = ty.id
            GROUP BY document_type
          )
        )
        ORDER BY ty.year DESC
      )
      FROM tax_years ty
      WHERE ty.case_id = case_uuid
    ),
    'total_liability', (
      SELECT COALESCE(SUM(calculated_account_balance), 0)
      FROM tax_years
      WHERE case_id = case_uuid
    ),
    'projections', (
      SELECT json_agg(
        json_build_object(
          'tax_period', tp.tax_period,
          'combined_income', tp.combined_income,
          'projected_tax', tp.projected_tax,
          'projected_refund_or_owed', tp.projected_refund_or_owed
        )
      )
      FROM tax_projections tp
      WHERE tp.case_id = case_uuid
    ),
    'resolution_options', (
      SELECT json_build_object(
        'ia_monthly_payment', rc.ia_monthly_payment,
        'ia_term_months', rc.ia_term_months,
        'ia_qualifies', rc.ia_qualifies,
        'ia_total_cost', rc.ia_total_cost,
        'oic_offer_amount', rc.oic_offer_amount,
        'oic_savings', rc.oic_savings,
        'oic_qualifies', rc.oic_qualifies,
        'cnc_qualifies', rc.cnc_qualifies,
        'recommended_option', rc.recommended_option,
        'recommendation_reason', rc.recommendation_reason
      )
      FROM resolution_calculations rc
      WHERE rc.case_id = case_uuid
      LIMIT 1
    ),
    'issues', (
      SELECT json_agg(
        json_build_object(
          'type', 'LEVY',
          'severity', 'HIGH',
          'year', ty.year,
          'action', 'Release needed before resolution'
        )
      )
      FROM tax_years ty
      WHERE ty.case_id = case_uuid
      AND EXISTS(
        SELECT 1 FROM account_activity 
        WHERE tax_year_id = ty.id 
        AND (irs_transaction_code IN ('668', '669', '670', '971', '972', '973') OR is_levy = TRUE)
      )
    )
  );

  RETURN result;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === TRIGGERS ==============================================================
-- ============================================================================

CREATE TRIGGER update_resolution_calculations_updated_at 
  BEFORE UPDATE ON resolution_calculations
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- === COMMENTS ===============================================================
-- ============================================================================

COMMENT ON TABLE resolution_calculations IS 'Integrated resolution option calculations with live recalculation support';
COMMENT ON FUNCTION analyze_case_complete IS 'Returns complete case analysis including tax years, projections, and resolution options in one call';

