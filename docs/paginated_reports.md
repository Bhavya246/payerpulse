# Paginated reports

Built as `.rdl` files (Power BI Report Builder) in `powerbi/paginated/`. Each report reads one stored procedure from `sql/23_paginated_report_procs.sql`, which in turn reads the `rpt` views used by the Power BI model.

| Report | Procedure | Parameters |
|---|---|---|
| `readmission_by_drg.rdl` | `rpt.usp_readmission_by_drg` | coverage year (2008), minimum index discharges (30) |
| `claims_statement.rdl` | `rpt.usp_claims_statement` | calendar year (2008) |

The data source is embedded: `localhost`, database `PayerPulse`, Windows authentication, so it runs on this machine only. Publishing to a Power BI workspace would need a gateway and credentials.

## Checked in Report Builder (2008 defaults)

- DRG report: 386 DRGs over 9 pages, column header repeats on every page, footer shows "Page n of 9". Total row 21,796 discharges, 3,406 readmissions, 15.63%, equal to the SQL result for the same filter.
- Claims statement: 36 rows on 1 page. Total 2,023,711 claims and 479,169,890.00 Medicare paid, equal to `rpt.v_claims_monthly` for 2008.
- After a layout tweak (note moved above the table), only the claims statement was re-run; the DRG report got the identical edit but was not re-run.

The DRG list has no description column because `dw.dim_drg.description` is empty in this dataset.
