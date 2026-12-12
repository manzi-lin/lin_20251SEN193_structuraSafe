-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : queries/audit_log_queries.sql
-- Purpose      : Task 4 & Deliverable (queries/) - Audit log queries inspecting
--                ALLOWED and DENIED employee DML attempts, security blocks, and
--                upcoming-month public holidays.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS queried_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- -----------------------------------------------------------------------------
-- QUERY 1: Audit Summary by Table, Operation, and Result (ALLOWED vs DENIED)
-- -----------------------------------------------------------------------------
COLUMN table_name     FORMAT A26
COLUMN operation_type FORMAT A12
COLUMN action_result  FORMAT A10

SELECT table_name,
       operation_type,
       action_result,
       COUNT(*) AS total_attempts
FROM   dml_audit_log
GROUP BY table_name, operation_type, action_result
ORDER BY table_name, operation_type, action_result;

-- -----------------------------------------------------------------------------
-- QUERY 2: Complete Chronological Audit Trail (User, Time, Table, Op, Result)
-- -----------------------------------------------------------------------------
COLUMN db_user        FORMAT A12
COLUMN event_time     FORMAT A20
COLUMN day_of_week    FORMAT A10
COLUMN record_key     FORMAT A22
COLUMN reason_message FORMAT A52

SELECT audit_log_id,
       db_user,
       TO_CHAR(event_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time,
       day_of_week,
       table_name,
       operation_type,
       action_result,
       record_key,
       reason_message
FROM   dml_audit_log
ORDER BY audit_log_id;

-- -----------------------------------------------------------------------------
-- QUERY 3: Denied DML & Security Violation Events Only
-- -----------------------------------------------------------------------------
SELECT audit_log_id,
       db_user,
       TO_CHAR(checked_business_date, 'YYYY-MM-DD') AS simulated_or_curr_dt,
       table_name,
       operation_type,
       record_key,
       reason_message
FROM   dml_audit_log
WHERE  action_result = 'DENIED'
ORDER BY audit_log_id DESC;

-- -----------------------------------------------------------------------------
-- QUERY 4: Public Holidays Inside Current + Upcoming Calendar Month Window
-- -----------------------------------------------------------------------------
COLUMN holiday_name FORMAT A46

SELECT holiday_id,
       TO_CHAR(holiday_date, 'YYYY-MM-DD (DY)', 'NLS_DATE_LANGUAGE=ENGLISH') AS holiday_day,
       holiday_name,
       holiday_scope,
       CASE
           WHEN holiday_date BETWEEN TRUNC(ADD_MONTHS(SYSDATE, 1), 'MM')
                                 AND LAST_DAY(ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1))
               THEN 'UPCOMING_MONTH'
           ELSE 'CURRENT_MONTH'
       END AS window_bucket
FROM   holidays
WHERE  holiday_date BETWEEN TRUNC(SYSDATE, 'MM')
                        AND LAST_DAY(ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1))
ORDER BY holiday_date;
