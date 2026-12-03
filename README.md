# PayerPulse

End-to-end healthcare claims reporting platform on CMS DE-SynPUF (synthetic Medicare claims, 2008-2010; ICD-9 coded).
The data is synthetic: results demonstrate method, not real Medicare experience.

**Status:** in progress.
- [x] Raw layer: 8 CMS files (11M+ claim rows) loaded into SQL Server and reconciled to published row counts
- [x] Staging layer: typed tables, flags, conversion checks, dollar reconciliation, audit log
- [x] Star schema warehouse: 7 dimensions, 7 fact tables, every table reconciled to staging to the cent
- [x] Data quality framework: 32 automated rules, run history, monitoring view
- [x] KPI catalog: exposure rules, PMPM, admissions per 1,000, length of stay, chronic prevalence, high-cost members, 30-day readmission rate; each validated against the CMS manual
- [x] Reporting layer (rpt schema) for Power BI
- [x] Power BI dashboards and paginated reports
- [x] Performance tuning (columnstore indexes, PMPM rewrite) with before/after timings
- [x] Reconciliation table (13 checks) and state-level row-level security
- [x] Data dictionary, runbook, two mock BRDs, insight memo
- [x] CI: SQL syntax check of every script and Python compile (workflow written; not yet seen running on GitHub)
- [ ] Demo video

## Architecture

```mermaid
flowchart LR
    A[CMS DE-SynPUF CSV files] -->|BULK INSERT| B[raw: 8 tables]
    B --> C[stg: typed, flagged]
    C --> D[dw: star schema<br/>7 dimensions, fact tables]
    D --> E[KPI views<br/>PMPM, utilization, readmission,<br/>high-cost, prevalence]
    E --> F[rpt: pre-aggregated views and procedures]
    F --> G[Power BI: 5 pages]
    F --> H[Paginated reports: 2 RDL]
    D --> I[audit: DQ rules, reconciliation, load log]
    I --> G
    D -. RLS by state .-> E
```

## Headline results (2008, synthetic data)

Medical PMPM $378.01 (inpatient $196.43); top 5% of members account for 47.69% of spend; 30-day readmission rate 15.51%. 2009 and 2010 are not comparable. Details: `docs/insight_memo.md`.

## Where to look

| Need | File |
|---|---|
| Rebuild and operate | `docs/runbook.md` |
| Table and column reference | `docs/data_dictionary.md` |
| KPI definitions | `docs/kpi_catalog.md` |
| Data quality and raw profiling | `docs/data_quality_findings.md`, `docs/raw_profiling_findings.md` |
| Power BI measures | `docs/powerbi_measures.md` |
| Paginated reports | `docs/paginated_reports.md` |
| Tuning, security, reconciliation | `docs/performance_tuning.md`, `docs/security_and_reconciliation.md` |
| Requirements | `docs/brd/` |
