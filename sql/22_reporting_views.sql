USE PayerPulse;
GO

/* ===== Reporting layer: small, pre-aggregated views for Power BI (schema rpt) =====
   Power BI imports these instead of the 5.6M-row claim table, which keeps the report fast and the laptop happy.
   The KPI definitions live in the dw.v_kpi_* views; nothing is re-defined here. */
IF SCHEMA_ID(N'rpt') IS NULL EXEC(N'CREATE SCHEMA rpt');
GO

/* ---- KPI scorecard: one row per year ---- */
CREATE OR ALTER VIEW rpt.v_kpi_summary AS
WITH p AS (
    SELECT coverage_year,
           MAX(CASE WHEN service_category = 'TOTAL MEDICAL (IP+OP+CARRIER)' THEN pmpm END) AS pmpm_total_medical,
           MAX(CASE WHEN service_category = 'INPATIENT'  THEN pmpm END) AS pmpm_inpatient,
           MAX(CASE WHEN service_category = 'OUTPATIENT' THEN pmpm END) AS pmpm_outpatient,
           MAX(CASE WHEN service_category = 'CARRIER'    THEN pmpm END) AS pmpm_carrier,
           MAX(CASE WHEN service_category = 'PART D RX'  THEN pmpm END) AS pmpm_rx
    FROM dw.v_kpi_pmpm
    GROUP BY coverage_year
)
SELECT u.coverage_year, h.members, u.admissions, u.admits_per_1000, u.avg_los_days,
       r.index_discharges, r.readmission_rate_pct, h.high_cost_share_pct,
       p.pmpm_total_medical, p.pmpm_inpatient, p.pmpm_outpatient, p.pmpm_carrier, p.pmpm_rx
FROM dw.v_kpi_utilization u
JOIN dw.v_kpi_readmission r ON r.coverage_year = u.coverage_year
JOIN dw.v_kpi_high_cost   h ON h.coverage_year = u.coverage_year
JOIN p ON p.coverage_year = u.coverage_year;
GO

/* ---- Claims and Medicare paid by month and claim type (all dated claims, not exposure-aligned) ---- */
CREATE OR ALTER VIEW rpt.v_claims_monthly AS
SELECT d.year_month, d.calendar_year, d.calendar_month, c.claim_type,
       COUNT_BIG(*) AS claims, CAST(SUM(c.medicare_paid_amt) AS DECIMAL(18,2)) AS medicare_paid
FROM dw.fact_claim c
JOIN dw.dim_date d ON d.date_key = c.thru_date_key
GROUP BY d.year_month, d.calendar_year, d.calendar_month, c.claim_type;
GO

/* ---- Readmissions by DRG (placeholder DRG excluded) ---- */
CREATE OR ALTER VIEW rpt.v_readmission_by_drg AS
SELECT s.discharge_year AS coverage_year, g.drg_code,
       COUNT_BIG(*) AS index_discharges,
       SUM(CAST(s.readmit_30d AS int)) AS readmissions_30d,
       CAST(100.0 * SUM(CAST(s.readmit_30d AS int)) / COUNT_BIG(*) AS DECIMAL(6,2)) AS readmission_rate_pct,
       CAST(AVG(CAST(s.los_days AS float)) AS DECIMAL(6,2)) AS avg_los_days,
       CAST(AVG(s.medicare_paid_amt) AS DECIMAL(12,2)) AS avg_medicare_paid
FROM dw.fact_inpatient_stay s
JOIN dw.dim_drg g ON g.drg_key = s.drg_key
WHERE s.is_index_eligible = 1 AND g.is_placeholder = 0
GROUP BY s.discharge_year, g.drg_code;
GO

/* ---- Readmissions by quarter ---- */
CREATE OR ALTER VIEW rpt.v_readmission_by_quarter AS
SELECT discharge_year AS coverage_year, DATEPART(quarter, discharge_date) AS quarter_no,
       CONCAT(discharge_year, '-Q', DATEPART(quarter, discharge_date)) AS year_quarter,
       COUNT_BIG(*) AS index_discharges,
       SUM(CAST(readmit_30d AS int)) AS readmissions_30d,
       CAST(100.0 * SUM(CAST(readmit_30d AS int)) / COUNT_BIG(*) AS DECIMAL(6,2)) AS readmission_rate_pct
FROM dw.fact_inpatient_stay
WHERE is_index_eligible = 1
GROUP BY discharge_year, DATEPART(quarter, discharge_date);
GO

/* ---- Chronic condition prevalence by year, sex and age band ---- */
CREATE OR ALTER VIEW rpt.v_prevalence_by_demo AS
SELECT e.coverage_year, e.sex_desc, ab.age_band, c.condition,
       COUNT(c.flag) AS members, SUM(CAST(c.flag AS int)) AS members_with_condition
FROM dw.v_member_exposure e
CROSS APPLY (SELECT CASE WHEN e.age_in_year < 65 THEN '<65'
                         WHEN e.age_in_year < 75 THEN '65-74'
                         WHEN e.age_in_year < 85 THEN '75-84'
                         ELSE '85+' END AS age_band) ab
CROSS APPLY (VALUES
    ('Alzheimer / dementia',   e.has_alzheimers),
    ('Heart failure',          e.has_chf),
    ('Chronic kidney disease', e.has_ckd),
    ('Cancer',                 e.has_cancer),
    ('COPD',                   e.has_copd),
    ('Depression',             e.has_depression),
    ('Diabetes',               e.has_diabetes),
    ('Ischemic heart disease', e.has_ihd),
    ('Osteoporosis',           e.has_osteoporosis),
    ('RA / osteoarthritis',    e.has_ra_oa),
    ('Stroke / TIA',           e.has_stroke_tia)
) c(condition, flag)
WHERE e.ip_member_months > 0 OR e.opcar_member_months > 0
GROUP BY e.coverage_year, e.sex_desc, ab.age_band, c.condition;
GO

USE PayerPulse;

SELECT * FROM rpt.v_kpi_summary ORDER BY coverage_year;

-- Claims by month: expect 5,587,577 claims and 1,277,996,260.00 paid (all dated claims; the 278 undated claims are excluded)
SELECT COUNT(*) AS month_rows, MIN(year_month) AS first_month, MAX(year_month) AS last_month,
       SUM(claims) AS claims, SUM(medicare_paid) AS medicare_paid
FROM rpt.v_claims_monthly;

-- Readmissions by quarter: expect 65,916 index discharges and 6,712 readmissions (4,224 + 1,907 + 581)
SELECT SUM(index_discharges) AS index_discharges, SUM(readmissions_30d) AS readmissions FROM rpt.v_readmission_by_quarter;

-- DRG view: index discharges are slightly below 65,916 because placeholder-DRG stays are excluded
SELECT COUNT(*) AS drg_year_rows, SUM(index_discharges) AS index_discharges FROM rpt.v_readmission_by_drg;

-- Prevalence view: 2008 heart-failure denominator should be 111,676 (the same as dw.v_kpi_chronic_prevalence)
SELECT SUM(members) AS members, SUM(members_with_condition) AS with_condition
FROM rpt.v_prevalence_by_demo WHERE coverage_year = 2008 AND condition = 'Heart failure';