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
- [ ] Performance tuning (indexing, columnstore) with before/after timings
