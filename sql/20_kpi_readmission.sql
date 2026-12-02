USE PayerPulse;
GO

/* ===== Readmission investigation: why the LEAD method was replaced (SUPERSEDED BY SCRIPT 21) =====
   This script is a record of the investigation. It creates NO permanent objects and is safe to run at any time.
   The production logic is in 21_dw_fact_inpatient_stay.sql (dw.fact_inpatient_stay, dw.v_kpi_readmission).

   First attempt: take each stay's NEXT row per member (LEAD, ordered by admission date) and call it a
   readmission when it starts 1-30 days after discharge. This undercounts, because when stays overlap the next
   row can be an overlapping stay (days_to_next_admit <= 0) that hides a genuine later admission.
   Independent check: EXISTS any admission 1-30 days after discharge, with no reliance on row order.
   Result: LEAD 6,421 vs EXISTS 6,758 stays with a readmission; script 21 uses the EXISTS logic. */

-- stays: inpatient claims (header = segment 1) with both an admission and a discharge date (expected 66,705)
WITH s AS (
    SELECT c.claim_key, c.beneficiary_key, c.claim_id,
           CONVERT(date, CAST(c.admit_date_key AS char(8)), 112)     AS admit_date,
           CONVERT(date, CAST(c.discharge_date_key AS char(8)), 112) AS discharge_date
    FROM dw.fact_claim c
    WHERE c.claim_type = 'INPATIENT' AND c.admit_date_key IS NOT NULL AND c.discharge_date_key IS NOT NULL
)
SELECT s.*,
       LEAD(s.claim_key)  OVER (PARTITION BY s.beneficiary_key ORDER BY s.admit_date, s.discharge_date, s.claim_key) AS next_claim_key,
       LEAD(s.admit_date) OVER (PARTITION BY s.beneficiary_key ORDER BY s.admit_date, s.discharge_date, s.claim_key) AS next_admit_date
INTO #stay
FROM s;

ALTER TABLE #stay ADD days_to_next_admit INT NULL;
GO
UPDATE #stay SET days_to_next_admit = DATEDIFF(day, discharge_date, next_admit_date);
CREATE CLUSTERED INDEX ix_stay ON #stay (beneficiary_key, admit_date);

-- 1) Shape of the gaps between a stay and the member's next row (LEAD)
SELECT COUNT(*) AS stays,
       SUM(CASE WHEN next_admit_date IS NULL THEN 1 ELSE 0 END)              AS no_next_admission,
       SUM(CASE WHEN days_to_next_admit < 0 THEN 1 ELSE 0 END)               AS overlapping_next,
       SUM(CASE WHEN days_to_next_admit = 0 THEN 1 ELSE 0 END)               AS same_day_next,
       SUM(CASE WHEN days_to_next_admit BETWEEN 1 AND 30 THEN 1 ELSE 0 END)  AS lead_within_30_days,   -- 6,421
       SUM(CASE WHEN days_to_next_admit BETWEEN 31 AND 90 THEN 1 ELSE 0 END) AS days_31_to_90,
       SUM(CASE WHEN days_to_next_admit > 90 THEN 1 ELSE 0 END)              AS over_90_days
FROM #stay;

-- 2) Independent method: stays with ANY admission 1-30 days after discharge (no reliance on row order)
SELECT COUNT(*) AS exists_within_30_days                 -- 6,758: the verified figure used by script 21
FROM #stay a
WHERE EXISTS (SELECT 1 FROM #stay b
              WHERE b.beneficiary_key = a.beneficiary_key
                AND b.admit_date > a.discharge_date
                AND b.admit_date <= DATEADD(day, 30, a.discharge_date));

-- 3) Ten real examples (LEAD pairs) to read by eye
SELECT TOP 10 a.beneficiary_key, a.claim_id AS index_claim, a.admit_date AS index_admit, a.discharge_date AS index_discharge,
       n.claim_id AS next_claim, n.admit_date AS next_admit, a.days_to_next_admit
FROM #stay a
JOIN #stay n ON n.claim_key = a.next_claim_key
WHERE a.days_to_next_admit BETWEEN 1 AND 30
ORDER BY a.beneficiary_key, a.discharge_date;

DROP TABLE #stay;
GO
