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
