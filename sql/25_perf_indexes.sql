USE PayerPulse;
GO
/* ===== Performance indexes =====
   The slow KPI views scan the two big fact tables (5.6M claims, 5.6M Rx events) and aggregate them.
   Nonclustered columnstore indexes suit that pattern: they read only the few columns needed, compressed.
   Measured before/after with sql/24_perf_benchmark.sql (results in docs/performance_tuning.md). */

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'NCCI_fact_claim' AND object_id = OBJECT_ID('dw.fact_claim'))
    CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_fact_claim
    ON dw.fact_claim (beneficiary_key, claim_type, thru_date_key, medicare_paid_amt);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'NCCI_fact_rx_event' AND object_id = OBJECT_ID('dw.fact_rx_event'))
    CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_fact_rx_event
    ON dw.fact_rx_event (beneficiary_key, service_date_key, total_rx_cost_amt);
GO
