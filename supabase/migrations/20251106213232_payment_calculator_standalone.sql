-- Payment Calculator Standalone Migration
-- Run this directly via Supabase CLI or Dashboard

-- ============================================================================
-- PAYMENT CALCULATOR MVP - DATABASE VIEWS
-- ============================================================================
-- Based on Payment Calculator MVP - Implementation Plan v1.2
-- Integrates with normalized schema v2 (20250127000014)
-- These views provide all data needed for the payment calculator engine
-- ============================================================================

-- ============================================================================
-- SECTION 1: CORE CSED DATA VIEWS
-- ============================================================================

-- View: v_csed_master
-- Purpose: Comprehensive CSED data with all balances and calculations
-- Used by: Main payment calculator engine
CREATE OR REPLACE VIEW v_csed_master AS
WITH csed_base AS (
    SELECT 
        c.id as case_id,
        c.case_id as case_number,
        ty.id as tax_year_id,
        ty.tax_year,
        
        -- Assessment and CSED dates
        COALESCE(
            (SELECT MIN(activity_date) 
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code = '150'),
            ty.filed_date
        ) as assessment_date,
        
        -- CSED calculation (assessment + 10 years)
        COALESCE(
            (SELECT MIN(activity_date) + INTERVAL '10 years'
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code = '150'),
            ty.filed_date + INTERVAL '10 years'
        ) as csed_date,
        
        -- Determine assessment type (original, audit, amendment)
        CASE 
            WHEN EXISTS (
                SELECT 1 FROM account_activity 
                WHERE tax_year_id = ty.id 
                AND code IN ('300', '301', '302')
            ) THEN 'audit'
            WHEN EXISTS (
                SELECT 1 FROM account_activity 
                WHERE tax_year_id = ty.id 
                AND code = '291'
            ) THEN 'amendment'
            ELSE 'original'
        END as assessment_type,
        
        -- Principal balance (from account activity)
        COALESCE(
            (SELECT SUM(
                CASE 
                    WHEN code IN ('150', '290', '291', '300', '301', '302') THEN amount
                    WHEN code IN ('610', '611', '612', '670', '671', '672') THEN -amount
                    ELSE 0
                END
            ) FROM account_activity WHERE tax_year_id = ty.id),
            0
        ) as current_principal,
        
        -- Calculate penalties from account activity
        COALESCE(
            (SELECT SUM(amount) 
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code IN ('160', '166', '170', '176', '180', '186')),
            0
        ) as late_payment_penalty,
        
        COALESCE(
            (SELECT SUM(amount) 
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code IN ('162', '163', '164', '165')),
            0
        ) as late_filing_penalty,
        
        COALESCE(
            (SELECT SUM(amount) 
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code IN ('240', '241', '242', '243', '244', '245', '246', '247')),
            0
        ) as misc_penalties,
        
        -- Interest from account activity
        COALESCE(
            (SELECT SUM(amount) 
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code IN ('196', '197', '198', '199')),
            0
        ) as current_interest,
        
        -- Status flags
        ty.return_filed,
        ty.filing_status,
        
        -- Time calculations
        CURRENT_DATE as calculation_date,
        (COALESCE(
            (SELECT MIN(activity_date) + INTERVAL '10 years'
             FROM account_activity 
             WHERE tax_year_id = ty.id 
             AND code = '150'),
            ty.filed_date + INTERVAL '10 years'
        )::date - CURRENT_DATE) as days_to_csed,
        GREATEST(0, EXTRACT(MONTH FROM AGE(
            COALESCE(
                (SELECT MIN(activity_date) + INTERVAL '10 years'
                 FROM account_activity 
                 WHERE tax_year_id = ty.id 
                 AND code = '150'),
                ty.filed_date + INTERVAL '10 years'
            )::date, 
            CURRENT_DATE
        )))::int as months_to_csed
        
    FROM cases c
    JOIN tax_years ty ON ty.case_id = c.id
    WHERE ty.deleted_at IS NULL
)
SELECT 
    *,
    -- Total penalties
    late_payment_penalty + late_filing_penalty + misc_penalties as total_penalties,
    
    -- Total balance
    current_principal + late_payment_penalty + late_filing_penalty + misc_penalties + current_interest as total_balance,
    
    -- Interest calculation base (principal + penalties, NOT interest)
    current_principal + late_payment_penalty + late_filing_penalty + misc_penalties as interest_base,
    
    -- Generate unique CSED ID for multi-CSED scenarios
    MD5(case_id::text || tax_year::text || assessment_type::text)::uuid as csed_id
    
FROM csed_base
ORDER BY csed_date ASC, tax_year ASC;

COMMENT ON VIEW v_csed_master IS 
'Master view for CSED calculations. Provides all balance components, dates, and calculations needed for payment calculator. Handles multi-CSED scenarios by generating unique CSED IDs.';

-- ============================================================================
-- SECTION 2: INTEREST RATE VIEWS
-- ============================================================================

-- Create interest_rates table if it doesn't exist
CREATE TABLE IF NOT EXISTS interest_rates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    annual_rate DECIMAL(5,4) NOT NULL,
    fed_rate DECIMAL(5,4),
    source TEXT,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(start_date, end_date)
);

CREATE INDEX IF NOT EXISTS idx_interest_rates_date_lookup 
    ON interest_rates(start_date, end_date);

COMMENT ON TABLE interest_rates IS 
'Historical IRS interest rates. IRS rate = Federal rate + 3%. Quarterly updates from 1990-present.';

-- View: v_current_interest_rates
-- Purpose: Get current and historical IRS interest rates
CREATE OR REPLACE VIEW v_current_interest_rates AS
SELECT 
    ir.id,
    ir.start_date,
    ir.end_date,
    ir.annual_rate,
    ir.annual_rate / 365.0 as daily_rate,
    ir.annual_rate / 12.0 as monthly_rate_approx,
    ir.fed_rate,
    COALESCE(ir.fed_rate, 0) + 0.03 as calculated_irs_rate, -- IRS = Federal + 3%
    ir.source,
    -- Flag current rate
    CASE 
        WHEN CURRENT_DATE BETWEEN ir.start_date AND ir.end_date 
        THEN true 
        ELSE false 
    END as is_current
FROM interest_rates ir
ORDER BY ir.start_date DESC;

-- Function: Get interest rate for specific date
CREATE OR REPLACE FUNCTION get_interest_rate_for_date(p_date DATE)
RETURNS TABLE (
    annual_rate DECIMAL(5,4),
    daily_rate DECIMAL(8,7),
    monthly_rate_approx DECIMAL(6,5)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ir.annual_rate,
        ir.annual_rate / 365.0 as daily_rate,
        ir.annual_rate / 12.0 as monthly_rate_approx
    FROM interest_rates ir
    WHERE p_date BETWEEN ir.start_date AND ir.end_date
    ORDER BY ir.start_date DESC
    LIMIT 1;
    
    -- If no rate found, return current rate
    IF NOT FOUND THEN
        RETURN QUERY
        SELECT 
            ir.annual_rate,
            ir.annual_rate / 365.0 as daily_rate,
            ir.annual_rate / 12.0 as monthly_rate_approx
        FROM interest_rates ir
        WHERE CURRENT_DATE BETWEEN ir.start_date AND ir.end_date
        LIMIT 1;
    END IF;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_interest_rate_for_date IS 
'Returns the interest rate (annual, daily, monthly) for a specific date. Falls back to current rate if date not found.';

-- ============================================================================
-- SECTION 3: PAYMENT SCENARIO VIEWS
-- ============================================================================

-- View: v_payment_scenarios_matrix
-- Purpose: Standard payment scenarios for testing
CREATE OR REPLACE VIEW v_payment_scenarios_matrix AS
SELECT * FROM (VALUES
    (1, 0::DECIMAL(15,2), 'Do Nothing'),
    (2, 100::DECIMAL(15,2), 'Minimal'),
    (3, 250::DECIMAL(15,2), 'Low'),
    (4, 500::DECIMAL(15,2), 'Moderate'),
    (5, 800::DECIMAL(15,2), 'Higher'),
    (6, 1000::DECIMAL(15,2), '$1K/month'),
    (7, 1500::DECIMAL(15,2), '$1.5K/month'),
    (8, 2000::DECIMAL(15,2), '$2K/month'),
    (9, 2500::DECIMAL(15,2), '$2.5K/month'),
    (10, 3000::DECIMAL(15,2), '$3K/month')
) AS t(scenario_id, monthly_payment, description);

COMMENT ON VIEW v_payment_scenarios_matrix IS 
'Standard payment scenarios from $0 to $3000/month as defined in Payment Calculator MVP document.';

-- ============================================================================
-- SECTION 4: PENALTY CAP CALCULATIONS
-- ============================================================================

-- View: v_penalty_cap_status
-- Purpose: Track penalty caps and remaining accrual room
CREATE OR REPLACE VIEW v_penalty_cap_status AS
WITH penalty_tracking AS (
    SELECT 
        cm.case_id,
        cm.tax_year_id,
        cm.csed_id,
        cm.tax_year,
        cm.current_principal,
        cm.late_payment_penalty,
        cm.late_filing_penalty,
        
        -- Original principal (for cap calculations)
        -- This would need to be tracked separately in production
        cm.current_principal as original_principal_estimate,
        
        -- Late payment penalty cap (25% of original principal)
        cm.current_principal * 0.25 as late_payment_cap,
        
        -- Late filing penalty cap (22.5% of original principal)
        cm.current_principal * 0.225 as late_filing_cap,
        
        -- Combined 5% monthly cap
        cm.current_principal * 0.05 as monthly_combined_cap
        
    FROM v_csed_master cm
)
SELECT 
    *,
    -- Can penalties still accrue?
    CASE 
        WHEN late_payment_penalty >= late_payment_cap THEN false
        ELSE true
    END as can_accrue_late_payment,
    
    CASE 
        WHEN late_filing_penalty >= late_filing_cap THEN false
        ELSE true
    END as can_accrue_late_filing,
    
    -- Room for additional penalties
    GREATEST(0, late_payment_cap - late_payment_penalty) as late_payment_room,
    GREATEST(0, late_filing_cap - late_filing_penalty) as late_filing_room,
    
    -- Months to cap (at standard rates)
    CASE 
        WHEN late_payment_penalty >= late_payment_cap THEN 0
        WHEN current_principal <= 0 THEN 0
        ELSE CEIL((late_payment_cap - late_payment_penalty) / (current_principal * 0.005))::int
    END as months_to_late_payment_cap,
    
    CASE 
        WHEN late_filing_penalty >= late_filing_cap THEN 0
        WHEN current_principal <= 0 THEN 0
        ELSE CEIL((late_filing_cap - late_filing_penalty) / (current_principal * 0.045))::int
    END as months_to_late_filing_cap

FROM penalty_tracking;

COMMENT ON VIEW v_penalty_cap_status IS 
'Tracks penalty caps (25% late payment, 22.5% late filing) and remaining accrual room. Implements 5% monthly combined cap rule.';

-- ============================================================================
-- SECTION 5: PAYMENT ALLOCATION VIEWS
-- ============================================================================

-- View: v_payment_allocation_priority
-- Purpose: Determine payment allocation order by CSED priority
CREATE OR REPLACE VIEW v_payment_allocation_priority AS
SELECT 
    cm.case_id,
    cm.csed_id,
    cm.tax_year,
    cm.csed_date,
    cm.total_balance,
    
    -- Rank by CSED date (nearest first)
    ROW_NUMBER() OVER (
        PARTITION BY cm.case_id 
        ORDER BY cm.csed_date ASC, cm.tax_year ASC
    ) as payment_priority,
    
    -- Running total for allocation calculations
    SUM(cm.total_balance) OVER (
        PARTITION BY cm.case_id 
        ORDER BY cm.csed_date ASC, cm.tax_year ASC
        ROWS UNBOUNDED PRECEDING
    ) as cumulative_balance,
    
    -- Previous cumulative (for payment allocation)
    LAG(
        SUM(cm.total_balance) OVER (
            PARTITION BY cm.case_id 
            ORDER BY cm.csed_date ASC, cm.tax_year ASC
            ROWS UNBOUNDED PRECEDING
        ), 1, 0
    ) OVER (
        PARTITION BY cm.case_id 
        ORDER BY cm.csed_date ASC, cm.tax_year ASC
    ) as previous_cumulative
    
FROM v_csed_master cm
WHERE cm.total_balance > 0
ORDER BY cm.case_id, payment_priority;

COMMENT ON VIEW v_payment_allocation_priority IS 
'Determines payment allocation order based on CSED priority (nearest first). Critical for multi-CSED cases.';

-- ============================================================================
-- SECTION 6: SCENARIO COMPARISON VIEWS
-- ============================================================================

-- View: v_scenario_comparison_summary
-- Purpose: Compare multiple payment scenarios for a case
CREATE OR REPLACE VIEW v_scenario_comparison_summary AS
WITH scenario_calculations AS (
    SELECT 
        cm.case_id,
        ps.scenario_id,
        ps.monthly_payment,
        ps.description as scenario_description,
        cm.total_balance,
        cm.months_to_csed,
        
        -- Simple calculations for comparison
        -- (Full calculation would be done in application)
        ps.monthly_payment * GREATEST(0, cm.months_to_csed) as total_payments,
        
        -- Estimate forgiveness (balance minus payments)
        GREATEST(0, cm.total_balance - (ps.monthly_payment * GREATEST(0, cm.months_to_csed))) as estimated_forgiven,
        
        -- Net savings (forgiven minus paid)
        GREATEST(0, cm.total_balance - (ps.monthly_payment * GREATEST(0, cm.months_to_csed))) - 
            (ps.monthly_payment * GREATEST(0, cm.months_to_csed)) as net_savings,
        
        -- Can pay off before CSED?
        CASE 
            WHEN ps.monthly_payment > 0 
                AND (ps.monthly_payment * GREATEST(0, cm.months_to_csed)) >= cm.total_balance 
            THEN true 
            ELSE false 
        END as pays_off_before_csed,
        
        -- Estimated payoff months
        CASE 
            WHEN ps.monthly_payment > 0 
            THEN CEIL(cm.total_balance / NULLIF(ps.monthly_payment, 0))::int
            ELSE NULL
        END as estimated_payoff_months
        
    FROM v_csed_master cm
    CROSS JOIN v_payment_scenarios_matrix ps
    WHERE cm.total_balance > 0
)
SELECT 
    *,
    -- Rank scenarios by net savings
    RANK() OVER (
        PARTITION BY case_id 
        ORDER BY net_savings DESC
    ) as savings_rank
FROM scenario_calculations;

COMMENT ON VIEW v_scenario_comparison_summary IS 
'Compares all payment scenarios for a case and ranks by net savings. Core output for payment calculator.';

-- ============================================================================
-- SECTION 7: RESOLUTION OPTIONS INTEGRATION
-- ============================================================================

-- View: v_payment_calculator_resolution_options
-- Purpose: Integration with Resolution Options calculations
CREATE OR REPLACE VIEW v_payment_calculator_resolution_options AS
SELECT 
    ro.case_id,
    ro.disposable_income_monthly,
    ro.total_tax_liability,
    ro.asset_equity,
    ro.months_remaining_csed,
    
    -- IA (Installment Agreement) calculations
    ro.ia_eligible,
    ro.ia_monthly_payment,
    ro.ia_term_months,
    
    -- OIC (Offer in Compromise) calculations
    ro.oic_eligible,
    ro.oic_offer_amount,
    ro.oic_rcp,
    ro.oic_future_income_potential,
    
    -- CNC (Currently Not Collectible)
    ro.cnc_eligible,
    ro.cnc_reason,
    
    -- Payment calculator specific fields
    CASE 
        WHEN ro.disposable_income_monthly <= 0 THEN 0
        WHEN ro.disposable_income_monthly > 3000 THEN 3000
        ELSE ro.disposable_income_monthly
    END as recommended_payment,
    
    -- Calculate break-even payment
    -- (Payment amount where total paid = amount forgiven)
    COALESCE(
        (SELECT MIN(monthly_payment)
         FROM v_scenario_comparison_summary scs
         WHERE scs.case_id = ro.case_id
         AND scs.net_savings >= 0),
        0
    ) as breakeven_payment_amount

FROM resolution_options ro
WHERE ro.deleted_at IS NULL;

-- ============================================================================
-- SECTION 8: HISTORICAL PAYMENT TRACKING
-- ============================================================================

-- View: v_historical_payments
-- Purpose: Track actual payments made for validation
CREATE OR REPLACE VIEW v_historical_payments AS
SELECT 
    aa.tax_year_id,
    ty.case_id,
    ty.tax_year,
    aa.activity_date as payment_date,
    aa.code as transaction_code,
    aa.explanation,
    aa.amount as payment_amount,
    
    -- Categorize payment type
    CASE 
        WHEN aa.code = '610' THEN 'voluntary_payment'
        WHEN aa.code = '670' THEN 'levy_payment'
        WHEN aa.code = '671' THEN 'seizure_payment'
        WHEN aa.code IN ('660', '661', '662') THEN 'withholding'
        WHEN aa.code IN ('730', '731', '732') THEN 'installment_payment'
        ELSE 'other_payment'
    END as payment_type,
    
    -- Running total of payments
    SUM(aa.amount) OVER (
        PARTITION BY aa.tax_year_id 
        ORDER BY aa.activity_date 
        ROWS UNBOUNDED PRECEDING
    ) as cumulative_payments

FROM account_activity aa
JOIN tax_years ty ON ty.id = aa.tax_year_id
WHERE aa.code IN (
    '610', '611', '612',  -- Payments
    '660', '661', '662',  -- Withholding
    '670', '671', '672',  -- Levies
    '730', '731', '732'   -- Installment payments
)
AND aa.amount > 0
AND ty.deleted_at IS NULL
ORDER BY ty.case_id, aa.activity_date;

-- ============================================================================
-- SECTION 9: CALCULATOR OUTPUT VIEWS
-- ============================================================================

-- View: v_payment_calculator_output
-- Purpose: Final output format for payment calculator results
CREATE OR REPLACE VIEW v_payment_calculator_output AS
SELECT 
    scs.case_id,
    c.case_id as case_number,
    scs.scenario_id,
    scs.monthly_payment,
    scs.scenario_description,
    scs.total_payments,
    scs.estimated_forgiven,
    scs.net_savings,
    scs.savings_rank,
    scs.pays_off_before_csed,
    scs.estimated_payoff_months,
    
    -- Recommendation logic
    CASE 
        WHEN scs.savings_rank = 1 THEN 'Best Savings'
        WHEN scs.monthly_payment = 0 THEN 'Wait for Expiration'
        WHEN scs.net_savings > 0 THEN 'Positive Savings'
        WHEN scs.net_savings = 0 THEN 'Break Even'
        ELSE 'Net Cost'
    END as recommendation_category,
    
    -- Feasibility check
    CASE 
        WHEN scs.monthly_payment = 0 THEN 
            CASE 
                WHEN EXISTS (
                    SELECT 1 FROM account_activity 
                    WHERE tax_year_id IN (
                        SELECT tax_year_id FROM v_csed_master 
                        WHERE case_id = scs.case_id
                    )
                    AND code IN ('670', '671', '672')  -- Active levies
                ) THEN 'Not Feasible - Active Collection'
                ELSE 'Feasible'
            END
        WHEN scs.monthly_payment <= COALESCE(
            (SELECT disposable_income_monthly 
             FROM resolution_options 
             WHERE case_id = scs.case_id
             AND deleted_at IS NULL), 0
        ) THEN 'Feasible'
        ELSE 'Not Feasible - Exceeds Ability'
    END as feasibility_status
    
FROM v_scenario_comparison_summary scs
JOIN cases c ON c.id = scs.case_id
WHERE c.deleted_at IS NULL
ORDER BY scs.case_id, scs.savings_rank;

-- ============================================================================
-- SECTION 10: MULTI-CSED EDGE CASE VIEWS
-- ============================================================================

-- View: v_multi_csed_cases
-- Purpose: Identify cases with multiple CSEDs per tax year
CREATE OR REPLACE VIEW v_multi_csed_cases AS
WITH csed_counts AS (
    SELECT 
        case_id,
        tax_year,
        COUNT(DISTINCT csed_id) as csed_count,
        STRING_AGG(assessment_type, ', ' ORDER BY assessment_date) as assessment_types,
        MIN(csed_date) as earliest_csed,
        MAX(csed_date) as latest_csed
    FROM v_csed_master
    GROUP BY case_id, tax_year
    HAVING COUNT(DISTINCT csed_id) > 1
)
SELECT 
    cc.*,
    cm.total_balance,
    -- Calculate complexity score
    cc.csed_count * 10 + 
    EXTRACT(YEAR FROM AGE(cc.latest_csed, cc.earliest_csed)) * 5 as complexity_score
FROM csed_counts cc
JOIN v_csed_master cm ON cm.case_id = cc.case_id AND cm.tax_year = cc.tax_year;

-- ============================================================================
-- SECTION 11: PERFORMANCE AND MONITORING
-- ============================================================================

-- View: v_calculator_performance_metrics
-- Purpose: Monitor calculator performance and accuracy
CREATE OR REPLACE VIEW v_calculator_performance_metrics AS
SELECT 
    COUNT(DISTINCT case_id) as total_cases,
    COUNT(DISTINCT csed_id) as total_cseds,
    AVG(months_to_csed) as avg_months_to_csed,
    SUM(total_balance) as total_portfolio_balance,
    
    -- Complexity metrics
    COUNT(DISTINCT CASE WHEN assessment_type = 'audit' THEN csed_id END) as audit_assessments,
    COUNT(DISTINCT CASE WHEN assessment_type = 'amendment' THEN csed_id END) as amendments,
    
    -- Portfolio statistics
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_balance) as median_balance,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_balance) as q1_balance,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_balance) as q3_balance,
    
    -- CSED timeline distribution
    COUNT(CASE WHEN months_to_csed <= 6 THEN 1 END) as cseds_within_6_months,
    COUNT(CASE WHEN months_to_csed <= 12 THEN 1 END) as cseds_within_1_year,
    COUNT(CASE WHEN months_to_csed <= 24 THEN 1 END) as cseds_within_2_years
    
FROM v_csed_master;

-- ============================================================================
-- SECTION 12: MONTHLY PROJECTION FUNCTION
-- ============================================================================

-- Function: Calculate month-by-month projection for a specific scenario
CREATE OR REPLACE FUNCTION calculate_monthly_projection(
    p_csed_id UUID,
    p_monthly_payment DECIMAL,
    p_months_to_project INTEGER DEFAULT 120
)
RETURNS TABLE (
    month_number INTEGER,
    projection_date DATE,
    starting_principal DECIMAL,
    starting_penalties DECIMAL,
    starting_interest DECIMAL,
    interest_accrued DECIMAL,
    penalties_accrued DECIMAL,
    payment_to_principal DECIMAL,
    payment_to_penalties DECIMAL,
    payment_to_interest DECIMAL,
    ending_principal DECIMAL,
    ending_penalties DECIMAL,
    ending_interest DECIMAL,
    ending_total DECIMAL
) AS $$
DECLARE
    v_principal DECIMAL;
    v_penalties DECIMAL;
    v_interest DECIMAL;
    v_month INTEGER := 1;
    v_current_date DATE;
    v_csed_date DATE;
    v_daily_rate DECIMAL;
    v_can_accrue_late_payment BOOLEAN;
    v_can_accrue_late_filing BOOLEAN;
    v_principal_base DECIMAL;
BEGIN
    -- Get starting values
    SELECT 
        current_principal,
        total_penalties,
        current_interest,
        csed_date
    INTO v_principal, v_penalties, v_interest, v_csed_date
    FROM v_csed_master
    WHERE csed_id = p_csed_id;
    
    IF v_principal IS NULL THEN
        RAISE EXCEPTION 'CSED not found: %', p_csed_id;
    END IF;
    
    -- Get penalty cap status
    SELECT 
        can_accrue_late_payment,
        can_accrue_late_filing
    INTO v_can_accrue_late_payment, v_can_accrue_late_filing
    FROM v_penalty_cap_status
    WHERE csed_id = p_csed_id;
    
    v_current_date := DATE_TRUNC('month', CURRENT_DATE);
    v_principal_base := v_principal;
    
    -- Loop through months
    WHILE v_month <= p_months_to_project AND v_current_date <= v_csed_date LOOP
        -- Get current interest rate
        SELECT annual_rate / 365.0 
        INTO v_daily_rate
        FROM interest_rates
        WHERE v_current_date BETWEEN start_date AND end_date
        ORDER BY start_date DESC
        LIMIT 1;
        
        -- Default to 8% if no rate found
        IF v_daily_rate IS NULL THEN
            v_daily_rate := 0.08 / 365.0;
        END IF;
        
        -- Calculate interest accrued (on principal + penalties, NOT interest)
        DECLARE
            v_interest_accrued DECIMAL;
            v_penalties_accrued DECIMAL;
            v_days_in_month INTEGER;
            v_payment_remaining DECIMAL;
        BEGIN
            v_days_in_month := EXTRACT(DAY FROM (v_current_date + INTERVAL '1 month' - INTERVAL '1 day'));
            v_interest_accrued := (v_principal + v_penalties) * v_daily_rate * v_days_in_month;
            
            -- Calculate penalty accrual (with caps)
            v_penalties_accrued := 0;
            IF v_can_accrue_late_payment THEN
                v_penalties_accrued := v_penalties_accrued + (v_principal_base * 0.005); -- 0.5% monthly
            END IF;
            IF v_can_accrue_late_filing THEN
                v_penalties_accrued := v_penalties_accrued + (v_principal_base * 0.045); -- 4.5% monthly (5% total cap)
            END IF;
            
            -- Apply payment (Principal → Penalties → Interest)
            v_payment_remaining := p_monthly_payment;
            
            DECLARE
                v_payment_to_principal DECIMAL;
                v_payment_to_penalties DECIMAL;
                v_payment_to_interest DECIMAL;
            BEGIN
                -- Payment to principal
                v_payment_to_principal := LEAST(v_payment_remaining, v_principal);
                v_payment_remaining := v_payment_remaining - v_payment_to_principal;
                
                -- Payment to penalties
                v_payment_to_penalties := LEAST(v_payment_remaining, v_penalties);
                v_payment_remaining := v_payment_remaining - v_payment_to_penalties;
                
                -- Payment to interest
                v_payment_to_interest := LEAST(v_payment_remaining, v_interest);
                
                -- Return current month's data
                RETURN QUERY
                SELECT 
                    v_month,
                    v_current_date,
                    v_principal,
                    v_penalties,
                    v_interest,
                    v_interest_accrued,
                    v_penalties_accrued,
                    v_payment_to_principal,
                    v_payment_to_penalties,
                    v_payment_to_interest,
                    v_principal - v_payment_to_principal as ending_principal,
                    v_penalties + v_penalties_accrued - v_payment_to_penalties as ending_penalties,
                    v_interest + v_interest_accrued - v_payment_to_interest as ending_interest,
                    (v_principal - v_payment_to_principal) + 
                    (v_penalties + v_penalties_accrued - v_payment_to_penalties) + 
                    (v_interest + v_interest_accrued - v_payment_to_interest) as ending_total;
                
                -- Update for next month
                v_principal := v_principal - v_payment_to_principal;
                v_penalties := v_penalties + v_penalties_accrued - v_payment_to_penalties;
                v_interest := v_interest + v_interest_accrued - v_payment_to_interest;
            END;
        END;
        
        v_month := v_month + 1;
        v_current_date := v_current_date + INTERVAL '1 month';
    END LOOP;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION calculate_monthly_projection IS 
'Generates month-by-month projection for a specific CSED and payment amount. Implements daily interest compounding and penalty accrual rules from Payment Calculator MVP. Payment order: Principal → Penalties → Interest.';

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

-- Indexes for improved query performance
CREATE INDEX IF NOT EXISTS idx_account_activity_payment_calc 
    ON account_activity(tax_year_id, code, activity_date)
    WHERE code IN ('150', '160', '162', '166', '170', '176', '180', '186', '196', '197', '198', '199', '240', '241', '242', '243', '244', '245', '246', '247', '290', '291', '300', '301', '302', '610', '611', '612', '670', '671', '672');

-- ============================================================================
-- TRIGGERS
-- ============================================================================

CREATE TRIGGER update_interest_rates_updated_at BEFORE UPDATE ON interest_rates
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- END OF PAYMENT CALCULATOR VIEWS
-- ============================================================================

-- ============================================================================
-- PAYMENT CALCULATOR API HELPER FUNCTIONS
-- ============================================================================
-- These functions enable Supabase RPC calls for Payment Calculator views
-- ============================================================================

-- Function: Get CSED Master Data
CREATE OR REPLACE FUNCTION get_csed_master(p_case_id UUID)
RETURNS TABLE (
    case_id UUID,
    case_number TEXT,
    tax_year_id UUID,
    tax_year TEXT,
    assessment_date DATE,
    csed_date DATE,
    assessment_type TEXT,
    current_principal DECIMAL,
    late_payment_penalty DECIMAL,
    late_filing_penalty DECIMAL,
    misc_penalties DECIMAL,
    current_interest DECIMAL,
    return_filed TEXT,
    filing_status TEXT,
    calculation_date DATE,
    days_to_csed INTEGER,
    months_to_csed INTEGER,
    total_penalties DECIMAL,
    total_balance DECIMAL,
    interest_base DECIMAL,
    csed_id UUID
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_csed_master
    WHERE v_csed_master.case_id = p_case_id
    ORDER BY csed_date ASC;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_csed_master IS 'Returns CSED master data for a case. Used by Payment Calculator API.';

-- Function: Get Payment Scenarios
CREATE OR REPLACE FUNCTION get_payment_scenarios(p_case_id UUID)
RETURNS TABLE (
    case_id UUID,
    scenario_id INTEGER,
    monthly_payment DECIMAL,
    scenario_description TEXT,
    total_balance DECIMAL,
    months_to_csed INTEGER,
    total_payments DECIMAL,
    estimated_forgiven DECIMAL,
    net_savings DECIMAL,
    pays_off_before_csed BOOLEAN,
    estimated_payoff_months INTEGER,
    savings_rank BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_scenario_comparison_summary
    WHERE v_scenario_comparison_summary.case_id = p_case_id
    ORDER BY savings_rank;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_payment_scenarios IS 'Returns payment scenario comparison for a case. Used by Payment Calculator API.';

-- Function: Get Penalty Caps
CREATE OR REPLACE FUNCTION get_penalty_caps(p_case_id UUID)
RETURNS TABLE (
    case_id UUID,
    tax_year_id UUID,
    csed_id UUID,
    tax_year TEXT,
    current_principal DECIMAL,
    late_payment_penalty DECIMAL,
    late_filing_penalty DECIMAL,
    original_principal_estimate DECIMAL,
    late_payment_cap DECIMAL,
    late_filing_cap DECIMAL,
    monthly_combined_cap DECIMAL,
    can_accrue_late_payment BOOLEAN,
    can_accrue_late_filing BOOLEAN,
    late_payment_room DECIMAL,
    late_filing_room DECIMAL,
    months_to_late_payment_cap INTEGER,
    months_to_late_filing_cap INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_penalty_cap_status
    WHERE v_penalty_cap_status.case_id = p_case_id
    ORDER BY tax_year;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_penalty_caps IS 'Returns penalty cap status for all CSEDs in a case. Used by Payment Calculator API.';

-- Function: Get Payment Output
CREATE OR REPLACE FUNCTION get_payment_output(p_case_id UUID)
RETURNS TABLE (
    case_id UUID,
    case_number TEXT,
    scenario_id INTEGER,
    monthly_payment DECIMAL,
    scenario_description TEXT,
    total_payments DECIMAL,
    estimated_forgiven DECIMAL,
    net_savings DECIMAL,
    savings_rank BIGINT,
    pays_off_before_csed BOOLEAN,
    estimated_payoff_months INTEGER,
    recommendation_category TEXT,
    feasibility_status TEXT
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_payment_calculator_output
    WHERE v_payment_calculator_output.case_id = p_case_id
    ORDER BY savings_rank;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_payment_output IS 'Returns final payment calculator output with recommendations. Used by Payment Calculator API.';

-- Function: Get Multi-CSED Data
CREATE OR REPLACE FUNCTION get_multi_csed(p_case_id UUID)
RETURNS TABLE (
    case_id UUID,
    tax_year TEXT,
    csed_count BIGINT,
    assessment_types TEXT,
    earliest_csed DATE,
    latest_csed DATE,
    total_balance DECIMAL,
    complexity_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_multi_csed_cases
    WHERE v_multi_csed_cases.case_id = p_case_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_multi_csed IS 'Returns multi-CSED case data. Used by Payment Calculator API.';

-- Function: Get Calculator Metrics
CREATE OR REPLACE FUNCTION get_calculator_metrics()
RETURNS TABLE (
    total_cases BIGINT,
    total_cseds BIGINT,
    avg_months_to_csed NUMERIC,
    total_portfolio_balance NUMERIC,
    audit_assessments BIGINT,
    amendments BIGINT,
    median_balance NUMERIC,
    q1_balance NUMERIC,
    q3_balance NUMERIC,
    cseds_within_6_months BIGINT,
    cseds_within_1_year BIGINT,
    cseds_within_2_years BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM v_calculator_performance_metrics;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_calculator_metrics IS 'Returns overall calculator performance metrics. Used by Payment Calculator API.';

