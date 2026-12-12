-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/05_security_and_sqli_protection.sql
-- Purpose      : Task 6 - Least-privilege RBAC roles/restricted user inside
--                PDB + SQL Injection prevention procedure (strict regex
--                whitelist + bind variable execution + autonomous SQLi logging).
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF

-- -----------------------------------------------------------------------------
-- 1. LEAST-PRIVILEGE ROLE & RESTRICTED USER SETUP (Access Control)
-- -----------------------------------------------------------------------------
BEGIN
    EXECUTE IMMEDIATE 'DROP USER ssafe_viewer CASCADE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP ROLE rl_ssafe_inspector_ro';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

CREATE ROLE rl_ssafe_inspector_ro;

-- Read-only analytical views & lookup/header inspection ONLY;
-- NO INSERT/UPDATE/DELETE, NO access to DML_AUDIT_LOG or HOLIDAYS!
GRANT SELECT ON permit_applications            TO rl_ssafe_inspector_ro;
GRANT SELECT ON vw_permit_compliance_report    TO rl_ssafe_inspector_ro;
GRANT SELECT ON vw_neighborhood_safety_summary TO rl_ssafe_inspector_ro;
GRANT SELECT ON vw_active_stop_work_orders     TO rl_ssafe_inspector_ro;

CREATE USER ssafe_viewer IDENTIFIED BY ssafe_view1
    DEFAULT TABLESPACE structurasafe_data
    TEMPORARY TABLESPACE structurasafe_temp
    QUOTA 0 ON structurasafe_data;

GRANT CREATE SESSION TO ssafe_viewer;
GRANT rl_ssafe_inspector_ro TO ssafe_viewer;

-- -----------------------------------------------------------------------------
-- 2. SQL INJECTION PREVENTION PROCEDURE (Whitelist + Bind Variables + Logging)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_search_permit_safe (
    p_permit_input  IN  VARCHAR2,
    p_matched_count OUT NUMBER,
    p_status_msg    OUT VARCHAR2
)
IS
    v_clean_input VARCHAR2(100);
    v_sql         VARCHAR2(400);
BEGIN
    p_matched_count := 0;
    v_clean_input   := TRIM(p_permit_input);

    -- Layer 1: Reject NULL or any non-alphanumeric/hyphen injection payload
    IF v_clean_input IS NULL
       OR NOT REGEXP_LIKE(v_clean_input, '^[A-Za-z0-9\-]{1,30}$') THEN
        pkg_audit_security.pr_log_dml_audit(
            p_table_name => 'PERMIT_APPLICATIONS',
            p_operation  => 'SQLI_CHECK',
            p_result     => 'DENIED',
            p_record_key => SUBSTR(NVL(v_clean_input, 'NULL'), 1, 80),
            p_reason     => 'SQL Injection / malformed pattern blocked before SQL execution'
        );
        RAISE_APPLICATION_ERROR(-20650,
            'SECURITY BLOCKED: Suspect SQL injection payload or illegal characters rejected.');
    END IF;

    -- Layer 2: Parameterized bind variable execution (immune to quote/OR/UNION injection)
    v_sql := 'SELECT COUNT(*) FROM permit_applications WHERE permit_number = :bv_permit_no';
    EXECUTE IMMEDIATE v_sql INTO p_matched_count USING v_clean_input;

    pkg_audit_security.pr_log_dml_audit(
        p_table_name => 'PERMIT_APPLICATIONS',
        p_operation  => 'SQLI_CHECK',
        p_result     => 'ALLOWED',
        p_record_key => v_clean_input,
        p_reason     => 'Validated safe lookup; matched_rows=' || TO_CHAR(p_matched_count)
    );

    p_status_msg := 'SAFE LOOKUP SUCCEEDED for "' || v_clean_input
                 || '": matched ' || TO_CHAR(p_matched_count) || ' row(s).';
END sp_search_permit_safe;
/

SHOW ERRORS PROCEDURE sp_search_permit_safe

GRANT EXECUTE ON sp_search_permit_safe TO rl_ssafe_inspector_ro;
