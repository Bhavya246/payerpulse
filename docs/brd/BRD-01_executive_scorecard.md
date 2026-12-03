# BRD-01: Executive claims scorecard (mock)

Fictional requirements document written for the portfolio. The requester, dates and approvals are invented; the data is CMS DE-SynPUF (synthetic).

| | |
|---|---|
| Requester (fictional) | VP Medical Economics, a regional Medicare plan |
| Analyst | Bhavya Arora |
| Status | Delivered as Power BI page "Executive Scorecard" |

## Business need
Leadership wants one page that answers "what did we spend per member, and what drove it?" each year, without opening claim-level reports.

## Scope
In: year-level KPIs for 2008 to 2010, split by service category. Out: provider-level and member-level detail; forecasting.

## Requirements
| ID | Requirement | Delivered by |
|---|---|---|
| R1 | Show members, admissions per 1,000, average length of stay, high-cost share, 30-day readmission rate for a selected year | KPI cards, Year slicer |
| R2 | Show PMPM (Medicare paid per member month) in total and by inpatient, outpatient, carrier, Part D | PMPM chart; `rpt.v_kpi_summary` |
| R3 | Every number traces to a written definition | `docs/kpi_catalog.md`; measures in `docs/powerbi_measures.md` |
| R4 | Totals reconcile to the source data | `audit.usp_run_reconciliation` (13 checks) |
| R5 | Page opens in a few seconds | Import mode on pre-aggregated `rpt` views |

## Definitions the requester must accept
- Exposure is approximated from annual coverage months (no monthly enrollment in the data).
- Claims belong to the year of their through-date; undated claims (278) are excluded.
- 2010 is not comparable with 2008 and 2009 (CMS notes lower 2010 claim counts).

## Acceptance
2008 values match the catalog: PMPM total medical 378.01, admissions per 1,000 253.88, high-cost share 47.69%, readmission rate 15.51%.
