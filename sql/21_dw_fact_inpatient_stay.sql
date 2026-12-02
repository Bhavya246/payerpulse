USE PayerPulse;
GO

/* ===== dw.fact_inpatient_stay: one row per inpatient stay, with robust readmission flags =====
   Replaces the LEAD-based view in script 20, which undercounted readmissions (6,421 vs 6,758 verified by an
   independent EXISTS check) because overlapping stays pushed the real next admission out of the "next row" slot.

   Grain: one inpatient claim (header = segment 1) that has both an admission and a discharge date.

   readmit_30d          1 if the member has ANY admission strictly after this discharge and within 30 days of it
                        (equivalent to "the first admission after discharge is 1-30 days later"). Set for every stay,
                        independent of index eligibility.
   next_admit_date      earliest admission strictly after this discharge (NULL if none)
   days_to_next_admit   days from this discharge to next_admit_date
   is_index_eligible    1 if the stay can be a readmission-rate denominator row:
                          - member has inpatient exposure (Part A months alive) in the discharge year
                          - member alive after discharge
                          - discharged on or before 2010-12-01 (a full 30-day follow-up exists)
   has_overlapping_stay 1 if another stay of the same member overlaps this one in time (rule VAL14)

   Re-runnable: drops and rebuilds the table. v_kpi_readmission is rebuilt at the end. */

IF OBJECT_ID(N'dw.v_kpi_readmission', N'V') IS NOT NULL DROP VIEW dw.v_kpi_readmission;
IF OBJECT_ID(N'dw.fact_inpatient_stay', N'U') IS NOT NULL DROP TABLE dw.fact_inpatient_stay;
GO

CREATE TABLE dw.fact_inpatient_stay (
    claim_key            BIGINT        NOT NULL,
    beneficiary_key      INT           NOT NULL,
    claim_id             VARCHAR(20)   NOT NULL,
    drg_key              INT           NULL,
    admit_date           DATE          NOT NULL,
    discharge_date       DATE          NOT NULL,
    discharge_year       SMALLINT      NOT NULL,
    los_days             SMALLINT      NULL,
    medicare_paid_amt    DECIMAL(14,2) NULL,
    next_admit_date      DATE          NULL,
    days_to_next_admit   INT           NULL,
    readmit_30d          BIT           NOT NULL,
    is_index_eligible    BIT           NOT NULL,
    has_overlapping_stay BIT           NOT NULL,
    CONSTRAINT PK_fact_inpatient_stay PRIMARY KEY CLUSTERED (claim_key)
);
GO

/* stays: the base set, held in a temp table with an index so the self-lookups below are cheap */
SELECT c.claim_key, c.beneficiary_key, c.claim_id, c.drg_key,
       CONVERT(date, CAST(c.admit_date_key AS char(8)), 112)     AS admit_date,
       CONVERT(date, CAST(c.discharge_date_key AS char(8)), 112) AS discharge_date,
       c.los_days, c.medicare_paid_amt
INTO #stay
FROM dw.fact_claim c
WHERE c.claim_type = 'INPATIENT' AND c.admit_date_key IS NOT NULL AND c.discharge_date_key IS NOT NULL;

CREATE CLUSTERED INDEX ix_stay ON #stay (beneficiary_key, admit_date);

INSERT INTO dw.fact_inpatient_stay
    (claim_key, beneficiary_key, claim_id, drg_key, admit_date, discharge_date, discharge_year, los_days,
     medicare_paid_amt, next_admit_date, days_to_next_admit, readmit_30d, is_index_eligible, has_overlapping_stay)
SELECT s.claim_key, s.beneficiary_key, s.claim_id, s.drg_key, s.admit_date, s.discharge_date,
       YEAR(s.discharge_date), s.los_days, s.medicare_paid_amt,
       nx.next_admit_date,
       DATEDIFF(day, s.discharge_date, nx.next_admit_date),
       CASE WHEN nx.next_admit_date <= DATEADD(day, 30, s.discharge_date) THEN 1 ELSE 0 END,
       CASE WHEN EXISTS (SELECT 1 FROM dw.v_member_exposure e
                         WHERE e.beneficiary_key = s.beneficiary_key
                           AND e.coverage_year = YEAR(s.discharge_date)
                           AND e.ip_member_months > 0)
             AND s.discharge_date <= '20101201'
             AND (b.death_date IS NULL OR b.death_date > s.discharge_date)
            THEN 1 ELSE 0 END,
       CASE WHEN EXISTS (SELECT 1 FROM #stay o
                         WHERE o.beneficiary_key = s.beneficiary_key
                           AND o.claim_key <> s.claim_key
                           AND o.admit_date < s.discharge_date
                           AND s.admit_date < o.discharge_date)
            THEN 1 ELSE 0 END
FROM #stay s
JOIN dw.dim_beneficiary b ON b.beneficiary_key = s.beneficiary_key
OUTER APPLY (SELECT MIN(o.admit_date) AS next_admit_date
             FROM #stay o
             WHERE o.beneficiary_key = s.beneficiary_key
               AND o.admit_date > s.discharge_date) nx;

DROP TABLE #stay;
GO

/* 30-day all-cause readmission rate (simplified CMS-style).
   Not available in DE-SynPUF, so not applied: discharge status, transfers, planned-readmission rules. */
CREATE VIEW dw.v_kpi_readmission AS
SELECT discharge_year AS coverage_year,
       COUNT_BIG(*) AS index_discharges,
       SUM(CAST(readmit_30d AS int)) AS readmissions_30d,
       CAST(100.0 * SUM(CAST(readmit_30d AS int)) / NULLIF(COUNT_BIG(*), 0) AS DECIMAL(6,2)) AS readmission_rate_pct
FROM dw.fact_inpatient_stay
WHERE is_index_eligible = 1
GROUP BY discharge_year;
GO

/* ---------- checks (expected: 66,705 stays; 65,916 index-eligible; 6,758 readmit_30d; 3,544 overlapping) ---------- */
SELECT COUNT(*) AS stays,
       SUM(CAST(is_index_eligible AS int))    AS index_eligible,
       SUM(CAST(readmit_30d AS int))          AS readmit_30d,
       SUM(CAST(has_overlapping_stay AS int)) AS overlapping
FROM dw.fact_inpatient_stay;

SELECT * FROM dw.v_kpi_readmission ORDER BY coverage_year;   -- 2008 should be 15.51%
GO
