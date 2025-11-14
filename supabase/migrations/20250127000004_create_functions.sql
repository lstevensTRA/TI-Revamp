-- Migration: Create Database Functions
-- Replicates calculation logic from Google Sheets

-- ============================================================================
-- === FUNCTION: Categorize Income Document ==================================
-- ============================================================================

CREATE OR REPLACE FUNCTION categorize_income_document(
    p_document_type TEXT
)
RETURNS TABLE (
    category TEXT,
    is_self_employment BOOLEAN,
    include_in_projection BOOLEAN,
    affects_resolution_options BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        wtr.category::TEXT,
        wtr.is_self_employment,
        wtr.include_in_projection,
        COALESCE(wtr.affects_resolution_options, false)
    FROM wi_type_rules wtr
    WHERE wtr.form_code = p_document_type
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Process IRS Transaction =====================================
-- ============================================================================

CREATE OR REPLACE FUNCTION process_irs_transaction(
    p_code TEXT
)
RETURNS TABLE (
    transaction_type TEXT,
    affects_balance BOOLEAN,
    affects_csed BOOLEAN,
    indicates_collection_action BOOLEAN,
    starts_csed BOOLEAN,
    csed_toll_days INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        atr.transaction_type::TEXT,
        atr.affects_balance,
        atr.affects_csed,
        atr.indicates_collection_action,
        atr.starts_csed,
        atr.csed_toll_days
    FROM at_transaction_rules atr
    WHERE atr.code = p_code
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate Tax Projection ====================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_tax_projection(
    p_case_id UUID,
    p_year INTEGER
)
RETURNS TABLE (
    total_income DECIMAL(15, 2),
    total_withholding DECIMAL(15, 2),
    se_income DECIMAL(15, 2),
    nonse_income DECIMAL(15, 2),
    projected_tax DECIMAL(15, 2),
    projected_refund_or_owed DECIMAL(15, 2),
    estimated_agi DECIMAL(15, 2)
) AS $$
DECLARE
    v_se_income DECIMAL(15, 2) := 0;
    v_nonse_income DECIMAL(15, 2) := 0;
    v_se_withholding DECIMAL(15, 2) := 0;
    v_nonse_withholding DECIMAL(15, 2) := 0;
    v_total_income DECIMAL(15, 2);
    v_total_withholding DECIMAL(15, 2);
    v_estimated_agi DECIMAL(15, 2);
    v_projected_tax DECIMAL(15, 2);
BEGIN
    -- Get tax year ID
    DECLARE
        v_tax_year_id UUID;
    BEGIN
        SELECT id INTO v_tax_year_id
        FROM tax_years
        WHERE case_id = p_case_id AND year = p_year
        LIMIT 1;
        
        IF v_tax_year_id IS NULL THEN
            RAISE EXCEPTION 'Tax year % not found for case %', p_year, p_case_id;
        END IF;
        
        -- Calculate SE and Non-SE income
        SELECT 
            COALESCE(SUM(CASE WHEN calculated_category = 'SE' THEN gross_amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'Non-SE' THEN gross_amount ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'SE' THEN federal_withholding ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN calculated_category = 'Non-SE' THEN federal_withholding ELSE 0 END), 0)
        INTO v_se_income, v_nonse_income, v_se_withholding, v_nonse_withholding
        FROM income_documents
        WHERE tax_year_id = v_tax_year_id;
        
        -- Calculate totals
        v_total_income := v_se_income + v_nonse_income;
        v_total_withholding := v_se_withholding + v_nonse_withholding;
        
        -- Calculate Estimated AGI: Total Income - (SE Income * 0.0765)
        v_estimated_agi := v_total_income - (v_se_income * 0.0765);
        
        -- Projected tax (simplified - would need actual tax brackets)
        -- Note: This is a placeholder. The backend service uses actual tax brackets.
        -- For database function, we'll use a simplified progressive rate calculation
        v_projected_tax := CASE
            WHEN v_estimated_agi <= 11600 THEN v_estimated_agi * 0.10
            WHEN v_estimated_agi <= 47150 THEN 1160 + (v_estimated_agi - 11600) * 0.12
            WHEN v_estimated_agi <= 100525 THEN 5426 + (v_estimated_agi - 47150) * 0.22
            WHEN v_estimated_agi <= 191950 THEN 17196.50 + (v_estimated_agi - 100525) * 0.24
            WHEN v_estimated_agi <= 243725 THEN 39146.50 + (v_estimated_agi - 191950) * 0.32
            WHEN v_estimated_agi <= 609350 THEN 55698.50 + (v_estimated_agi - 243725) * 0.35
            ELSE 195578.25 + (v_estimated_agi - 609350) * 0.37
        END; -- 2024 Single brackets (simplified - backend has full bracket tables)
        
        RETURN QUERY SELECT 
            v_total_income,
            v_total_withholding,
            v_se_income,
            v_nonse_income,
            v_projected_tax,
            v_projected_tax - v_total_withholding,
            v_estimated_agi;
    END;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate CSED ==============================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_csed(
    p_tax_year_id UUID
)
RETURNS DATE AS $$
DECLARE
    v_return_filed_date DATE;
    v_base_csed DATE;
    v_total_toll_days INTEGER := 0;
    v_calculated_csed DATE;
BEGIN
    -- Get return filed date
    SELECT return_filed_date INTO v_return_filed_date
    FROM tax_years
    WHERE id = p_tax_year_id;
    
    IF v_return_filed_date IS NULL THEN
        RETURN NULL; -- CSED is OPEN
    END IF;
    
    -- Base CSED: Return Filed Date + 10 years
    v_base_csed := v_return_filed_date + INTERVAL '10 years';
    
    -- Add tolling days from events
    SELECT COALESCE(SUM(total_toll_days), 0) INTO v_total_toll_days
    FROM csed_tolling_events
    WHERE tax_year_id = p_tax_year_id
      AND is_open = false;
    
    -- Calculate final CSED
    v_calculated_csed := v_base_csed + (v_total_toll_days || ' days')::INTERVAL;
    
    RETURN v_calculated_csed;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === FUNCTION: Calculate WI Summary ========================================
-- ============================================================================

CREATE OR REPLACE FUNCTION calculate_wi_summary(
    p_case_id UUID,
    p_year INTEGER DEFAULT NULL
)
RETURNS TABLE (
    year INTEGER,
    total_forms INTEGER,
    se_income DECIMAL(15, 2),
    se_withholding DECIMAL(15, 2),
    nonse_income DECIMAL(15, 2),
    nonse_withholding DECIMAL(15, 2),
    other_income DECIMAL(15, 2),
    other_withholding DECIMAL(15, 2),
    total_income DECIMAL(15, 2),
    total_withholding DECIMAL(15, 2),
    estimated_agi DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ty.year,
        COUNT(id.id)::INTEGER as total_forms,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.gross_amount ELSE 0 END), 0) as se_income,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.federal_withholding ELSE 0 END), 0) as se_withholding,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'Non-SE' THEN id.gross_amount ELSE 0 END), 0) as nonse_income,
        COALESCE(SUM(CASE WHEN id.calculated_category = 'Non-SE' THEN id.federal_withholding ELSE 0 END), 0) as nonse_withholding,
        COALESCE(SUM(CASE WHEN id.calculated_category NOT IN ('SE', 'Non-SE') THEN id.gross_amount ELSE 0 END), 0) as other_income,
        COALESCE(SUM(CASE WHEN id.calculated_category NOT IN ('SE', 'Non-SE') THEN id.federal_withholding ELSE 0 END), 0) as other_withholding,
        COALESCE(SUM(id.gross_amount), 0) as total_income,
        COALESCE(SUM(id.federal_withholding), 0) as total_withholding,
        COALESCE(SUM(id.gross_amount), 0) - (COALESCE(SUM(CASE WHEN id.calculated_category = 'SE' THEN id.gross_amount ELSE 0 END), 0) * 0.0765) as estimated_agi
    FROM tax_years ty
    LEFT JOIN income_documents id ON id.tax_year_id = ty.id
    WHERE ty.case_id = p_case_id
      AND (p_year IS NULL OR ty.year = p_year)
    GROUP BY ty.year
    ORDER BY ty.year DESC;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === TRIGGER: Auto-categorize income documents =============================
-- ============================================================================

CREATE OR REPLACE FUNCTION auto_categorize_income_document()
RETURNS TRIGGER AS $$
BEGIN
    -- Auto-categorize when document_type is set
    IF NEW.document_type IS NOT NULL THEN
        SELECT 
            category,
            is_self_employment,
            include_in_projection
        INTO 
            NEW.calculated_category,
            NEW.is_self_employment,
            NEW.include_in_projection
        FROM categorize_income_document(NEW.document_type)
        LIMIT 1;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_categorize_income_document
    BEFORE INSERT OR UPDATE OF document_type ON income_documents
    FOR EACH ROW
    EXECUTE FUNCTION auto_categorize_income_document();

-- ============================================================================
-- === TRIGGER: Auto-process account activity =================================
-- ============================================================================

CREATE OR REPLACE FUNCTION auto_process_account_activity()
RETURNS TRIGGER AS $$
BEGIN
    -- Auto-process when transaction code is set
    IF NEW.irs_transaction_code IS NOT NULL THEN
        SELECT 
            transaction_type,
            affects_balance,
            affects_csed,
            indicates_collection_action,
            starts_csed
        INTO 
            NEW.calculated_transaction_type,
            NEW.affects_balance,
            NEW.affects_csed,
            NEW.indicates_collection_action,
            NEW.affects_csed  -- Using affects_csed as proxy for starts_csed
        FROM process_irs_transaction(NEW.irs_transaction_code)
        LIMIT 1;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_process_account_activity
    BEFORE INSERT OR UPDATE OF irs_transaction_code ON account_activity
    FOR EACH ROW
    EXECUTE FUNCTION auto_process_account_activity();

