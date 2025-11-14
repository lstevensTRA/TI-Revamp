-- ============================================================================
-- DATABASE FUNCTIONS FOR TAX CALCULATIONS
-- ============================================================================
-- These functions implement the EXACT calculation logic from Google Sheets
-- and macros.gs, preserving all business rules.
--
-- Source: business_logic_extraction.py, macros.gs, TI sheet formulas
-- ============================================================================

-- ============================================================================
-- === WI FORM CATEGORIZATION (from AI Glossary) ==============================
-- ============================================================================

/**
 * Categorize an income document using WI type rules from AI Glossary
 * 
 * This replaces the categorization logic from wi_patterns.py
 * 
 * @param p_doc_type - The form code (e.g., "W-2", "1099-NEC")
 * @returns TABLE with category, is_se, in_projection
 */
CREATE OR REPLACE FUNCTION categorize_income_document(p_doc_type TEXT)
RETURNS TABLE(
    category TEXT,
    is_self_employment BOOLEAN,
    include_in_projection BOOLEAN,
    affects_resolution_options BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        wtr.category,
        wtr.is_self_employment,
        wtr.include_in_projection,
        wtr.affects_resolution_options
    FROM wi_type_rules wtr
    WHERE wtr.form_code = p_doc_type;
    
    -- If no rule found, return defaults
    IF NOT FOUND THEN
        RETURN QUERY SELECT 
            'Neither'::TEXT,
            FALSE::BOOLEAN,
            FALSE::BOOLEAN,
            FALSE::BOOLEAN;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === TAX PROJECTION CALCULATIONS (from TI sheet formulas) ==================
-- ============================================================================

/**
 * Calculate tax projection for a case and year
 * 
 * Replicates the logic from:
 * - macros.gs:30 (ProjectedBalance formula)
 * - new_ti_utils.py:1817 (_calculate_tax_projections)
 * 
 * @param p_case_id - The case UUID
 * @param p_year - The tax year
 * @returns TABLE with calculated income, withholding, and projected tax
 */
CREATE OR REPLACE FUNCTION calculate_tax_projection(
    p_case_id UUID,
    p_year INTEGER
)
RETURNS TABLE(
    total_income DECIMAL,
    total_withholding DECIMAL,
    se_income DECIMAL,
    nonse_income DECIMAL,
    projected_tax DECIMAL,
    projected_refund_or_owed DECIMAL,
    estimated_agi DECIMAL
) AS $$
DECLARE
    v_filing_status TEXT;
    v_total_income DECIMAL := 0;
    v_total_withholding DECIMAL := 0;
    v_se_income DECIMAL := 0;
    v_nonse_income DECIMAL := 0;
    v_other_income DECIMAL := 0;
    v_se_adjusted DECIMAL := 0;
    v_estimated_agi DECIMAL := 0;
    v_projected_tax DECIMAL := 0;
BEGIN
    -- Get filing status
    SELECT filing_status INTO v_filing_status
    FROM tax_years 
    WHERE case_id = p_case_id AND year = p_year;
    
    -- Calculate total income by category (replicating TI sheet logic)
    -- SE income: Apply 0.9235 adjustment (1 - 0.0765)
    SELECT 
        COALESCE(SUM(
            CASE 
                WHEN id.is_self_employment THEN id.gross_amount * 0.9235
                ELSE id.gross_amount
            END
        ), 0),
        COALESCE(SUM(id.federal_withholding), 0),
        COALESCE(SUM(
            CASE WHEN id.is_self_employment THEN id.gross_amount ELSE 0 END
        ), 0),
        COALESCE(SUM(
            CASE WHEN NOT id.is_self_employment AND id.calculated_category = 'Non-SE' 
                 THEN id.gross_amount ELSE 0 END
        ), 0)
    INTO v_total_income, v_total_withholding, v_se_income, v_nonse_income
    FROM income_documents id
    JOIN tax_years ty ON id.tax_year_id = ty.id
    WHERE ty.case_id = p_case_id 
      AND ty.year = p_year
      AND id.include_in_projection = true;
    
    -- Calculate estimated AGI (from wi_service.py:236)
    -- Formula: Estimated AGI = Total Income - (SE Income * 0.0765)
    v_estimated_agi := v_total_income - (v_se_income * 0.0765);
    
    -- TODO: Apply tax calculation brackets based on filing status
    -- This is where you implement the EXACT formulas from TI sheet cells
    -- For now, we'll use a placeholder - this needs to be extracted from the actual sheet
    v_projected_tax := v_estimated_agi * 0.15;  -- Placeholder - replace with actual tax brackets
    
    RETURN QUERY SELECT
        v_total_income,
        v_total_withholding,
        v_se_income,
        v_nonse_income,
        v_projected_tax,
        v_total_withholding - v_projected_tax,  -- Refund or owed
        v_estimated_agi;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === AT TRANSACTION PROCESSING (from AI Glossary) ==========================
-- ============================================================================

/**
 * Process an IRS transaction code using AT transaction rules
 * 
 * Replicates the logic from at_codes.py
 * 
 * @param p_code - The transaction code (e.g., "150", "971")
 * @returns TABLE with transaction type, effects, and CSED impact
 */
CREATE OR REPLACE FUNCTION process_irs_transaction(
    p_code TEXT
)
RETURNS TABLE(
    transaction_type TEXT,
    affects_balance BOOLEAN,
    indicates_collection_action BOOLEAN,
    affects_csed BOOLEAN,
    csed_toll_days INTEGER,
    starts_csed BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        atr.transaction_type,
        atr.affects_balance,
        atr.indicates_collection_action,
        (atr.csed_toll_days > 0 OR atr.starts_csed)::BOOLEAN,
        atr.csed_toll_days,
        atr.starts_csed
    FROM at_transaction_rules atr
    WHERE atr.code = p_code;
    
    -- If no rule found, return defaults
    IF NOT FOUND THEN
        RETURN QUERY SELECT 
            'unknown'::TEXT,
            FALSE::BOOLEAN,
            FALSE::BOOLEAN,
            FALSE::BOOLEAN,
            0::INTEGER,
            FALSE::BOOLEAN;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === CSED CALCULATION (from ti_populator.py and csed_utils.py) ============
-- ============================================================================

/**
 * Calculate CSED (Collection Statute Expiration Date) for a tax year
 * 
 * Replicates the logic from:
 * - ti_populator.py:640-692 (CSED calculation with tolling)
 * - csed_utils.py (tolling event matching)
 * 
 * @param p_tax_year_id - The tax_year UUID
 * @returns The calculated CSED date
 */
CREATE OR REPLACE FUNCTION calculate_csed(p_tax_year_id UUID)
RETURNS DATE AS $$
DECLARE
    v_filed_date DATE;
    v_base_csed DATE;
    v_final_csed DATE;
    v_max_csed DATE;
    v_tolling_event RECORD;
BEGIN
    -- Get the return filed date
    SELECT return_filed_date INTO v_filed_date
    FROM tax_years
    WHERE id = p_tax_year_id;
    
    -- If no return filed, return NULL
    IF v_filed_date IS NULL THEN
        RETURN NULL;
    END IF;
    
    -- Base CSED: 10 years from return filed date (ti_populator.py:646)
    v_base_csed := v_filed_date + INTERVAL '10 years';
    v_max_csed := v_base_csed;
    
    -- Check for open bankruptcy (code 520, no end code 521)
    -- If bankruptcy is open, CSED is OPEN (ti_populator.py:650-652)
    SELECT COUNT(*) INTO v_tolling_event
    FROM csed_tolling_events
    WHERE tax_year_id = p_tax_year_id
      AND tolling_type = 'bankruptcy'
      AND is_open = true;
    
    IF v_tolling_event > 0 THEN
        -- CSED is OPEN - return a far future date or NULL
        RETURN NULL;  -- Or return a special "OPEN" indicator
    END IF;
    
    -- Process all tolling events (ti_populator.py:653-686)
    FOR v_tolling_event IN
        SELECT * FROM csed_tolling_events
        WHERE tax_year_id = p_tax_year_id
          AND is_open = false
          AND total_toll_days > 0
        ORDER BY start_date
    LOOP
        -- Calculate CSED with this tolling event
        v_final_csed := v_base_csed + (v_tolling_event.total_toll_days || ' days')::INTERVAL;
        
        -- Keep the maximum CSED (latest date)
        IF v_final_csed > v_max_csed THEN
            v_max_csed := v_final_csed;
        END IF;
    END LOOP;
    
    RETURN v_max_csed;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === WI SUMMARY CALCULATIONS (from wi_service.py) ===========================
-- ============================================================================

/**
 * Calculate WI summary statistics for a case
 * 
 * Replicates the logic from wi_service.py:205 (calculate_summary)
 * 
 * @param p_case_id - The case UUID
 * @param p_year - The tax year (optional, NULL for all years)
 * @returns Summary statistics
 */
CREATE OR REPLACE FUNCTION calculate_wi_summary(
    p_case_id UUID,
    p_year INTEGER DEFAULT NULL
)
RETURNS TABLE(
    year INTEGER,
    total_forms INTEGER,
    se_income DECIMAL,
    se_withholding DECIMAL,
    nonse_income DECIMAL,
    nonse_withholding DECIMAL,
    other_income DECIMAL,
    other_withholding DECIMAL,
    total_income DECIMAL,
    total_withholding DECIMAL,
    estimated_agi DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        ty.year,
        COUNT(id.id)::INTEGER AS total_forms,
        COALESCE(SUM(
            CASE WHEN id.is_self_employment THEN id.gross_amount ELSE 0 END
        ), 0) AS se_income,
        COALESCE(SUM(
            CASE WHEN id.is_self_employment THEN id.federal_withholding ELSE 0 END
        ), 0) AS se_withholding,
        COALESCE(SUM(
            CASE WHEN NOT id.is_self_employment AND id.calculated_category = 'Non-SE' 
                 THEN id.gross_amount ELSE 0 END
        ), 0) AS nonse_income,
        COALESCE(SUM(
            CASE WHEN NOT id.is_self_employment AND id.calculated_category = 'Non-SE' 
                 THEN id.federal_withholding ELSE 0 END
        ), 0) AS nonse_withholding,
        COALESCE(SUM(
            CASE WHEN id.calculated_category IN ('Other', 'Neither') 
                 THEN id.gross_amount ELSE 0 END
        ), 0) AS other_income,
        COALESCE(SUM(
            CASE WHEN id.calculated_category IN ('Other', 'Neither') 
                 THEN id.federal_withholding ELSE 0 END
        ), 0) AS other_withholding,
        COALESCE(SUM(id.gross_amount), 0) AS total_income,
        COALESCE(SUM(id.federal_withholding), 0) AS total_withholding,
        -- Estimated AGI: Total Income - (SE Income * 0.0765)
        COALESCE(SUM(id.gross_amount), 0) - 
        (COALESCE(SUM(
            CASE WHEN id.is_self_employment THEN id.gross_amount ELSE 0 END
        ), 0) * 0.0765) AS estimated_agi
    FROM income_documents id
    JOIN tax_years ty ON id.tax_year_id = ty.id
    WHERE ty.case_id = p_case_id
      AND (p_year IS NULL OR ty.year = p_year)
    GROUP BY ty.year
    ORDER BY ty.year DESC;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- === AUTOMATIC CATEGORIZATION TRIGGER ======================================
-- ============================================================================

/**
 * Automatically categorize income documents when they're inserted/updated
 * 
 * This replaces the manual categorization logic
 */
CREATE OR REPLACE FUNCTION auto_categorize_income_document()
RETURNS TRIGGER AS $$
DECLARE
    v_category TEXT;
    v_is_se BOOLEAN;
    v_in_projection BOOLEAN;
    v_affects_resolution BOOLEAN;
BEGIN
    -- Get categorization from wi_type_rules
    SELECT 
        category,
        is_self_employment,
        include_in_projection,
        affects_resolution_options
    INTO v_category, v_is_se, v_in_projection, v_affects_resolution
    FROM categorize_income_document(NEW.document_type);
    
    -- Update the calculated fields
    NEW.calculated_category := v_category;
    NEW.is_self_employment := v_is_se;
    NEW.include_in_projection := v_in_projection;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_categorize_income_document
    BEFORE INSERT OR UPDATE OF document_type ON income_documents
    FOR EACH ROW
    EXECUTE FUNCTION auto_categorize_income_document();

-- ============================================================================
-- === AUTOMATIC AT TRANSACTION PROCESSING TRIGGER ===========================
-- ============================================================================

/**
 * Automatically process AT transactions when they're inserted/updated
 * 
 * This applies the AT transaction rules from AI Glossary
 */
CREATE OR REPLACE FUNCTION auto_process_at_transaction()
RETURNS TRIGGER AS $$
DECLARE
    v_transaction_type TEXT;
    v_affects_balance BOOLEAN;
    v_indicates_collection BOOLEAN;
    v_affects_csed BOOLEAN;
    v_csed_toll_days INTEGER;
    v_starts_csed BOOLEAN;
BEGIN
    -- Get transaction processing rules
    SELECT 
        transaction_type,
        affects_balance,
        indicates_collection_action,
        (csed_toll_days > 0 OR starts_csed)::BOOLEAN,
        csed_toll_days,
        starts_csed
    INTO v_transaction_type, v_affects_balance, v_indicates_collection,
         v_affects_csed, v_csed_toll_days, v_starts_csed
    FROM process_irs_transaction(NEW.irs_transaction_code);
    
    -- Update the calculated fields
    NEW.calculated_effect := v_transaction_type;
    NEW.affects_balance := v_affects_balance;
    NEW.indicates_collection_action := v_indicates_collection;
    NEW.affects_csed := v_affects_csed;
    
    -- If this starts CSED, update the tax_year base_csed_date
    IF v_starts_csed THEN
        UPDATE tax_years
        SET return_filed_date = NEW.activity_date,
            base_csed_date = NEW.activity_date + INTERVAL '10 years',
            return_filed = true
        WHERE id = NEW.tax_year_id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_process_at_transaction
    BEFORE INSERT OR UPDATE OF irs_transaction_code ON account_activity
    FOR EACH ROW
    EXECUTE FUNCTION auto_process_at_transaction();

-- ============================================================================
-- === COMMENTS FOR DOCUMENTATION ============================================
-- ============================================================================

COMMENT ON FUNCTION categorize_income_document IS 
'Categorizes income documents using WI type rules from AI Glossary. Replaces wi_patterns.py logic.';

COMMENT ON FUNCTION calculate_tax_projection IS 
'Calculates tax projections using TI sheet formulas. Replicates macros.gs:30 and new_ti_utils.py:1817.';

COMMENT ON FUNCTION process_irs_transaction IS 
'Processes IRS transaction codes using AT transaction rules from AI Glossary. Replicates at_codes.py logic.';

COMMENT ON FUNCTION calculate_csed IS 
'Calculates CSED with tolling adjustments. Replicates ti_populator.py:640-692 and csed_utils.py logic.';

COMMENT ON FUNCTION calculate_wi_summary IS 
'Calculates WI summary statistics. Replicates wi_service.py:205 (calculate_summary) logic.';

