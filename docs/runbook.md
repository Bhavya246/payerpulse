# Runbook

How to rebuild PayerPulse and keep it healthy. Environment used: SQL Server 2025 on localhost, Windows authentication, database `PayerPulse`, Power BI Desktop, Power BI Report Builder. Commands use `sqlcmd -S localhost -E -C -d PayerPulse -i <file>`.

## Rebuild from scratch

1. Download the DE-SynPUF sample 1 files into `Data/` and unzip the CSVs to `C:\payerpulse_data\` (the path used by `sql/04_load_claims.sql`).
2. Run the scripts in `sql/` in numeric order, 01 to 27. Script 17 is a deliberate negative test of the DQ framework (it rolls itself back) and 24 is the benchmark harness; 25 to 27 add indexes, the reconciliation procedure and row-level security. Each script ends with checks that state the expected numbers; read them before moving on.
3. `python/gen_*.py` regenerate the long DDL scripts (raw tables, staging, dimensions, DQ framework). Re-run them only if you change the layouts.
4. Run `EXEC audit.usp_run_dq;` and `EXEC audit.usp_run_reconciliation;`. Expect 0 FAIL in the DQ run (latest: 21 PASS, 8 WARN, 3 INFO) and PASS on all 13 reconciliation checks.
5. Open `powerbi/PayerPulse.pbix`, Home > Refresh. Open the `.rdl` files in `powerbi/paginated/` and Run.

## Routine checks

| When | What | Where to look |
|---|---|---|
| After any load | Row counts and dollars | `audit.load_log`, `EXEC audit.usp_run_reconciliation` |
| After any load | Data quality rules | `EXEC audit.usp_run_dq`; `audit.v_dq_latest`; Power BI "Data Quality Monitor" page |
| After changing a view | Same output as before | `sql/24_perf_benchmark.sql` prints a checksum per view |
| Before sharing numbers | KPI values | `docs/powerbi_measures.md` expected values; `docs/kpi_catalog.md` definitions |

## Known issues and gotchas

- The machine has 7.6 GB RAM and SQL Server is capped at 4 GB; the large scripts and the benchmark take minutes. A long run is not necessarily hung, so check `sys.dm_exec_requests` for blocking before killing it.
- Row-level security (script 27) slows the exposure-based views by about 2x; see `docs/security_and_reconciliation.md`. To turn it off: `ALTER SECURITY POLICY sec.pol_state_member_year WITH (STATE = OFF);`.
- The Power BI file and the paginated reports read from `localhost`. Sharing them needs a gateway and stored credentials, which are not set up.
- Readmission rates after 2008 are not comparable (a property of the synthetic file); see `docs/kpi_catalog.md` and the note on the Readmissions page.
- Windows crashed (blue screen) a few times while building the Power BI pages; save the `.pbix` after each change.
