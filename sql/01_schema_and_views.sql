DROP DATABASE IF EXISTS hmda_cra_portfolio;
CREATE DATABASE hmda_cra_portfolio;
USE hmda_cra_portfolio;

CREATE TABLE dim_calendar (
    date_key INT PRIMARY KEY,
    full_date DATE NOT NULL,
    year_num INT,
    quarter_num INT,
    month_num INT,
    month_name VARCHAR(20)
);

CREATE TABLE dim_census_tracts (
    tract_id VARCHAR(11) PRIMARY KEY,
    state_code CHAR(2),
    county_name VARCHAR(50),
    income_level ENUM('Low', 'Moderate', 'Middle', 'Upper'),
    minority_population_pct DECIMAL(5,2),
    is_distressed TINYINT(1) DEFAULT 0
);

CREATE TABLE dim_lenders (
    lender_id INT PRIMARY KEY,
    lender_name VARCHAR(100),
    lender_type VARCHAR(50)
);

CREATE TABLE dim_applicants (
    applicant_id INT PRIMARY KEY,
    ethnicity VARCHAR(50),
    race VARCHAR(50),
    sex VARCHAR(20),
    age_band VARCHAR(20),
    credit_score_band VARCHAR(20)
);

CREATE TABLE fact_loans (
    loan_id INT PRIMARY KEY,
    record_id VARCHAR(20),
    date_key INT,
    reporting_quarter VARCHAR(10),
    tract_id VARCHAR(11),
    raw_census_tract VARCHAR(20),
    lender_id INT,
    applicant_id INT,
    source_module VARCHAR(30),
    loan_type VARCHAR(30),
    loan_purpose VARCHAR(30),
    loan_amount DECIMAL(12,2),
    applicant_income DECIMAL(12,2),
    action_taken VARCHAR(30),
    denial_reason VARCHAR(50),
    validation_status VARCHAR(10),
    edit_code VARCHAR(30),
    FOREIGN KEY (date_key) REFERENCES dim_calendar(date_key),
    FOREIGN KEY (tract_id) REFERENCES dim_census_tracts(tract_id),
    FOREIGN KEY (lender_id) REFERENCES dim_lenders(lender_id),
    FOREIGN KEY (applicant_id) REFERENCES dim_applicants(applicant_id)
);

-- Populate dim_calendar (2025-01-01 to 2026-12-31)
SET @@cte_max_recursion_depth = 1000;
INSERT INTO dim_calendar (date_key, full_date, year_num, quarter_num, month_num, month_name)
WITH RECURSIVE dates AS (
    SELECT DATE('2025-01-01') AS dt
    UNION ALL
    SELECT DATE_ADD(dt, INTERVAL 1 DAY) FROM dates WHERE dt < '2026-12-31'
)
SELECT DATE_FORMAT(dt, '%Y%m%d'), dt, YEAR(dt), QUARTER(dt), MONTH(dt), MONTHNAME(dt)
FROM dates;

-- View 1: Executive Lending Summary
CREATE OR REPLACE VIEW vw_lending_summary AS
SELECT
    c.year_num, c.quarter_num, c.month_name,
    t.state_code, t.income_level AS tract_income_level,
    l.loan_type,
    COUNT(*) AS total_applications,
    SUM(CASE WHEN l.action_taken = 'Originated' THEN 1 ELSE 0 END) AS originated_loans,
    SUM(CASE WHEN l.action_taken = 'Denied' THEN 1 ELSE 0 END) AS denied_loans,
    ROUND(AVG(l.loan_amount), 2) AS avg_loan_amount
FROM fact_loans l
JOIN dim_calendar c ON l.date_key = c.date_key
JOIN dim_census_tracts t ON l.tract_id = t.tract_id
GROUP BY c.year_num, c.quarter_num, c.month_name, t.state_code, t.income_level, l.loan_type;

-- View 2: Denial Rates & Fair Lending Disparity
CREATE OR REPLACE VIEW vw_denial_rates_by_tract AS
SELECT
    t.tract_id, t.county_name, t.income_level, t.minority_population_pct,
    a.race,
    COUNT(*) AS total_apps,
    SUM(CASE WHEN l.action_taken = 'Denied' THEN 1 ELSE 0 END) AS denied_apps,
    COALESCE(NULLIF(l.denial_reason, ''), 'Not Applicable / Missing') AS clean_denial_reason
FROM fact_loans l
JOIN dim_census_tracts t ON l.tract_id = t.tract_id
JOIN dim_applicants a ON l.applicant_id = a.applicant_id
GROUP BY t.tract_id, t.county_name, t.income_level, t.minority_population_pct, a.race, clean_denial_reason;

-- View 3: RCA Defect Clusters (Mirrors the Power Query logic in SQL)
CREATE OR REPLACE VIEW vw_defect_clusters AS
SELECT
    edit_code,
    source_module,
    CASE
        WHEN raw_census_tract IS NULL OR raw_census_tract IN ('', 'NA') THEN 'Missing_or_NA'
        WHEN raw_census_tract = '00000000000' THEN 'All_Zeros_Sentinel'
        WHEN CHAR_LENGTH(raw_census_tract) <> 11 THEN CONCAT('Invalid_Length_', CHAR_LENGTH(raw_census_tract))
        WHEN raw_census_tract NOT REGEXP '^[0-9]{11}$' THEN 'Non_Numeric_Chars'
        ELSE 'Valid_11_Digit_FIPS'
    END AS tract_pattern_flag,
    CASE
        WHEN edit_code = 'E042_TRACT_FORMAT' AND source_module = 'Legacy_Batch_v2' THEN 'Legacy_Extractor_ZeroStrip_or_Truncation'
        WHEN edit_code = 'E042_TRACT_FORMAT' AND source_module = 'API_Gateway' THEN 'API_Input_Sanitization_Gap'
        WHEN edit_code = 'V19_JUMBO_CRA_FLAG' THEN 'CRA_Threshold_Mapping_Mismatch'
        ELSE 'Unclassified_Defect'
    END AS suspected_root_cause,
    COUNT(*) AS defect_count
FROM fact_loans
WHERE validation_status = 'FAIL'
GROUP BY edit_code, source_module, tract_pattern_flag, suspected_root_cause;
