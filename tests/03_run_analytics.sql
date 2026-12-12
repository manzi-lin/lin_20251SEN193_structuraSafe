-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : tests/03_run_analytics.sql
-- Purpose      : Executes all 4 window-function analytics scripts sequentially
--                inside PDB grpd_20251sen193_lin_ssafe_db.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS analytics_run_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

@plsql\analytics\01_rank_high_risk_neighborhoods.sql
@plsql\analytics\02_lag_lead_inspection_turnaround.sql
@plsql\analytics\03_running_total_monthly_fees_fines.sql
@plsql\analytics\04_contractor_violation_share_ranking.sql
