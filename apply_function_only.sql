-- Apply just the analyze_case_complete function
-- This fixes the missing function issue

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
            AND (irs_transaction_code IN ('668', '669', '670', '971', '972', '973') OR COALESCE(is_levy, FALSE) = TRUE)
          ),
          'has_garnishment', EXISTS(
            SELECT 1 FROM account_activity 
            WHERE tax_year_id = ty.id 
            AND (irs_transaction_code IN ('668', '669', '670') OR COALESCE(is_garnishment, FALSE) = TRUE)
          ),
          'has_aur', EXISTS(
            SELECT 1 FROM account_activity 
            WHERE tax_year_id = ty.id 
            AND (COALESCE(is_aur, FALSE) = TRUE OR irs_transaction_code LIKE '%AUR%')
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
        AND (irs_transaction_code IN ('668', '669', '670', '971', '972', '973') OR COALESCE(is_levy, FALSE) = TRUE)
      )
    )
  );

  RETURN result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION analyze_case_complete IS 'Returns complete case analysis including tax years, projections, and resolution options in one call';

