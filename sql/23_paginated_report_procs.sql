USE PayerPulse;
GO

/* ===== Stored procedures behind the paginated reports (schema rpt) =====
   Each report takes its data from one procedure. The procedures read the existing rpt views,
   so the numbers tie back to the Power BI model and the KPI views. */

/* ---- Report 1: readmission detail by DRG for one year ---- */
CREATE OR ALTER PROCEDURE rpt.usp_readmission_by_drg
    @coverage_year      int,
    @min_discharges     int = 30       -- hide DRGs with very few discharges (their rates are noisy)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT drg_code, index_discharges, readmissions_30d,
           readmission_rate_pct, avg_los_days, avg_medicare_paid
    FROM rpt.v_readmission_by_drg
    WHERE coverage_year = @coverage_year
      AND index_discharges >= @min_discharges
    ORDER BY index_discharges DESC, drg_code;
END;
GO

/* ---- Report 2: monthly claims statement for one year, by claim type ---- */
CREATE OR ALTER PROCEDURE rpt.usp_claims_statement
    @calendar_year int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT year_month, calendar_month, claim_type, claims, medicare_paid
    FROM rpt.v_claims_monthly
    WHERE calendar_year = @calendar_year
    ORDER BY calendar_month, claim_type;
END;
GO

/* ---- Checks ---- */
-- 2008 DRG rows should sum to at most the 2008 index discharges in rpt.v_kpi_summary
EXEC rpt.usp_readmission_by_drg @coverage_year = 2008, @min_discharges = 1;
SELECT index_discharges FROM rpt.v_kpi_summary WHERE coverage_year = 2008;
EXEC rpt.usp_claims_statement @calendar_year = 2008;
