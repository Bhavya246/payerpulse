USE PayerPulse;
GO
/* ===== Benchmark harness: elapsed ms per target, 3 warm runs each, plus a checksum of the result =====
   Run before and after sql/25_perf_indexes.sql; the checksums must not change.
   Results go to a temp table and are printed at the end. */
SET NOCOUNT ON;
CREATE TABLE #t (target varchar(40), run int, elapsed_ms int, row_count int, result_checksum int);
DECLARE @targets TABLE (target varchar(40), sql_text nvarchar(max));
INSERT @targets VALUES
 ('dw.v_kpi_pmpm',        N'SELECT * INTO #r FROM dw.v_kpi_pmpm'),
 ('dw.v_kpi_high_cost',   N'SELECT * INTO #r FROM dw.v_kpi_high_cost'),
 ('dw.v_kpi_utilization', N'SELECT * INTO #r FROM dw.v_kpi_utilization'),
 ('rpt.v_kpi_summary',    N'SELECT * INTO #r FROM rpt.v_kpi_summary'),
 ('rpt.v_claims_monthly', N'SELECT * INTO #r FROM rpt.v_claims_monthly'),
 ('rpt.v_prevalence_by_demo', N'SELECT * INTO #r FROM rpt.v_prevalence_by_demo');
DECLARE @target varchar(40), @sql nvarchar(max), @full nvarchar(max), @run int, @t0 datetime2, @ms int;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT target, sql_text FROM @targets;
OPEN c; FETCH NEXT FROM c INTO @target, @sql;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @run = 1;
    WHILE @run <= 3
    BEGIN
        SET @full = @sql + N'; INSERT #t SELECT ''' + @target + N''', ' + CAST(@run AS nvarchar(5)) + N', 0, COUNT(*), CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM #r; DROP TABLE #r;';
        SET @t0 = SYSDATETIME();
        EXEC (@full);
        SET @ms = DATEDIFF(millisecond, @t0, SYSDATETIME());
        UPDATE #t SET elapsed_ms = @ms WHERE target = @target AND run = @run;
        SET @run += 1;
    END
    FETCH NEXT FROM c INTO @target, @sql;
END
CLOSE c; DEALLOCATE c;
SELECT target, MIN(elapsed_ms) AS best_ms, MAX(elapsed_ms) AS worst_ms, MAX(row_count) AS rows_out, MAX(result_checksum) AS checksum
FROM #t GROUP BY target ORDER BY MAX(elapsed_ms) DESC;
