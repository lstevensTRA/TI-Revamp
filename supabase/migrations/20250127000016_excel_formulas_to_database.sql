-- ============================================================================
-- EXCEL FORMULAS TO DATABASE CALCULATED COLUMNS AND FUNCTIONS
-- ============================================================================
-- Maps Excel formulas from macros.gs and TI sheet to database calculated columns
-- and functions. This ensures calculations happen in the database, not in Excel.
-- ============================================================================

-- ============================================================================
-- === CALCULATED COLUMNS (GENERATED ALWAYS AS) ==============================
-- ============================================================================

-- Add calculated columns to existing tables based on Excel formulas

-- 1. Total Monthly Income (Excel: =SUM('logiqs raw data'!AL7:AL8))
--    Maps to: employment_information.gross_monthly_income (taxpayer + spouse)
ALTER TABLE employment_information ADD COLUMN IF NOT EXISTS total_monthly_income DECIMAL(15, 2) GENERATED ALWAYS AS (
    (SELECT COALESCE(SUM(gross_monthly_income), 0) FROM employment_information WHERE case_id = employment_information.case_id)
) STORED;

-- 2. Total Monthly Expenses (Excel: =SUM('logiqs raw data'!AK7:AK8))
--    Maps to: monthly_expenses normalized_monthly_amount (sum of all expenses)
--    Note: This is already calculated per row, we need a function to sum them

-- 3. Food/Clothing/Misc Total (Excel: ='Logiqs Raw Data'!c61)
--    Maps to: irs_standards.food_clothing_misc_total (already calculated as GENERATED column)

-- 4. Housing Standard (Excel: ='logiqs raw data'!C76)
--    Maps to: irs_standards.housing_standard (needs to be populated from IRS standards API)

-- 5. Disposable Income (Excel: D186 - E186, which is Total Income - Total Expenses)
--    This will be calculated in a function, not a column

-- ============================================================================
-- === DATABASE FUNCTIONS (Replacing Excel Formulas) =========================
-- ============================================================================

-- Function: Calculate Total Monthly Income
-- Excel Formula: =SUM('logiqs raw data'!AL7:AL8)
-- Maps to: Sum of employment_information.gross_monthly_income for taxpayer + spouse
CREATE OR REPLACE FUNCTION calculate_total_monthly_income(p_case_id UUID)
RETURNS TABLE (
    taxpayer_income DECIMAL(15, 2),
    spouse_income DECIMAL(15, 2),
    other_income DECIMAL(15, 2),
    total_income DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COALESCE(SUM(CASE WHEN person_type = 'taxpayer' THEN gross_monthly_income END), 0) as taxpayer_income,
        COALESCE(SUM(CASE WHEN person_type = 'spouse' THEN gross_monthly_income END), 0) as spouse_income,
        COALESCE(SUM(CASE WHEN person_type = 'other' THEN gross_monthly_income END), 0) as other_income,
        COALESCE(SUM(gross_monthly_income), 0) as total_income
    FROM employment_information
    WHERE case_id = p_case_id
    AND employment_end_date IS NULL; -- Only active employment
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_total_monthly_income IS 'Excel Formula: =SUM(logiqs raw data!AL7:AL8). Calculates total monthly income from employment_information.';

-- Function: Calculate Total Monthly Expenses
-- Excel Formula: =SUM('logiqs raw data'!AK7:AK8)
-- Maps to: Sum of monthly_expenses.normalized_monthly_amount
CREATE OR REPLACE FUNCTION calculate_total_monthly_expenses(p_case_id UUID)
RETURNS TABLE (
    total_expenses DECIMAL(15, 2),
    irs_standards_total DECIMAL(15, 2),
    actual_expenses_total DECIMAL(15, 2),
    allowable_expenses DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    WITH expense_calc AS (
        SELECT 
            SUM(CASE WHEN is_irs_standard THEN normalized_monthly_amount ELSE 0 END) as irs_total,
            SUM(CASE WHEN NOT is_irs_standard THEN normalized_monthly_amount ELSE 0 END) as actual_total,
            SUM(normalized_monthly_amount) as total_expenses
        FROM monthly_expenses
        WHERE case_id = p_case_id
    )
    SELECT 
        e.total_expenses,
        e.irs_total as irs_standards_total,
        e.actual_total as actual_expenses_total,
        GREATEST(e.irs_total, e.actual_total) as allowable_expenses
    FROM expense_calc e;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_total_monthly_expenses IS 'Excel Formula: =SUM(logiqs raw data!AK7:AK8). Calculates total monthly expenses from monthly_expenses table.';

-- Function: Calculate Disposable Income
-- Excel Formula: D186 - E186 (Total Income - Total Expenses)
-- Maps to: calculate_total_monthly_income() - calculate_total_monthly_expenses()
CREATE OR REPLACE FUNCTION calculate_disposable_income(p_case_id UUID)
RETURNS TABLE (
    gross_income DECIMAL(15, 2),
    total_expenses DECIMAL(15, 2),
    irs_standards_total DECIMAL(15, 2),
    actual_expenses_total DECIMAL(15, 2),
    allowable_expenses DECIMAL(15, 2),
    disposable_income DECIMAL(15, 2)
) AS $$
DECLARE
    v_household_size INTEGER;
    v_county TEXT;
BEGIN
    -- Get household size and county for IRS standards
    SELECT total_household_members, county 
    INTO v_household_size, v_county
    FROM household_information
    WHERE case_id = p_case_id
    LIMIT 1;
    
    RETURN QUERY
    WITH income_calc AS (
        SELECT * FROM calculate_total_monthly_income(p_case_id)
    ),
    expense_calc AS (
        SELECT * FROM calculate_total_monthly_expenses(p_case_id)
    )
    SELECT 
        i.total_income as gross_income,
        e.total_expenses,
        e.irs_standards_total,
        e.actual_expenses_total,
        e.allowable_expenses,
        i.total_income - e.allowable_expenses as disposable_income
    FROM income_calc i, expense_calc e;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_disposable_income IS 'Excel Formula: D186 - E186. Calculates disposable income (total income - total expenses). Implements ResoOptionsPatch logic.';

-- Function: Get IRS Food/Clothing/Misc Total
-- Excel Formula: ='Logiqs Raw Data'!c61
-- Maps to: irs_standards.food_clothing_misc_total (calculated column)
CREATE OR REPLACE FUNCTION get_irs_food_clothing_misc_total(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_total DECIMAL(15, 2);
BEGIN
    SELECT food_clothing_misc_total INTO v_total
    FROM irs_standards
    WHERE case_id = p_case_id
    LIMIT 1;
    
    RETURN COALESCE(v_total, 0);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_irs_food_clothing_misc_total IS 'Excel Formula: =Logiqs Raw Data!c61. Returns IRS Food/Clothing/Misc total standard.';

-- Function: Get IRS Housing Standard
-- Excel Formula: ='logiqs raw data'!C76
-- Maps to: irs_standards.housing_standard
CREATE OR REPLACE FUNCTION get_irs_housing_standard(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_standard DECIMAL(15, 2);
BEGIN
    SELECT housing_standard INTO v_standard
    FROM irs_standards
    WHERE case_id = p_case_id
    LIMIT 1;
    
    RETURN COALESCE(v_standard, 0);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_irs_housing_standard IS 'Excel Formula: =logiqs raw data!C76. Returns IRS housing standard.';

-- Function: Get Health Insurance Expense
-- Excel Formula: ='logiqs raw data'!B79
-- Maps to: monthly_expenses where category = 'healthcare' and subcategory = 'insurance'
CREATE OR REPLACE FUNCTION get_health_insurance_expense(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_expense DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(normalized_monthly_amount), 0) INTO v_expense
    FROM monthly_expenses
    WHERE case_id = p_case_id
    AND expense_category = 'healthcare'
    AND expense_subcategory = 'insurance';
    
    RETURN v_expense;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_health_insurance_expense IS 'Excel Formula: =logiqs raw data!B79. Returns health insurance expense.';

-- Function: Get Health Out of Pocket Expense
-- Excel Formula: ='logiqs raw data'!c80
-- Maps to: irs_standards.health_out_of_pocket_standard
CREATE OR REPLACE FUNCTION get_health_out_of_pocket(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_expense DECIMAL(15, 2);
BEGIN
    SELECT health_out_of_pocket_standard INTO v_expense
    FROM irs_standards
    WHERE case_id = p_case_id
    LIMIT 1;
    
    RETURN COALESCE(v_expense, 0);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_health_out_of_pocket IS 'Excel Formula: =logiqs raw data!c80. Returns health out of pocket standard.';

-- Function: Get Court Payments Expense
-- Excel Formula: ='logiqs raw data'!B87
-- Maps to: monthly_expenses where category = 'court_payments'
CREATE OR REPLACE FUNCTION get_court_payments_expense(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_expense DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(normalized_monthly_amount), 0) INTO v_expense
    FROM monthly_expenses
    WHERE case_id = p_case_id
    AND expense_category = 'court_payments';
    
    RETURN v_expense;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_court_payments_expense IS 'Excel Formula: =logiqs raw data!B87. Returns court payments expense.';

-- Function: Get Child Care Expense
-- Excel Formula: ='logiqs raw data'!B88
-- Maps to: monthly_expenses where category = 'child_care'
CREATE OR REPLACE FUNCTION get_child_care_expense(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_expense DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(normalized_monthly_amount), 0) INTO v_expense
    FROM monthly_expenses
    WHERE case_id = p_case_id
    AND expense_category = 'child_care';
    
    RETURN v_expense;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_child_care_expense IS 'Excel Formula: =logiqs raw data!B88. Returns child care expense.';

-- Function: Get Term Life Insurance Expense
-- Excel Formula: ='logiqs raw data'!B90
-- Maps to: monthly_expenses where category = 'insurance' and subcategory = 'term_life'
CREATE OR REPLACE FUNCTION get_term_life_insurance_expense(p_case_id UUID)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_expense DECIMAL(15, 2);
BEGIN
    SELECT COALESCE(SUM(normalized_monthly_amount), 0) INTO v_expense
    FROM monthly_expenses
    WHERE case_id = p_case_id
    AND expense_category = 'insurance'
    AND expense_subcategory = 'term_life';
    
    RETURN v_expense;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_term_life_insurance_expense IS 'Excel Formula: =logiqs raw data!B90. Returns term life insurance expense.';

-- Function: Calculate Estimated AGI
-- Excel Formula: Total Income - (SE Income * 0.0765)
-- Maps to: income_sources calculation
CREATE OR REPLACE FUNCTION calculate_estimated_agi(p_case_id UUID, p_year INTEGER)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_total_income DECIMAL(15, 2);
    v_se_income DECIMAL(15, 2);
    v_estimated_agi DECIMAL(15, 2);
BEGIN
    -- Get total income and SE income from income_documents for this year
    SELECT 
        COALESCE(SUM(gross_amount), 0),
        COALESCE(SUM(CASE WHEN is_self_employment THEN gross_amount ELSE 0 END), 0)
    INTO v_total_income, v_se_income
    FROM income_documents id
    JOIN tax_years ty ON id.tax_year_id = ty.id
    WHERE ty.case_id = p_case_id
    AND ty.year = p_year;
    
    -- Formula: Estimated AGI = Total Income - (SE Income * 0.0765)
    v_estimated_agi := v_total_income - (v_se_income * 0.0765);
    
    RETURN v_estimated_agi;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_estimated_agi IS 'Excel Formula: Total Income - (SE Income * 0.0765). Calculates estimated Adjusted Gross Income.';

-- Function: Get Projected Balance (VLOOKUP replacement)
-- Excel Formula: =iferror(if(B9>0,vlookup(B9,'Tax Projection'!$A$43:$B$57,2,False),"")
-- Maps to: tax_projections.projected_tax lookup by tax_period
CREATE OR REPLACE FUNCTION get_projected_balance(p_case_id UUID, p_tax_period TEXT)
RETURNS DECIMAL(15, 2) AS $$
DECLARE
    v_balance DECIMAL(15, 2);
BEGIN
    IF p_tax_period IS NULL OR p_tax_period = '' THEN
        RETURN 0;
    END IF;
    
    SELECT projected_tax INTO v_balance
    FROM tax_projections
    WHERE case_id = p_case_id
    AND tax_period = p_tax_period
    LIMIT 1;
    
    RETURN COALESCE(v_balance, 0);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_projected_balance IS 'Excel Formula: =iferror(if(B9>0,vlookup(B9,Tax Projection!$A$43:$B$57,2,False),""). Replaces VLOOKUP with direct table lookup.';

-- ============================================================================
-- === VIEWS (Replacing Excel Formula References) ============================
-- ============================================================================

-- View: Resolution Options Summary
-- Replaces Excel formulas in ResolutionOptions tab
CREATE OR REPLACE VIEW v_resolution_options_summary AS
SELECT 
    c.id as case_id,
    c.case_number,
    -- Total Monthly Income (Excel: D186 = SUM(AL7:AL8))
    (SELECT total_income FROM calculate_total_monthly_income(c.id)) as total_monthly_income,
    -- Total Monthly Expenses (Excel: E186 = SUM(AK7:AK8))
    (SELECT total_expenses FROM calculate_total_monthly_expenses(c.id)) as total_monthly_expenses,
    -- Disposable Income (Excel: D186 - E186)
    (SELECT disposable_income FROM calculate_disposable_income(c.id)) as disposable_income,
    -- IRS Food/Clothing/Misc Total (Excel: D184 = C61)
    get_irs_food_clothing_misc_total(c.id) as irs_food_clothing_misc_total,
    -- IRS Housing Standard (Excel: D185 = C76)
    get_irs_housing_standard(c.id) as irs_housing_standard,
    -- Health Insurance (Excel: D189 = B79)
    get_health_insurance_expense(c.id) as health_insurance,
    -- Health Out of Pocket (Excel: D190 = C80)
    get_health_out_of_pocket(c.id) as health_out_of_pocket,
    -- Court Payments (Excel: D194 = B87)
    get_court_payments_expense(c.id) as court_payments,
    -- Child Care (Excel: D195 = B88)
    get_child_care_expense(c.id) as child_care,
    -- Term Life Insurance (Excel: D196 = B90)
    get_term_life_insurance_expense(c.id) as term_life_insurance
FROM cases c;

COMMENT ON VIEW v_resolution_options_summary IS 'Replaces Excel ResolutionOptions tab formulas. All calculations done in database.';

-- ============================================================================
-- === INDEXES FOR PERFORMANCE ==============================================
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_employment_case_active ON employment_information(case_id, person_type) 
    WHERE employment_end_date IS NULL;

CREATE INDEX IF NOT EXISTS idx_expenses_case_category ON monthly_expenses(case_id, expense_category);

CREATE INDEX IF NOT EXISTS idx_income_sources_case_person ON income_sources(case_id, person_type);

-- ============================================================================
-- === SUMMARY ===============================================================
-- ============================================================================

-- Excel Formulas Mapped:
-- ✅ D184: ='Logiqs Raw Data'!c61 → get_irs_food_clothing_misc_total()
-- ✅ D185: ='logiqs raw data'!C76 → get_irs_housing_standard()
-- ✅ D186: =SUM('logiqs raw data'!AL7:AL8) → calculate_total_monthly_income()
-- ✅ E186: =SUM('logiqs raw data'!AK7:AK8) → calculate_total_monthly_expenses()
-- ✅ D186 - E186 (Disposable Income) → calculate_disposable_income()
-- ✅ D189: ='logiqs raw data'!B79 → get_health_insurance_expense()
-- ✅ D190: ='logiqs raw data'!c80 → get_health_out_of_pocket()
-- ✅ D194: ='logiqs raw data'!B87 → get_court_payments_expense()
-- ✅ D195: ='logiqs raw data'!B88 → get_child_care_expense()
-- ✅ D196: ='logiqs raw data'!B90 → get_term_life_insurance_expense()
-- ✅ Projected Balance VLOOKUP → get_projected_balance()
-- ✅ Estimated AGI → calculate_estimated_agi()

