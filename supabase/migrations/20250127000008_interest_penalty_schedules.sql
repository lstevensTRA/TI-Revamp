-- Interest and Penalty Schedule Tables
-- Stores daily and monthly breakdowns of interest, penalties, and balances
-- Replicates the calculations from temp/daily_schedule.csv and temp/monthly_schedule.csv

-- Monthly Interest/Penalty Schedule
CREATE TABLE IF NOT EXISTS interest_penalty_monthly_schedule (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID NOT NULL REFERENCES tax_years(id) ON DELETE CASCADE,
    period DATE NOT NULL, -- YYYY-MM format (first day of month)
    principal_balance DECIMAL(15, 2) NOT NULL DEFAULT 0,
    balance_subject_to_interest DECIMAL(15, 2) NOT NULL DEFAULT 0,
    lfp_posted DECIMAL(15, 2) NOT NULL DEFAULT 0, -- Late Filing Penalty posted
    lpp_posted DECIMAL(15, 2) NOT NULL DEFAULT 0, -- Late Payment Penalty posted
    interest DECIMAL(15, 2) NOT NULL DEFAULT 0,
    current_balance_end DECIMAL(15, 2) NOT NULL DEFAULT 0,
    rate_annual_applied DECIMAL(5, 4) NOT NULL, -- Annual interest rate (e.g., 0.08 for 8%)
    rate_quarter_tag TEXT, -- Quarter tag (e.g., "2021-Q2")
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(tax_year_id, period)
);

-- Daily Interest/Penalty Schedule
CREATE TABLE IF NOT EXISTS interest_penalty_daily_schedule (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tax_year_id UUID NOT NULL REFERENCES tax_years(id) ON DELETE CASCADE,
    period DATE NOT NULL, -- Specific date (YYYY-MM-DD)
    principal_balance DECIMAL(15, 2) NOT NULL DEFAULT 0,
    balance_subject_to_interest DECIMAL(15, 2) NOT NULL DEFAULT 0,
    lfp_posted DECIMAL(15, 2) NOT NULL DEFAULT 0, -- Late Filing Penalty posted
    lpp_posted DECIMAL(15, 2) NOT NULL DEFAULT 0, -- Late Payment Penalty posted
    interest DECIMAL(15, 2) NOT NULL DEFAULT 0,
    current_balance_end DECIMAL(15, 2) NOT NULL DEFAULT 0,
    rate_annual_applied DECIMAL(5, 4) NOT NULL, -- Annual interest rate
    rate_quarter_tag TEXT, -- Quarter tag (e.g., "2021-Q2")
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(tax_year_id, period)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_monthly_schedule_tax_year ON interest_penalty_monthly_schedule(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_monthly_schedule_period ON interest_penalty_monthly_schedule(period);
CREATE INDEX IF NOT EXISTS idx_daily_schedule_tax_year ON interest_penalty_daily_schedule(tax_year_id);
CREATE INDEX IF NOT EXISTS idx_daily_schedule_period ON interest_penalty_daily_schedule(period);

-- IRS Interest Rate Table
-- Stores quarterly interest rates by year/quarter
CREATE TABLE IF NOT EXISTS irs_interest_rates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    year INTEGER NOT NULL,
    quarter INTEGER NOT NULL CHECK (quarter IN (1, 2, 3, 4)),
    rate_annual DECIMAL(5, 4) NOT NULL, -- Annual rate (e.g., 0.08 for 8%)
    quarter_tag TEXT NOT NULL, -- e.g., "2021-Q2"
    effective_date_start DATE NOT NULL,
    effective_date_end DATE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(year, quarter),
    UNIQUE(quarter_tag)
);

-- Penalty Configuration Table
-- Stores penalty rates and rules
CREATE TABLE IF NOT EXISTS penalty_configuration (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    penalty_type TEXT NOT NULL CHECK (penalty_type IN ('late_filing', 'late_payment', 'failure_to_pay', 'failure_to_file')),
    rate_monthly DECIMAL(5, 4) NOT NULL, -- Monthly rate (e.g., 0.005 for 0.5%)
    max_months INTEGER, -- Maximum months penalty applies (NULL = unlimited)
    description TEXT,
    effective_date_start DATE NOT NULL,
    effective_date_end DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Insert default penalty configurations
INSERT INTO penalty_configuration (penalty_type, rate_monthly, max_months, description, effective_date_start) VALUES
    ('late_filing', 0.045, 5, 'Late Filing Penalty - 4.5% per month, maximum 5 months', '2000-01-01'),
    ('late_payment', 0.005, 50, 'Late Payment Penalty - 0.5% per month, maximum 50 months', '2000-01-01')
ON CONFLICT DO NOTHING;

-- Insert sample IRS interest rates (2020-2025)
-- These should be updated with actual IRS rates
INSERT INTO irs_interest_rates (year, quarter, rate_annual, quarter_tag, effective_date_start, effective_date_end) VALUES
    (2021, 1, 0.03, '2021-Q1', '2021-01-01', '2021-03-31'),
    (2021, 2, 0.03, '2021-Q2', '2021-04-01', '2021-06-30'),
    (2021, 3, 0.03, '2021-Q3', '2021-07-01', '2021-09-30'),
    (2021, 4, 0.03, '2021-Q4', '2021-10-01', '2021-12-31'),
    (2022, 1, 0.03, '2022-Q1', '2022-01-01', '2022-03-31'),
    (2022, 2, 0.04, '2022-Q2', '2022-04-01', '2022-06-30'),
    (2022, 3, 0.05, '2022-Q3', '2022-07-01', '2022-09-30'),
    (2022, 4, 0.06, '2022-Q4', '2022-10-01', '2022-12-31'),
    (2023, 1, 0.07, '2023-Q1', '2023-01-01', '2023-03-31'),
    (2023, 2, 0.07, '2023-Q2', '2023-04-01', '2023-06-30'),
    (2023, 3, 0.07, '2023-Q3', '2023-07-01', '2023-09-30'),
    (2023, 4, 0.08, '2023-Q4', '2023-10-01', '2023-12-31'),
    (2024, 1, 0.08, '2024-Q1', '2024-01-01', '2024-03-31'),
    (2024, 2, 0.08, '2024-Q2', '2024-04-01', '2024-06-30'),
    (2024, 3, 0.08, '2024-Q3', '2024-07-01', '2024-09-30'),
    (2024, 4, 0.08, '2024-Q4', '2024-10-01', '2024-12-31'),
    (2025, 1, 0.07, '2025-Q1', '2025-01-01', '2025-03-31'),
    (2025, 2, 0.07, '2025-Q2', '2025-04-01', '2025-06-30'),
    (2025, 3, 0.07, '2025-Q3', '2025-07-01', '2025-09-30'),
    (2025, 4, 0.07, '2025-Q4', '2025-10-01', '2025-12-31')
ON CONFLICT DO NOTHING;

-- Function to get interest rate for a given date
CREATE OR REPLACE FUNCTION get_interest_rate_for_date(target_date DATE)
RETURNS DECIMAL(5, 4) AS $$
DECLARE
    rate DECIMAL(5, 4);
    year_val INTEGER;
    quarter_val INTEGER;
BEGIN
    year_val := EXTRACT(YEAR FROM target_date);
    quarter_val := EXTRACT(QUARTER FROM target_date);
    
    SELECT rate_annual INTO rate
    FROM irs_interest_rates
    WHERE year = year_val AND quarter = quarter_val
    LIMIT 1;
    
    -- If no rate found, return default 8%
    IF rate IS NULL THEN
        RETURN 0.08;
    END IF;
    
    RETURN rate;
END;
$$ LANGUAGE plpgsql;

-- Function to get quarter tag for a given date
CREATE OR REPLACE FUNCTION get_quarter_tag_for_date(target_date DATE)
RETURNS TEXT AS $$
DECLARE
    tag TEXT;
    year_val INTEGER;
    quarter_val INTEGER;
BEGIN
    year_val := EXTRACT(YEAR FROM target_date);
    quarter_val := EXTRACT(QUARTER FROM target_date);
    
    SELECT quarter_tag INTO tag
    FROM irs_interest_rates
    WHERE year = year_val AND quarter = quarter_val
    LIMIT 1;
    
    -- If no tag found, construct it
    IF tag IS NULL THEN
        RETURN year_val || '-Q' || quarter_val;
    END IF;
    
    RETURN tag;
END;
$$ LANGUAGE plpgsql;

-- Add comments
COMMENT ON TABLE interest_penalty_monthly_schedule IS 'Monthly breakdown of interest, penalties, and balances for each tax year';
COMMENT ON TABLE interest_penalty_daily_schedule IS 'Daily breakdown of interest, penalties, and balances for each tax year';
COMMENT ON TABLE irs_interest_rates IS 'IRS quarterly interest rates by year and quarter';
COMMENT ON TABLE penalty_configuration IS 'Penalty rates and rules (late filing, late payment, etc.)';

