# HMDA / CRA Lending Compliance & Root Cause Analysis (SQL + Power BI)

An end-to-end **SQL-to-Power BI** analytics portfolio project built on a synthetic **15,000-application HMDA/CRA mortgage dataset** (2025–2026). This project demonstrates **star-schema data modeling**, **reusable DAX KPI engineering**, **Fair Lending disparity analysis**, and **record-level validation defect Root Cause Analysis (RCA)**.

> **Data Note:** All records, lender names, and validation failures in this repository are **100% synthetic** and generated for demonstration and compliance analytics modeling. No real customer, institutional, or proprietary regulatory data is used.

---

## Executive Dashboard Previews

### 1. Executive Lending & Compliance Overview
Monitors portfolio volume, approval/denial funnel, Fair Lending disparities across tract income levels, lender outcomes, and quarterly defect trends.

![Executive Overview](assets/01_executive_overview.png)

### 2. Root Cause Analysis (RCA) & Defect Drill-Down
Isolates validation failures by edit code, lender, and quarter, with a row-level audit table exposing malformed `raw_census_tract` strings directly alongside clean reference `tract_id` values.

![RCA and Defect Drill-Down](assets/02_rca_defect_drilldown.png)

### 3. Star Schema Data Model
Clean **`1:*` single-direction** star schema connecting four dimension tables to the central `fact_loans` table, with SQL reporting views (`vw_*`) intentionally kept disconnected to avoid ambiguous filter paths or double-counting.

![Star Schema Model](assets/03_star_schema_model.png)

---

## Key Analytical Insights

| Metric | Portfolio Value | Business / Compliance Insight |
| :--- | :---: | :--- |
| **Total Applications** | **15,000** | 8 reporting quarters (`2025-Q1` to `2026-Q3`) across 4 lenders |
| **Approval Rate %** | **71.1%** | 10,668 originated loans |
| **Overall Denial Rate %** | **19.0%** | 2,847 denied loans |
| **LMI Denial Rate %** | **27.1%** | **+8.1 percentage points** higher denial rate in Low & Moderate Income tracts vs. portfolio average |
| **Total Validation Defects** | **1,455** | **9.70%** overall portfolio defect rate |
| **Primary Root Cause (`E042_TRACT_FORMAT`)** | **1,282** | Drives **88.1%** of all validation failures (malformed census tract strings such as `NA`, `00000000000`, `48201-2231A`, and truncated codes) |
| **Secondary Defect (`V19_JUMBO_CRA_FLAG`)** | **173** | Drives **11.9%** of validation failures |
| **Average Loan Amount** | **$516,057** | Calculated cleanly via numeric type enforcement on `fact_loans[loan_amount]` |

---

## Architecture & Technical Highlights

* **Data Layer (MySQL):**
  * Star schema DDL (`sql/01_schema_and_views.sql`) with `fact_loans` (15,000 rows), `dim_applicants` (5,000 rows), `dim_calendar` (730 rows), `dim_census_tracts`, and `dim_lenders`.
  * Three reporting/validation views exported as CSV snapshots (`vw_defect_clusters`, `vw_denial_rates_by_tract`, `vw_lending_summary`) to cross-check DAX KPIs against SQL outputs.
* **Data Modeling & Power Query:**
  * Enforced strict **Text** data typing for identifier keys (`tract_id`, `raw_census_tract`) to preserve leading zeros.
  * Resolved numeric aggregation errors by converting `loan_amount` to a numeric type in Power BI.
  * Engineered a **Power Query (M) conditional column (`income_level_sort`)** to sort `income_level` logically (`Low → Moderate → Middle → Upper`) while avoiding DAX circular dependency errors.
  * Validated `dim_calendar` as the official Date table for chronological reporting.
* **DAX Engineering (`_Measures` Table):**
  * 11 explicit, reusable DAX measures saved in [`sql/dax_measures.dax`](sql/dax_measures.dax) using `CALCULATE`, `DIVIDE` (zero-division protection), and cross-table filtering (`IN {"Low", "Moderate"}`).
* **UX & Reporting:**
  * Consistent executive color palette, pill-style **Page Navigator** buttons, cross-filtered KPI cards, and zero blank/null clutter in compliance slicers.

---

## Repository Structure

```text
hmda-cra-sql-powerbi-rca/
├── assets/
│   ├── 01_executive_overview.png
│   ├── 02_rca_defect_drilldown.png
│   └── 03_star_schema_model.png
├── data/
│   ├── dim_applicants.csv
│   ├── dim_calendar.csv
│   ├── dim_census_tracts.csv
│   ├── dim_lenders.csv
│   ├── fact_loans.csv
│   ├── vw_defect_clusters.csv
│   ├── vw_denial_rates_by_tract.csv
│   └── vw_lending_summary.csv
├── pbix/
│   └── hmda_cra_rca_demo.pbix
├── sql/
│   ├── 01_schema_and_views.sql
│   └── dax_measures.dax
└── README.md
```

---

## Interview Talking Points (BA / PO / Analytics)

1. **Why keep SQL `vw_*` views disconnected in Power BI?**
   * *Answer:* Pre-aggregated SQL views summarizing `fact_loans` create ambiguous filter paths and risk double-counting if wired to shared dimension tables. Keeping them standalone preserves a clean `1:*` star schema while allowing instant SQL-vs-DAX reconciliation.
2. **How did you fix the circular dependency when custom-sorting `income_level`?**
   * *Answer:* Creating `income_level_sort` as a DAX calculated column reading `income_level` and then setting `income_level` to sort by it creates a circular dependency. Moving the conditional column to Power Query (M) materializes it before the semantic model evaluates sort orders.
3. **What actionable recommendation does this dashboard support?**
   * *Answer:* Rather than fixing 1,455 defects one by one, fixing upstream input validation / geocoding standardization for **`E042_TRACT_FORMAT`** addresses **88.1% (1,282)** of all compliance failures in one remediation release.

---

## Author

**Shiwam Awasthi** — Senior Business Analyst / Technical Product Owner (Regulatory Compliance, Enterprise Data Platforms & Analytics)
