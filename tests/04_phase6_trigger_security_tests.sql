-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : tests/04_phase6_trigger_security_tests.sql
-- Purpose      : Proves ALL Phase VI Required Tests:
--                1) Weekday INSERT/UPDATE/DELETE DENIED (Compound + Simple)
--                2) Weekend INSERT/UPDATE/DELETE ALLOWED
--                3) Holiday (upcoming month + weekend holiday) INSERT DENIED
--                4) SQL Injection attempt blocked (ORA-20650) + safe bind demo
--                5) Least-privilege user (ssafe_viewer) blocked on restricted ops
--                6) Audit log records EVERY ALLOWED & DENIED attempt
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 100

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- Clear prior audit log rows cleanly if re-running demo tests
DELETE FROM dml_audit_log;
COMMIT;

-- -----------------------------------------------------------------------------
-- PART 1: TRIGGER RULE TESTS (WEEKDAY DENIED, WEEKEND ALLOWED, HOLIDAY DENIED)
-- -----------------------------------------------------------------------------
DECLARE
    v_ptype_id  permit_types.permit_type_id%TYPE;
    v_contr_id  contractors_engineers.contractor_id%TYPE;
    v_verdict   VARCHAR2(200);
    v_insp_id   inspection_records.inspection_id%TYPE;
BEGIN
    SELECT MIN(permit_type_id) INTO v_ptype_id FROM permit_types;
    SELECT contractor_id INTO v_contr_id FROM contractors_engineers WHERE account_status = 'ACTIVE' AND ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE('=== 1. FUNCTION TEST (WEEKDAY / WEEKEND / UPCOMING HOLIDAY) ===');
    DBMS_OUTPUT.PUT_LINE('Mon 2026-12-14 -> ' || fn_check_weekday_or_holiday(DATE '2026-12-14'));
    DBMS_OUTPUT.PUT_LINE('Sat 2026-12-12 -> ' || fn_check_weekday_or_holiday(DATE '2026-12-12'));
    DBMS_OUTPUT.PUT_LINE('Fri 2027-01-01 (New Year Holiday, Anchor 2026-12-12) -> '
        || pkg_audit_security.fn_check_dml_window(DATE '2027-01-01', DATE '2026-12-12'));
    DBMS_OUTPUT.PUT_LINE('Sat 2026-12-26 (Weekend Holiday, Anchor 2026-12-12) -> '
        || pkg_audit_security.fn_check_dml_window(DATE '2026-12-26', DATE '2026-12-12'));

    -- =========================================================================
    -- 2. WEEKDAY DML DENIED (Mon 2026-12-14): INSERT, UPDATE, DELETE
    -- =========================================================================
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== 2. WEEKDAY (MON 2026-12-14): INSERT / UPDATE / DELETE DENIED ===');
    pkg_audit_security.set_test_date(DATE '2026-12-14', DATE '2026-12-12');

    -- 2a. Compound Trigger INSERT denied
    BEGIN
        INSERT INTO permit_applications (
            permit_number, permit_type_id, contractor_id, permit_creation_date, current_status
        ) VALUES ('PH6-WD-DENY-01', v_ptype_id, v_contr_id, SYSDATE, 'FILED');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - Weekday INSERT] ' || SQLERRM);
    END;

    -- 2b. Compound Trigger UPDATE denied
    BEGIN
        UPDATE permit_applications SET description = 'Weekday hack edit' WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - Weekday UPDATE] ' || SQLERRM);
    END;

    -- 2c. Compound Trigger DELETE denied
    BEGIN
        DELETE FROM permit_applications WHERE permit_number = 'M893328';
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - Weekday DELETE] ' || SQLERRM);
    END;

    -- 2d. Simple Trigger INSERT denied on INSPECTION_RECORDS
    BEGIN
        INSERT INTO inspection_records (
            permit_number, inspection_type_id, inspector_code, scheduled_date, result_status
        ) VALUES ('M893328', 1, 'INSP-099', TRUNC(SYSDATE), 'SCHEDULED');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - Simple Trigger Weekday INSERT] ' || SQLERRM);
    END;

    -- =========================================================================
    -- 3. UPCOMING-MONTH PUBLIC HOLIDAY DENIED (Fri 2027-01-01 & Sat 2026-12-26)
    -- =========================================================================
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== 3. PUBLIC HOLIDAY DENIED ===');
    pkg_audit_security.set_test_date(DATE '2027-01-01', DATE '2026-12-12');
    BEGIN
        INSERT INTO permit_applications (
            permit_number, permit_type_id, contractor_id, permit_creation_date, current_status
        ) VALUES ('PH6-HOL-DENY-01', v_ptype_id, v_contr_id, SYSDATE, 'FILED');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - New Year Holiday INSERT] ' || SQLERRM);
    END;

    pkg_audit_security.set_test_date(DATE '2026-12-26', DATE '2026-12-12');
    BEGIN
        INSERT INTO structural_violations (
            inspection_id, severity_level, violation_description, remediation_deadline, fine_amount, fine_status
        ) SELECT MIN(inspection_id), 'LOW', 'Holiday test', TRUNC(SYSDATE) + 7, 100, 'UNPAID' FROM inspection_records;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - Weekend-Holiday INSERT] ' || SQLERRM);
    END;

    -- =========================================================================
    -- 4. NON-HOLIDAY WEEKEND ALLOWED (Sat 2026-12-12): INSERT -> UPDATE -> DELETE
    -- =========================================================================
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== 4. NON-HOLIDAY WEEKEND (SAT 2026-12-12): INSERT / UPDATE / DELETE ALLOWED ===');
    pkg_audit_security.set_test_date(DATE '2026-12-12', DATE '2026-12-12');

    INSERT INTO permit_applications (
        permit_number, permit_type_id, contractor_id, permit_creation_date, current_status, assessed_permit_fee
    ) VALUES ('PH6-WKND-01', v_ptype_id, v_contr_id, TRUNC(SYSDATE), 'FILED', 150);
    DBMS_OUTPUT.PUT_LINE('[PASS - Weekend INSERT] Created PH6-WKND-01 successfully.');

    UPDATE permit_applications
    SET    description = 'Updated safely during approved weekend window'
    WHERE  permit_number = 'PH6-WKND-01';
    DBMS_OUTPUT.PUT_LINE('[PASS - Weekend UPDATE] Updated PH6-WKND-01 (' || SQL%ROWCOUNT || ' row).');

    INSERT INTO inspection_records (
        permit_number, inspection_type_id, inspector_code, scheduled_date, result_status
    ) VALUES ('PH6-WKND-01', 1, 'INSP-001', TRUNC(SYSDATE), 'SCHEDULED')
    RETURNING inspection_id INTO v_insp_id;
    DBMS_OUTPUT.PUT_LINE('[PASS - Weekend Simple Trigger INSERT] Added inspection_id=' || v_insp_id);

    -- Clean up synthetic weekend permit (cascades inspection_records cleanly)
    DELETE FROM permit_applications WHERE permit_number = 'PH6-WKND-01';
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('[PASS - Weekend DELETE] Cleaned up PH6-WKND-01 cleanly.');

    -- Always restore real clock
    pkg_audit_security.clear_test_date;
EXCEPTION
    WHEN OTHERS THEN
        pkg_audit_security.clear_test_date;
        RAISE;
END;
/

-- -----------------------------------------------------------------------------
-- PART 2: SQL INJECTION TEST (VULNERABLE COMPARISON VS. SAFE BIND/WHITELIST)
-- -----------------------------------------------------------------------------
DECLARE
    v_cnt      NUMBER;
    v_msg      VARCHAR2(300);
    v_raw_vuln NUMBER;
    v_payload  VARCHAR2(100) := '201802151371'' OR ''1''=''1';
BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== 5. SQL INJECTION PREVENTION & DEMONSTRATION ===');

    -- Contrast: What unparameterized concatenation returns for the payload
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM permit_applications WHERE permit_number = ''' || v_payload || ''''
    INTO v_raw_vuln;
    DBMS_OUTPUT.PUT_LINE('[DEMO - Unsanitized Concatenation Risk] Payload returned ALL ' || v_raw_vuln || ' rows!');

    -- Legitimate lookup via hardened sp_search_permit_safe
    sp_search_permit_safe('M893328', v_cnt, v_msg);
    DBMS_OUTPUT.PUT_LINE('[PASS - Safe Lookup] ' || v_msg);

    -- Malicious SQLi Attempt 1: Boolean Tautology
    BEGIN
        sp_search_permit_safe(v_payload, v_cnt, v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - SQLi Tautology Blocked] ' || SQLERRM);
    END;

    -- Malicious SQLi Attempt 2: Stacked DDL Drop
    BEGIN
        sp_search_permit_safe('M893328; DROP TABLE permit_applications--', v_cnt, v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS - SQLi DDL Injection Blocked] ' || SQLERRM);
    END;
END;
/

-- -----------------------------------------------------------------------------
-- PART 3: RESTRICTED USER PRIVILEGE BLOCKING TEST (SSAFE_VIEWER)
-- -----------------------------------------------------------------------------
PROMPT === 6. LEAST-PRIVILEGE ACCESS CONTROL TEST (CONNECT AS SSAFE_VIEWER) ===
CONNECT ssafe_viewer/ssafe_view1@localhost:1521/grpd_20251sen193_lin_ssafe_db

SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb_name, USER AS current_user FROM dual;

-- Allowed: Read compliance reporting view
SELECT COUNT(*) AS visible_compliance_rows FROM lin_admin.vw_permit_compliance_report;

-- Blocked #1: Restricted user attempts INSERT into PERMIT_APPLICATIONS
INSERT INTO lin_admin.permit_applications (permit_number, permit_type_id, permit_creation_date)
VALUES ('UNAUTH-01', 1, SYSDATE);

-- Blocked #2: Restricted user attempts tampering with DML_AUDIT_LOG
DELETE FROM lin_admin.dml_audit_log;

-- Blocked #3: Restricted user attempts altering HOLIDAYS
INSERT INTO lin_admin.holidays (holiday_date, holiday_name)
VALUES (DATE '2027-03-01', 'Fake Holiday');

-- Reconnect as LIN_ADMIN and inspect full audit trail
CONNECT lin_admin/lin@localhost:1521/grpd_20251sen193_lin_ssafe_db
@queries\audit_log_queries.sql
