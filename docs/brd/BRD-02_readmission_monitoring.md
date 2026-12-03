# BRD-02: 30-day readmission monitoring (mock)

Fictional requirements document written for the portfolio. The requester and approvals are invented; the data is CMS DE-SynPUF (synthetic).

| | |
|---|---|
| Requester (fictional) | Director of Care Management |
| Analyst | Bhavya Arora |
| Status | Delivered as Power BI page "Readmissions" and paginated report `readmission_by_drg.rdl` |

## Business need
Care management wants to see which discharges are followed by a readmission within 30 days, by period and by DRG, to pick where to focus outreach.

## Requirements
| ID | Requirement | Delivered by |
|---|---|---|
| R1 | Readmission rate, index discharges and readmissions for a year | Cards on Readmissions page |
| R2 | Trend by quarter | Quarterly chart (`rpt.v_readmission_by_quarter`) |
| R3 | Rate by DRG for the highest-volume DRGs | Top-10 DRG chart (2008) |
| R4 | A printable list of all DRGs with a volume floor | Paginated report, parameters: year, minimum discharges |
| R5 | Clear statement of limits | Caveat text on the page; `docs/kpi_catalog.md` |

## Definition
A readmission is the first admission starting 1 to 30 days after an index discharge (same-day admissions are not counted). Index discharges need a living member with inpatient exposure and a discharge on or before 2010-12-01, so every stay has full 30-day follow-up. Placeholder DRGs are excluded from DRG-level views. Full rules: `docs/kpi_catalog.md`.

## Known limits
- Rates fall sharply after 2008 (15.51%, 7.59%, 4.28%). The catalog shows this is a property of the synthetic file (smooth quarterly decline, and stays and admitted-member shares that match the CMS manual), so only 2008 is a headline year.
- Discharge status, transfer and planned-readmission fields do not exist in DE-SynPUF, so those standard exclusions are not applied.
- DRG rates for small volumes are noisy, hence the minimum-discharge parameter.

## Acceptance
2008: 27,239 index discharges, 4,224 readmissions, 15.51%. The paginated report totals equal `rpt.v_readmission_by_drg` for the same filter (2008, at least 30 discharges: 21,796 discharges, 3,406 readmissions, 15.63%).
