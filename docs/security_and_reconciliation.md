# Row-level security and reconciliation

## Reconciliation (`sql/26_reconciliation.sql`)

`EXEC audit.usp_run_reconciliation` writes one row per check into `audit.reconciliation` (with run time, source value, target value, difference and PASS/FAIL) and returns the new rows. Last run: all 13 checks PASS.

| Check | Source | Target | Value |
|---|---|---|---|
| Inpatient / outpatient / carrier claims | raw (distinct claim id for IP and OP) | `dw.fact_claim` | 66,705 / 779,815 / 4,741,335 |
| Rx events | raw | `dw.fact_rx_event` | 5,552,421 |
| Member-year rows, distinct beneficiaries | raw | `dw.fact_member_year`, `dw.dim_beneficiary` | 343,644 / 116,352 |
| Medicare paid, inpatient / outpatient | raw | `dw.fact_claim` | 639,260,180.00 / 224,524,710.00 |
| Carrier line payments | `stg.carrier_line` | `dw.fact_claim` and `dw.fact_claim_line` | 414,603,690.00 |
| Rx total cost | `stg.pde_event` | `dw.fact_rx_event` | 340,943,210.00 |
| Power BI claims by month, count and paid | `dw.fact_claim` (dated claims) | `rpt.v_claims_monthly` | 5,587,577 / 1,277,996,260.00 |

Raw inpatient and outpatient files hold more rows than distinct claims (66,773 vs 66,705; 790,790 vs 779,815). Their dollar totals still equal the warehouse, so the extra rows add nothing net.

## Row-level security (`sql/27_row_level_security.sql`)

SQL Server security policy `sec.pol_state_member_year` filters `dw.fact_member_year` by `state_code`. Users in role `sec_state_analyst` see only the states listed for their user name in `sec.state_access`; `db_owner` members see all rows.

Tested with throwaway users (removed afterwards), 2008 member-year rows:

| User | Rows | States |
|---|---|---|
| owner | 116,352 | 52 |
| analyst mapped to state 05 | 10,224 | 1 |
| same analyst, via `dw.v_member_exposure` | 10,224 | |
| analyst with no mapping | 0 | |

### Limits

- Only `dw.fact_member_year` and views built on it are filtered. Claim facts have no state column, so a mapped analyst still sees all claims, and claim-based views such as `rpt.v_claims_monthly` are unfiltered. Filtering claims would mean joining to member-year on every scan.
- Cost: with the policy on, the exposure-based views run slower, even for the owner (best of 3, ms): `rpt.v_kpi_summary` 4,689 to 8,849, `dw.v_kpi_pmpm` 2,817 to 5,819, `rpt.v_prevalence_by_demo` 553 to 3,517. Outputs are unchanged. I tried one rewrite of the predicate with no improvement. Power BI imports the data, so this affects refresh time, not report interaction.
- This is database-level RLS. The Power BI model itself has no role, since it has no state field.
