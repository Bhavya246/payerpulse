USE PayerPulse;
GO
/* ===== Row-level security by state (SQL Server) =====
   Members of role sec_state_analyst see only the member-year rows for states mapped to their user name
   in sec.state_access. db_owner members (the project owner) see everything.
   Scope: dw.fact_member_year only, and so the views built on it (exposure, KPIs by member). Claim facts carry no
   state column and are NOT filtered; a claims-level policy would need a join to member-year on every scan. */
IF SCHEMA_ID(N'sec') IS NULL EXEC(N'CREATE SCHEMA sec');
GO
IF DATABASE_PRINCIPAL_ID('sec_state_analyst') IS NULL CREATE ROLE sec_state_analyst;
GO
IF OBJECT_ID('sec.state_access') IS NULL
CREATE TABLE sec.state_access (
    user_name  sysname    NOT NULL,
    state_code varchar(2) NOT NULL,
    CONSTRAINT PK_state_access PRIMARY KEY (user_name, state_code)
);
GO
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'pol_state_member_year') DROP SECURITY POLICY sec.pol_state_member_year;
GO
CREATE OR ALTER FUNCTION sec.fn_state_filter (@state_code varchar(2))
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 AS allowed
       WHERE IS_MEMBER('db_owner') = 1
          OR EXISTS (SELECT 1 FROM sec.state_access a
                     WHERE a.user_name = USER_NAME() AND a.state_code = @state_code);
GO
CREATE SECURITY POLICY sec.pol_state_member_year
    ADD FILTER PREDICATE sec.fn_state_filter(state_code) ON dw.fact_member_year
    WITH (STATE = ON);
GO
GRANT SELECT ON SCHEMA::dw  TO sec_state_analyst;
GRANT SELECT ON SCHEMA::rpt TO sec_state_analyst;
GO

/* ---- Test with throwaway users (no login), then clean up ---- */
IF USER_ID('test_state_05') IS NOT NULL DROP USER test_state_05;
IF USER_ID('test_nomap')    IS NOT NULL DROP USER test_nomap;
CREATE USER test_state_05 WITHOUT LOGIN;  ALTER ROLE sec_state_analyst ADD MEMBER test_state_05;
CREATE USER test_nomap    WITHOUT LOGIN;  ALTER ROLE sec_state_analyst ADD MEMBER test_nomap;
DELETE sec.state_access WHERE user_name IN ('test_state_05');
INSERT sec.state_access VALUES ('test_state_05', '05');

SELECT 'owner (all states)' AS who, COUNT(*) AS rows_2008, COUNT(DISTINCT state_code) AS states FROM dw.fact_member_year WHERE coverage_year = 2008;
EXECUTE AS USER = 'test_state_05';
SELECT 'state 05 analyst' AS who, COUNT(*) AS rows_2008, COUNT(DISTINCT state_code) AS states FROM dw.fact_member_year WHERE coverage_year = 2008;
SELECT 'state 05 via exposure view' AS who, COUNT(*) AS rows_2008 FROM dw.v_member_exposure WHERE coverage_year = 2008;
REVERT;
EXECUTE AS USER = 'test_nomap';
SELECT 'analyst with no mapping' AS who, COUNT(*) AS rows_2008 FROM dw.fact_member_year WHERE coverage_year = 2008;
REVERT;

DROP USER test_state_05; DROP USER test_nomap;
DELETE sec.state_access WHERE user_name IN ('test_state_05');
GO
