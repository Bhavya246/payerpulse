# Power BI measures and model

Import mode. Sources are the `rpt` views plus `audit.v_dq_latest` and `audit.dq_run`. The imported tables are named
`KPI Summary`, `Claims Monthly`, `Readmission by DRG`, `Readmission by Quarter`, `Prevalence by Demo`, `DQ Latest`
and `DQ Run`; the DAX below uses these names. All 27 measures live in the `Year` table (so a measure never collides
with a column such as `claims` or `members`) and were added through DAX query view, then saved in the .pbix.

## Model
- `Year` = `DATATABLE("Year", INTEGER, {{2008},{2009},{2010}})` is the hub. One active relationship from `Year[Year]`
  (one side, single direction) to the year column of each fact table: `'KPI Summary'[coverage_year]`,
  `'Claims Monthly'[calendar_year]`, `'Readmission by DRG'[coverage_year]`, `'Readmission by Quarter'[coverage_year]`,
  `'Prevalence by Demo'[coverage_year]`.
- Autodetect relationships OFF. Single-select Year slicer.
- Yearly ratios are never summed or averaged across years, so every ratio measure returns BLANK unless exactly one
  year is selected.

## Expected values (from `rpt.v_kpi_summary`; check the test table against these first)

| Year | Members | Admits/1,000 | Readmit % | High-cost share % | PMPM total medical |
|---|---:|---:|---:|---:|---:|
| 2008 | 111,676 | 253.88 | 15.51 | 47.69 | 378.01 |
| 2009 | 108,555 | 236.17 | 7.59 | 38.26 | 396.62 |
| 2010 | 107,099 | 132.87 | 4.28 | 42.21 | 235.99 |

Only 2008 is a headline readmission year; later years are truncated by the data design.

## Measures

```dax
-- Executive scorecard (table: KPI Summary)
Members = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[members]))
PMPM Total Medical = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[pmpm_total_medical]))
PMPM Inpatient = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[pmpm_inpatient]))
PMPM Outpatient = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[pmpm_outpatient]))
PMPM Carrier = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[pmpm_carrier]))
PMPM Rx = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[pmpm_rx]))
Admits per 1000 = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[admits_per_1000]))
Avg LOS Days = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[avg_los_days]))
Readmission Rate % = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[readmission_rate_pct]))
High Cost Share % = IF(HASONEVALUE('Year'[Year]), MAX('KPI Summary'[high_cost_share_pct]))

-- Cost drivers (table: Claims Monthly); additive, so plain sums are fine
Claims = SUM('Claims Monthly'[claims])
Medicare Paid = SUM('Claims Monthly'[medicare_paid])
Paid per Claim = DIVIDE([Medicare Paid], [Claims])

-- Readmissions (tables: Readmission by Quarter, Readmission by DRG); recompute rates from counts
Index Discharges = SUM('Readmission by Quarter'[index_discharges])
Readmissions 30d = SUM('Readmission by Quarter'[readmissions_30d])
Readmission Rate (calc) % = DIVIDE([Readmissions 30d], [Index Discharges]) * 100
DRG Index Discharges = SUM('Readmission by DRG'[index_discharges])
DRG Readmissions 30d = SUM('Readmission by DRG'[readmissions_30d])
DRG Readmission Rate % = DIVIDE([DRG Readmissions 30d], [DRG Index Discharges]) * 100

-- Chronic conditions (table: Prevalence by Demo); recompute from counts so slicing by sex/age stays correct
Prevalence Members = SUM('Prevalence by Demo'[members])
Members With Condition = SUM('Prevalence by Demo'[members_with_condition])
Prevalence % = DIVIDE([Members With Condition], [Prevalence Members]) * 100

-- Data quality monitor (table: 'DQ Latest')
Rules Run = COUNTROWS('DQ Latest')
Rules Passed = CALCULATE(COUNTROWS('DQ Latest'), 'DQ Latest'[status] = "PASS")
Rules Warn = CALCULATE(COUNTROWS('DQ Latest'), 'DQ Latest'[status] = "WARN")
Rules Fail = CALCULATE(COUNTROWS('DQ Latest'), 'DQ Latest'[status] IN {"FAIL", "ERROR"})
Pass Rate % = DIVIDE([Rules Passed], [Rules Run]) * 100
```

## Checks after building each page
- Scorecard, 2008 selected: Readmission Rate % = 15.51, PMPM Total Medical = 378.01, Admits per 1000 = 253.88.
- Over all years (no Year slicer), `Index Discharges` = 65,916 and `Readmissions 30d` = 6,712. The DRG page totals are
  slightly lower because the DRG view excludes placeholder-DRG stays.
- `Claims` over all years = 5,587,577 and `Medicare Paid` = 1,277,996,260.00.
- Prevalence, 2008, Heart failure, no other filters: `Prevalence Members` = 111,676.
- Data Quality Monitor: 32 rules, 0 FAIL/ERROR (run 3, 2026-12-02: 21 PASS, 8 WARN, 3 INFO).
- Chronic Conditions page, 2008 selected: Prevalence % by condition runs from 43.43 (ischemic heart disease) to 4.64 (stroke / TIA), matching `rpt.v_prevalence_by_demo`. The age-band chart pools all 11 conditions (condition-member rows / member-condition rows), so it reads as an average condition prevalence per age band (<65 21.11, 65-74 17.97, 75-84 22.79, 85+ 25.74), not the share of people with any condition.
- Readmissions page DRG visual: the 10 highest-volume DRGs in 2008 (Top N filter on `DRG Index Discharges`, Year filter = 2008). Matches `rpt.v_readmission_by_drg`: DRG 177 21.37%, 189 19.13%, 185 18.02%, 887 17.80%, 195 17.70%, 176 15.45%, 202 15.25%, 198 13.68%, 181 12.71%, 886 12.30%. Ranked by volume, not by rate, so small DRGs do not top the chart.
