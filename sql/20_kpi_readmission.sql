USE PayerPulse;
GO

/* ===== One row per inpatient stay, with the member's next admission =====
   - a stay is an inpatient claim (header = segment 1) that has both an admission and a discharge date
   - next admission = the member's next stay ordered by admission date (LEAD)
   - days_to_next_admit < 0 means the next stay overlaps this one (a data quality signal, not a readmission) */
CREATE OR ALTER VIEW dw.v_inpatient_stay AS
WITH s AS (
    SELECT c.claim_key, c.beneficiary_key, c.claim_id, c.drg_key,
           CONVERT(date, CAST(c.admit_date_key AS char(8)), 112)     AS admit_date,
           CONVERT(date, CAST(c.discharge_date_key AS char(8)), 112) AS discharge_date,
           c.los_days, c.medicare_paid_amt
    FROM dw.fact_claim c
    WHERE c.claim_type = 'INPATIENT' AND c.admit_date_key IS NOT NULL AND c.discharge_date_key IS NOT NULL
), n AS (
    SELECT s.*,
           LEAD(s.claim_key)  OVER (PARTITION BY s.beneficiary_key ORDER BY s.admit_date, s.discharge_date, s.claim_key) AS next_claim_key,
           LEAD(s.admit_date) OVER (PARTITION BY s.beneficiary_key ORDER BY s.admit_date, s.discharge_date, s.claim_key) AS next_admit_date
    FROM s
)
SELECT n.claim_key, n.beneficiary_key, n.claim_id, n.drg_key, n.admit_date, n.discharge_date, n.los_days,
       n.medicare_paid_amt, n.next_claim_key, n.next_admit_date,
       DATEDIFF(day, n.discharge_date, n.next_admit_date) AS days_to_next_admit
FROM n;
GO

/* ===== 30-day all-cause readmission rate (simplified CMS-style) =====
   Index discharge: an inpatient stay discharged in the year, for a member with inpatient exposure that year,
   who was alive after discharge, and discharged on or before 2010-12-01 (so a full 30-day follow-up exists).
   Readmission: the member's next admission starts 1-30 days after the index discharge.
   Not available in DE-SynPUF (so not applied): discharge status, transfers, planned-readmission rules. */
CREATE OR ALTER VIEW dw.v_kpi_readmission AS
SELECT YEAR(st.discharge_date) AS coverage_year,
       COUNT_BIG(*) AS index_discharges,
       SUM(CASE WHEN st.days_to_next_admit BETWEEN 1 AND 30 THEN 1 ELSE 0 END) AS readmissions_30d,
       CAST(100.0 * SUM(CASE WHEN st.days_to_next_admit BETWEEN 1 AND 30 THEN 1 ELSE 0 END)
            / NULLIF(COUNT_BIG(*), 0) AS DECIMAL(6,2)) AS readmission_rate_pct
FROM dw.v_inpatient_stay st
JOIN dw.dim_beneficiary b ON b.beneficiary_key = st.beneficiary_key
JOIN dw.v_member_exposure e
  ON e.beneficiary_key = st.beneficiary_key AND e.coverage_year = YEAR(st.discharge_date)
WHERE e.ip_member_months > 0
  AND st.discharge_date <= '20101201'
  AND (b.death_date IS NULL OR b.death_date > st.discharge_date)
GROUP BY YEAR(st.discharge_date);
GO

USE PayerPulse;

SELECT * INTO #stay FROM dw.v_inpatient_stay;
CREATE CLUSTERED INDEX ix_stay ON #stay (beneficiary_key, admit_date);

-- 1) Shape of the gaps between a stay and the member's next admission
SELECT COUNT(*) AS stays,
       SUM(CASE WHEN next_admit_date IS NULL THEN 1 ELSE 0 END)           AS no_next_admission,
       SUM(CASE WHEN days_to_next_admit < 0 THEN 1 ELSE 0 END)            AS overlapping_next,
       SUM(CASE WHEN days_to_next_admit = 0 THEN 1 ELSE 0 END)            AS same_day_next,
       SUM(CASE WHEN days_to_next_admit BETWEEN 1 AND 30 THEN 1 ELSE 0 END)  AS within_30_days,
       SUM(CASE WHEN days_to_next_admit BETWEEN 31 AND 90 THEN 1 ELSE 0 END) AS days_31_to_90,
       SUM(CASE WHEN days_to_next_admit > 90 THEN 1 ELSE 0 END)           AS over_90_days
FROM #stay;                                           -- stays should be 66,705

-- 2) The KPI
SELECT * FROM dw.v_kpi_readmission ORDER BY coverage_year;

-- 3) Independent method: stays with ANY admission 1-30 days after discharge (no reliance on LEAD)
--    Compare with within_30_days above: a higher number here means overlapping stays hide real readmissions.
SELECT COUNT(*) AS stays_with_any_admission_1_to_30_days_later
FROM #stay a
WHERE EXISTS (SELECT 1 FROM #stay b
              WHERE b.beneficiary_key = a.beneficiary_key
                AND b.admit_date > a.discharge_date
                AND b.admit_date <= DATEADD(day, 30, a.discharge_date));

-- 4) Ten real examples to read by eye
SELECT TOP 10 a.beneficiary_key, a.claim_id AS index_claim, a.admit_date AS index_admit, a.discharge_date AS index_discharge,
       n.claim_id AS next_claim, n.admit_date AS next_admit, a.days_to_next_admit
FROM #stay a
JOIN #stay n ON n.claim_key = a.next_claim_key
WHERE a.days_to_next_admit BETWEEN 1 AND 30
ORDER BY a.beneficiary_key, a.discharge_date;

DROP TABLE #stay;