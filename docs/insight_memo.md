# Insight memo: where the money goes in this Medicare population (2008)

To: portfolio readers. From: Bhavya Arora. Data: CMS DE-SynPUF sample 1, synthetic, so this shows method, not real Medicare experience. All figures come from `rpt.v_kpi_summary`, `dw.v_kpi_pmpm`, `dw.v_kpi_high_cost` and `rpt.v_prevalence_by_demo`. 2008 is the headline year; 2009 and 2010 are not comparable (CMS notes lower 2010 claim counts, and readmission rates decline across the file by construction).

## Findings

1. **Medical spend is $378.01 per member per month in 2008; inpatient is the largest piece.** Inpatient is $196.43, carrier $118.75, outpatient $62.83. Inpatient is 52% of the medical PMPM. Part D adds $154.01 on top.
2. **Spend is concentrated.** The top 5% of members (5,584 of 111,676) account for 47.69% of Medicare paid ($226.7M of $475.3M) among members with exposure.
3. **Chronic disease is common.** In 2008, 43.43% of members have ischemic heart disease, 39.14% diabetes, 29.42% heart failure and 22.06% depression. Stroke/TIA (4.64%) and cancer (6.58%) are the least common of the 11 tracked conditions.
4. **About 1 in 6.5 hospital stays is followed by a readmission within 30 days.** 4,224 of 27,239 index discharges (15.51%). Among the 10 highest-volume DRGs the rate runs from 12.30% (DRG 886) to 21.37% (DRG 177); with 110 to 122 discharges each, those differences are suggestive, not conclusive.

## What I would do with this in a real plan

- Point care management at the top-spend 5% and at members with several chronic conditions first, since that is where nearly half the dollars are.
- Review the high-readmission DRGs for transition-of-care gaps. Check volumes before acting; small DRGs are noisy.
- Do not trend readmissions or spend across 2008 to 2010 from this file; treat each year's numbers as a snapshot.

## Limits

- Synthetic data; coverage is approximated from annual months; planned-readmission and transfer exclusions cannot be applied (fields absent).
- High-cost share counts members with no claims as zero spend, so it depends on who is in the denominator (definition in `docs/kpi_catalog.md`).
