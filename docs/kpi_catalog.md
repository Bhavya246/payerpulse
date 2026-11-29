# KPI catalog

DE-SynPUF is synthetic (2008-2010, ICD-9). KPI values demonstrate method, not real Medicare experience.
Claims are assigned to the year of their through-date. 2010 is not comparable with 2008-2009: the CMS manual
notes lower 2010 claim counts (attrition and disclosure treatment).

## Exposure (member months)

Only annual coverage-month totals exist (no monthly enrollment), so exposure is approximated per member-year.

| Rule | Definition |
|---|---|
| Months alive | 12; the month of death in the year of death; 0 if dead before the year |
| Inpatient exposure | MIN(Part A months, months alive) |
| Outpatient / carrier exposure | MIN(Part B months, months alive) |
| Rx exposure | MIN(Part D months, months alive) |
| HMO months | Not subtracted |
| Alignment | A claim counts only if the member has exposure in that category in that year |

Evidence from profiling:
- Part A and B differ for 7.6% / 3.8% / 8.4% of member-years (2008/2009/2010): hospital-only members average about
  10 months of Part A and 2 of Part B.
- HMO members (12 HMO months) have the same fee-for-service claims and dollars as non-HMO members
  (2008: 18.8 vs 20.2 claims; $4,761 vs $4,733), so HMO months do not reduce exposure here.
- 91.6% of members who died (5,002 of 5,461) still show 12 months of Part A in the year of death, so exposure is capped at the month of death.
- 4,676 / 5,983 / 5,655 member-years have no A/B months but are alive; 1,629 of them have claims in that year (rule CMP07).

## PMPM (Medicare paid per member month)

PMPM = Medicare paid / member months, by service category, each with its own exposure
(inpatient: Part A months; outpatient and carrier: Part B months; Rx: Part D months).
Total medical PMPM = inpatient + outpatient + carrier PMPM. Claims are assigned to the year of their through-date.

| Year | Inpatient | Outpatient | Carrier | Total medical | Rx (gross cost) |
|---|---:|---:|---:|---:|---:|
| 2008 | 196.43 | 62.83 | 118.75 | 378.01 | 154.01 |
| 2009 | 191.76 | 74.47 | 130.39 | 396.62 | 129.39 |
| 2010 | 109.29 | 42.71 | 83.99 | 235.99 | 77.73 |

**Bridge to the warehouse:** PMPM numerators $1,268,429,660 + claims of members with no exposure $9,566,600 (0.75%)
+ undated outpatient claims $392,320 (0.03%) = $1,278,388,580, the reconciled total Medicare paid.

**Validation against the CMS manual (Table 8):** Medicare paid per beneficiary agrees within -2.4% to -0.9% (inpatient)
and +4.9% to +7.4% (outpatient, carrier). PMPM runs 5-22% above the manual's mean divided by 12 because our
denominator is exposure (86.9% / 91.9% / 90.4% of member-years x 12 for Part B), not all beneficiaries.

**Caveat:** 2010 is not comparable. The CMS manual notes lower 2010 claim counts (attrition and disclosure treatment),
so the ~40% drop in 2010 PMPM is a property of the synthetic file, not a trend.

## Admissions, length of stay, prevalence, high-cost members

**Admissions per 1,000** = inpatient claims (segment-1 header, by discharge year) / (inpatient member months / 12) x 1,000.
2008 / 2009 / 2010: 253.88 / 236.17 / 132.87 (27,240 / 25,117 / 13,873 admissions). Per beneficiary this is
234 / 219 / 123 per 1,000, close to the manual's implied 231 / 213 / 128 (share of inpatient claimants x mean claims).

**Average length of stay** = calendar days from admission to discharge (same-day = 0 days): 5.70 / 5.71 / 5.61 days.
Utilization days differ from calendar days on 5.39% of stays (rule VAL05), so calendar days are used.

**Chronic condition prevalence** = members with the condition / members with any exposure that year (111,676 in 2008).
2008 vs CMS manual Table 9: all nine comparable conditions within 1.43 points and slightly higher, consistent with
a denominator that excludes the 4% of members with no coverage.
(Ischemic heart disease 43.4%, diabetes 39.1%, heart failure 29.4%, depression 22.1%, Alzheimer's 19.9%,
osteoporosis 17.9%, kidney disease 16.6%, RA/OA 15.9%, COPD 14.0%, cancer 6.6%, stroke/TIA 4.6%.)
The manual itself warns that DE-SynPUF prevalence runs above real Medicare.

**High-cost members** = top 5% of members by Medicare paid (inpatient + outpatient + carrier) in the year, among members
with any exposure; members with no claims count as zero spend. Share of total spend: 47.7% / 38.3% / 42.2%.
Average spend of a high-cost member: $40,592 / $35,635 / $23,061.

## 30-day all-cause readmission rate (simplified CMS-style)

- Index discharge: an inpatient stay (segment-1 header) discharged in the year, member alive after discharge,
  member with inpatient exposure that year, discharged on or before 2010-12-01 (full 30-day follow-up).
- Readmission: the first admission starting strictly after the index discharge begins 1-30 days later.
  Same-day admissions are not counted (likely transfers; no transfer indicator exists).
- Attributed to the index discharge year; a readmission can cross the year boundary.
- Not applied (fields absent in DE-SynPUF): discharge status, transfers, planned-readmission exclusions.
- Method note: a first version used LEAD(next stay) and undercounted by 337 readmissions (6,421 vs 6,758) because
  1,807 overlapping and 290 same-day next stays hid later true readmissions; an independent count caught it and the
  definition was changed to "first admission strictly after discharge".

  ### Readmission results

| Year | Index discharges | 30-day readmissions | Rate |
|---|---:|---:|---:|
| 2008 | 27,239 | 4,224 | 15.51% |
| 2009 | 25,115 | 1,907 | 7.59% |
| 2010 | 13,562 | 581 | 4.28% |

**Only 2008 is a usable headline.** The decline is a property of the synthetic file, supported three ways:
- Quarterly rates fall smoothly across year boundaries (16.8% in 2008 Q1 to 3.3% in 2010 Q4, no step at 1 January).
- Stays per admitted member are 1.75 / 1.34 / 1.16, matching the CMS manual's mean inpatient claims per claimant
  (1.7 / 1.3 / 1.2, Table 7).
- Members admitted are 13.5% / 16.4% / 10.6% of members, matching the manual's inpatient claimant shares
  (13.6% / 16.4% / 10.7%, Table 6).

Index discharges fall 50% from 2008 to 2010 while readmissions fall 86%.
Overlapping stays (3,544, 5.31% of stays) are flagged in `fact_inpatient_stay.has_overlapping_stay` (rule VAL14).