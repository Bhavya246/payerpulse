# Power BI measures and model

Import mode. Sources are the `rpt` views plus `audit.v_dq_latest`. Table names below assume the imported tables are
called `kpi_summary`, `claims_monthly`, `readmission_by_drg`, `readmission_by_quarter`, `prevalence_by_demo` and
`dq_latest`; rename in the formulas if yours differ.

## Model
- `Year` = `DATATABLE("Year", INTEGER, {{2008},{2009},{2010}})` is the hub. One active relationship from `Year[Year]`
  (one side, single direction) to the year column of each fact table: `kpi_summary[coverage_year]`,
  `claims_monthly[calendar_year]`, `readmission_by_drg[coverage_year]`, `readmission_by_quarter[coverage_year]`,
  `prevalence_by_demo[coverage_year]`.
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
-- Executive scorecard (table: kpi_summary)
Members = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[members]))
PMPM Total Medical = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[pmpm_total_medical]))
PMPM Inpatient = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[pmpm_inpatient]))
PMPM Outpatient = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[pmpm_outpatient]))
PMPM Carrier = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[pmpm_carrier]))
PMPM Rx = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[pmpm_rx]))
Admits per 1000 = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[admits_per_1000]))
Avg LOS Days = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[avg_los_days]))
Readmission Rate % = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[readmission_rate_pct]))
High Cost Share % = IF(HASONEVALUE('Year'[Year]), MAX(kpi_summary[high_cost_share_pct]))

-- Cost drivers (table: claims_monthly); additive, so plain sums are fine
Claims = SUM(claims_monthly[claims])
Medicare Paid = SUM(claims_monthly[medicare_paid])
Paid per Claim = DIVIDE([Medicare Paid], [Claims])

-- Readmissions (tables: readmission_by_quarter, readmission_by_drg); recompute rates from counts
Index Discharges = SUM(readmission_by_quarter[index_discharges])
Readmissions 30d = SUM(readmission_by_quarter[readmissions_30d])
Readmission Rate (calc) % = DIVIDE([Readmissions 30d], [Index Discharges]) * 100
DRG Index Discharges = SUM(readmission_by_drg[index_discharges])
DRG Readmissions 30d = SUM(readmission_by_drg[readmissions_30d])
DRG Readmission Rate % = DIVIDE([DRG Readmissions 30d], [DRG Index Discharges]) * 100

-- Chronic conditions (table: prevalence_by_demo); recompute from counts so slicing by sex/age stays correct
Prevalence Members = SUM(prevalence_by_demo[members])
Members With Condition = SUM(prevalence_by_demo[members_with_condition])
Prevalence % = DIVIDE([Members With Condition], [Prevalence Members]) * 100

-- Data quality monitor (table: dq_latest)
Rules Run = COUNTROWS(dq_latest)
Rules Passed = CALCULATE(COUNTROWS(dq_latest), dq_latest[status] = "PASS")
Rules Warn = CALCULATE(COUNTROWS(dq_latest), dq_latest[status] = "WARN")
Rules Fail = CALCULATE(COUNTROWS(dq_latest), dq_latest[status] IN {"FAIL", "ERROR"})
Pass Rate % = DIVIDE([Rules Passed], [Rules Run]) * 100
```

## Checks after building each page
- Scorecard, 2008 selected: Readmission Rate % = 15.51, PMPM Total Medical = 378.01, Admits per 1000 = 253.88.
- Over all years (no Year slicer), `Index Discharges` = 65,916 and `Readmissions 30d` = 6,712. The DRG page totals are
  slightly lower because the DRG view excludes placeholder-DRG stays.
- `Claims` over all years = 5,587,577 and `Medicare Paid` = 1,277,996,260.00.
- Prevalence, 2008, Heart failure, no other filters: `Prevalence Members` = 111,676.
- Data Quality Monitor: 32 rules, 0 FAIL/ERROR (run 3, 2026-12-02: 21 PASS, 8 WARN, 3 INFO).
