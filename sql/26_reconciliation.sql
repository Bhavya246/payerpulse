USE PayerPulse;
GO
/* ===== Reconciliation: do row counts and dollars agree from raw -> staging -> warehouse -> reporting? =====
   Each run writes one row per check into audit.reconciliation. Status is PASS when the difference is zero. */
IF OBJECT_ID('audit.reconciliation') IS NULL
CREATE TABLE audit.reconciliation (
    recon_id      int IDENTITY(1,1) PRIMARY KEY,
    run_at        datetime2(0)  NOT NULL DEFAULT SYSDATETIME(),
    check_name    varchar(80)   NOT NULL,
    source_layer  varchar(20)   NOT NULL,
    source_value  decimal(20,2) NOT NULL,
    target_layer  varchar(20)   NOT NULL,
    target_value  decimal(20,2) NOT NULL,
    difference    AS (target_value - source_value),
    status        AS (CASE WHEN target_value = source_value THEN 'PASS' ELSE 'FAIL' END)
);
GO
CREATE OR ALTER PROCEDURE audit.usp_run_reconciliation
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @now datetime2(0) = SYSDATETIME();
    INSERT audit.reconciliation (run_at, check_name, source_layer, source_value, target_layer, target_value)
    SELECT @now, v.check_name, v.source_layer, v.source_value, v.target_layer, v.target_value
    FROM (VALUES
      -- row counts: distinct claim ids in raw vs claims in the warehouse
      ('Inpatient claims (distinct claim id)',  'raw', (SELECT COUNT(DISTINCT clm_id) FROM raw.inpatient_claims),  'dw.fact_claim', (SELECT COUNT_BIG(*) FROM dw.fact_claim WHERE claim_type = 'INPATIENT')),
      ('Outpatient claims (distinct claim id)', 'raw', (SELECT COUNT(DISTINCT clm_id) FROM raw.outpatient_claims), 'dw.fact_claim', (SELECT COUNT_BIG(*) FROM dw.fact_claim WHERE claim_type = 'OUTPATIENT')),
      ('Carrier claims',                        'raw', (SELECT COUNT_BIG(*) FROM raw.carrier_claims),              'dw.fact_claim', (SELECT COUNT_BIG(*) FROM dw.fact_claim WHERE claim_type = 'CARRIER')),
      ('Rx events',                             'raw', (SELECT COUNT_BIG(*) FROM raw.prescription_drug_events),    'dw.fact_rx_event', (SELECT COUNT_BIG(*) FROM dw.fact_rx_event)),
      ('Member-year rows',                      'raw', (SELECT COUNT_BIG(*) FROM raw.beneficiary_summary),         'dw.fact_member_year', (SELECT COUNT_BIG(*) FROM dw.fact_member_year)),
      ('Distinct beneficiaries',                'raw', (SELECT COUNT(DISTINCT desynpuf_id) FROM raw.beneficiary_summary), 'dw.dim_beneficiary', (SELECT COUNT_BIG(*) FROM dw.dim_beneficiary)),
      -- dollars
      ('Inpatient Medicare paid',  'raw', (SELECT SUM(TRY_CAST(clm_pmt_amt AS decimal(18,2))) FROM raw.inpatient_claims),  'dw.fact_claim', (SELECT SUM(medicare_paid_amt) FROM dw.fact_claim WHERE claim_type = 'INPATIENT')),
      ('Outpatient Medicare paid', 'raw', (SELECT SUM(TRY_CAST(clm_pmt_amt AS decimal(18,2))) FROM raw.outpatient_claims), 'dw.fact_claim', (SELECT SUM(medicare_paid_amt) FROM dw.fact_claim WHERE claim_type = 'OUTPATIENT')),
      ('Carrier line payments, staging vs claim fact',  'stg.carrier_line', (SELECT SUM(line_nch_pmt_amt) FROM stg.carrier_line), 'dw.fact_claim', (SELECT SUM(medicare_paid_amt) FROM dw.fact_claim WHERE claim_type = 'CARRIER')),
      ('Carrier line payments, staging vs line fact',   'stg.carrier_line', (SELECT SUM(line_nch_pmt_amt) FROM stg.carrier_line), 'dw.fact_claim_line', (SELECT SUM(line_payment_amt) FROM dw.fact_claim_line)),
      ('Rx total cost',            'stg.pde_event', (SELECT SUM(total_rx_cost_amt) FROM stg.pde_event), 'dw.fact_rx_event', (SELECT SUM(total_rx_cost_amt) FROM dw.fact_rx_event)),
      -- reporting layer: Power BI source view = warehouse minus undated claims
      ('Reporting claims by month: claim count', 'dw.fact_claim', (SELECT COUNT_BIG(*) FROM dw.fact_claim WHERE thru_date_key IS NOT NULL), 'rpt.v_claims_monthly', (SELECT SUM(claims) FROM rpt.v_claims_monthly)),
      ('Reporting claims by month: Medicare paid', 'dw.fact_claim', (SELECT SUM(medicare_paid_amt) FROM dw.fact_claim WHERE thru_date_key IS NOT NULL), 'rpt.v_claims_monthly', (SELECT SUM(medicare_paid) FROM rpt.v_claims_monthly))
    ) v(check_name, source_layer, source_value, target_layer, target_value);
    SELECT check_name, source_layer, source_value, target_layer, target_value, difference, status
    FROM audit.reconciliation WHERE run_at = @now ORDER BY recon_id;
END;
GO
EXEC audit.usp_run_reconciliation;
