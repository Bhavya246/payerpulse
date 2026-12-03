# Performance tuning

Method: `sql/24_perf_benchmark.sql` runs each target 3 times (warm cache) with `SELECT ... INTO`, and records the best run in milliseconds plus a checksum of the output. Same machine, same data, laptop with SQL Server limited to 4 GB.

| Target | Before (ms) | After (ms) | Output checksum |
|---|---|---|---|
| `rpt.v_kpi_summary` (feeds Power BI scorecard) | 9,404 | 4,689 | unchanged |
| `dw.v_kpi_pmpm` | 4,224 | 2,817 | unchanged |
| `dw.v_kpi_high_cost` | 1,274 | 544 | unchanged |
| `rpt.v_claims_monthly` | 643 | 179 | unchanged |
| `rpt.v_prevalence_by_demo` | 531 | 553 | unchanged |
| `dw.v_kpi_utilization` | 344 | 691 | unchanged |

## What changed

1. `sql/25_perf_indexes.sql`: nonclustered columnstore indexes on `dw.fact_claim` (4 columns) and `dw.fact_rx_event` (3 columns). The KPI views scan and aggregate millions of rows, which columnstore handles well. Cost is extra storage, about 476 MB for the two (page counts, including existing indexes on the same tables).
2. `dw.v_kpi_pmpm` (in `sql/18`): claims and Rx events are totalled per member and year first, and only that smaller result is joined to the exposure view. The old form joined the 5.6M-row tables on a calculated year (`thru_date_key / 10000`), which no index can use. The first run after adding only the indexes made PMPM slightly slower (4,224 to 4,839 ms); the rewrite is what fixed it.

## Caveats

- `dw.v_kpi_utilization` got slower (344 to 691 ms). I did not find out why; the likely cause is the optimizer now choosing the columnstore for a query it ran faster before. It is small in absolute terms and not used on its own by Power BI, so I left it.
- Timings are warm-cache, best of 3, on one machine; treat them as relative, not absolute.
- The scorecard view still takes about 4.7 s because it combines four KPI views that each re-read the exposure view. Materializing exposure into a table would be the next step.

## Update after enabling row-level security

The table above was measured before `sql/27_row_level_security.sql`. With that policy on, the exposure-based views are slower again (for example `rpt.v_kpi_summary` about 8.8 s); see `docs/security_and_reconciliation.md`. The index and rewrite gains still apply, but the "after" column is the no-RLS figure.
