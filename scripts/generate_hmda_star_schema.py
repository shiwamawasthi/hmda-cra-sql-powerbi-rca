import csv
import os
import random
from datetime import date, timedelta

random.seed(42)

# Output folder matching your unified workspace
OUT_DIR = "data"
os.makedirs(OUT_DIR, exist_ok=True)

# ---------------------------------------------------------
# 1. Dimension: Census Tracts (dim_census_tracts.csv)
# ---------------------------------------------------------
tracts = [
    ("48201223100", "TX", "Harris County", "Low", 78.50, 1),
    ("06037207301", "CA", "Los Angeles County", "Moderate", 64.20, 0),
    ("17031839100", "IL", "Cook County", "Middle", 42.10, 0),
    ("36061014200", "NY", "New York County", "Upper", 28.40, 0),
    ("53033005302", "WA", "King County", "Middle", 35.80, 0),
]

with open(
    os.path.join(OUT_DIR, "dim_census_tracts.csv"),
    "w",
    newline="",
    encoding="utf-8",
) as f:
    writer = csv.writer(f)
    writer.writerow([
        "tract_id",
        "state_code",
        "county_name",
        "income_level",
        "minority_population_pct",
        "is_distressed",
    ])
    writer.writerows(tracts)

# ---------------------------------------------------------
# 2. Dimension: Lenders (dim_lenders.csv)
# ---------------------------------------------------------
lenders = [
    (1, "Meridian National Bank", "National Bank"),
    (2, "Heartland Community CU", "Credit Union"),
    (3, "Summit Mortgage Corp", "Independent Mortgage"),
    (4, "Pacific Coast Savings", "State Savings Bank"),
]

with open(
    os.path.join(OUT_DIR, "dim_lenders.csv"),
    "w",
    newline="",
    encoding="utf-8",
) as f:
    writer = csv.writer(f)
    writer.writerow(["lender_id", "lender_name", "lender_type"])
    writer.writerows(lenders)

# ---------------------------------------------------------
# 3. Dimension: Applicants (dim_applicants.csv)
# ---------------------------------------------------------
ethnicities = ["Hispanic or Latino", "Not Hispanic or Latino", "Not Provided"]
races = [
    "White",
    "Black or African American",
    "Asian",
    "American Indian or Alaska Native",
    "Race Not Available",
]
sexes = ["Male", "Female", "Joint", "Not Provided"]
age_bands = ["25-34", "35-44", "45-54", "55-64", "65+"]
credit_bands = ["<620", "620-679", "680-739", "740+"]

NUM_APPLICANTS = 5000
applicants = []
for app_id in range(1, NUM_APPLICANTS + 1):
    applicants.append([
        app_id,
        random.choices(ethnicities, weights=[0.24, 0.68, 0.08])[0],
        random.choices(races, weights=[0.52, 0.18, 0.14, 0.04, 0.12])[0],
        random.choices(sexes, weights=[0.38, 0.34, 0.22, 0.06])[0],
        random.choice(age_bands),
        random.choices(credit_bands, weights=[0.12, 0.22, 0.34, 0.32])[0],
    ])

with open(
    os.path.join(OUT_DIR, "dim_applicants.csv"),
    "w",
    newline="",
    encoding="utf-8",
) as f:
    writer = csv.writer(f)
    writer.writerow([
        "applicant_id",
        "ethnicity",
        "race",
        "sex",
        "age_band",
        "credit_score_band",
    ])
    writer.writerows(applicants)

# ---------------------------------------------------------
# 4. Fact Table: Loan Applications (fact_loans.csv)
#    Includes planted E042_TRACT_FORMAT & V19_JUMBO_CRA_FLAG
# ---------------------------------------------------------
modules = ["LOS_Import", "Legacy_Batch_v2", "API_Gateway"]
loan_types = ["Conventional", "FHA", "VA"]
loan_purposes = ["Purchase", "Refinance", "Home Improvement"]
denial_reasons = [
    "Debt-to-Income Ratio",
    "Credit History",
    "Collateral",
    "Insufficient Cash",
    "Incomplete Application",
]

# Date range aligned with dim_calendar (2025-01-01 to 2026-09-30)
start_date = date(2025, 1, 1)
end_date = date(2026, 9, 30)
date_span = (end_date - start_date).days

valid_tract_ids = [t[0] for t in tracts]
NUM_LOANS = 15000

fact_rows = []
for i in range(1, NUM_LOANS + 1):
    record_id = f"LN-{100000 + i}"
    rand_dt = start_date + timedelta(days=random.randint(0, date_span))
    date_key = int(rand_dt.strftime("%Y%m%d"))
    reporting_quarter = f"{rand_dt.year}-Q{(rand_dt.month - 1) // 3 + 1}"

    module = random.choices(modules, weights=[0.50, 0.25, 0.25])[0]
    tract_fk = random.choice(valid_tract_ids)
    raw_tract = tract_fk  # Valid by default; overwritten below for planted defects
    lender_id = random.choice(lenders)[0]
    applicant_id = random.randint(1, NUM_APPLICANTS)

    loan_type = random.choices(loan_types, weights=[0.68, 0.22, 0.10])[0]
    loan_purpose = random.choices(loan_purposes, weights=[0.58, 0.30, 0.12])[0]
    loan_amount = random.randint(80, 950) * 1000
    applicant_income = random.randint(35, 240) * 1000

    # Lending decision logic (slightly higher denial rate in Low/Moderate tracts for realistic storytelling)
    is_lmi = tract_fk in ("48201223100", "06037207301")
    denial_prob = 0.26 if is_lmi else 0.14
    roll = random.random()
    if roll < denial_prob:
        action_taken = "Denied"
        # Occasional missing denial reason for data quality check
        denial_reason = (
            "" if random.random() < 0.04 else random.choice(denial_reasons)
        )
    elif roll < denial_prob + 0.10:
        action_taken = "Withdrawn"
        denial_reason = ""
    else:
        action_taken = "Originated"
        denial_reason = ""

    validation_status = "PASS"
    edit_code = ""

    # Defect Pattern 1: Legacy_Batch_v2 strips leading zeros or truncates 11-digit Census tracts
    if module == "Legacy_Batch_v2" and random.random() < 0.28:
        raw_tract = random.choice(
            ["6037207301", "48201223", "NA", "00000000000"]
        )
        validation_status = "FAIL"
        edit_code = "E042_TRACT_FORMAT"

    # Defect Pattern 2: API_Gateway sends non-numeric characters in Census tract occasionally
    elif module == "API_Gateway" and random.random() < 0.06:
        raw_tract = "48201-2231A"
        validation_status = "FAIL"
        edit_code = "E042_TRACT_FORMAT"

    # Defect Pattern 3: High loan amount threshold rule failure in LOS_Import
    elif module == "LOS_Import" and loan_amount > 850000 and random.random() < 0.18:
        validation_status = "FAIL"
        edit_code = "V19_JUMBO_CRA_FLAG"

    fact_rows.append([
        i,
        record_id,
        date_key,
        reporting_quarter,
        tract_fk,
        raw_tract,
        lender_id,
        applicant_id,
        module,
        loan_type,
        loan_purpose,
        loan_amount,
        applicant_income,
        action_taken,
        denial_reason,
        validation_status,
        edit_code,
    ])

with open(
    os.path.join(OUT_DIR, "fact_loans.csv"), "w", newline="", encoding="utf-8"
) as f:
    writer = csv.writer(f)
    writer.writerow([
        "loan_id",
        "record_id",
        "date_key",
        "reporting_quarter",
        "tract_id",
        "raw_census_tract",
        "lender_id",
        "applicant_id",
        "source_module",
        "loan_type",
        "loan_purpose",
        "loan_amount",
        "applicant_income",
        "action_taken",
        "denial_reason",
        "validation_status",
        "edit_code",
    ])
    writer.writerows(fact_rows)

print(f"Done! Generated 4 Star Schema CSVs in './{OUT_DIR}/':")
print(
    f" - dim_census_tracts.csv ({len(tracts)} rows)\n"
    f" - dim_lenders.csv ({len(lenders)} rows)\n"
    f" - dim_applicants.csv ({len(applicants)} rows)\n"
    f" - fact_loans.csv ({len(fact_rows)} rows)"
)
