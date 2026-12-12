-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/tests/08_constraint_tests.sql
-- Purpose      : Task 3 - Prove every constraint type (PK, FK, NOT NULL,
--                UNIQUE, CHECK, DEFAULT) rejects invalid DML with exact Oracle
--                error codes, while leaving valid production data untouched.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET AUTOCOMMIT OFF
SET LINESIZE 180

SHOW CON_NAME
SHOW USER

-- -----------------------------------------------------------------------------
-- TEST 1: PRIMARY KEY VIOLATION (ORA-00001 on PK_PERMIT_TYPES)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO permit_types (permit_type_id, permit_type_definition)
    VALUES (4, 'duplicate permit type code');
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: PK test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - PK Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 2: UNIQUE CONSTRAINT VIOLATION (ORA-00001 on UQ_CONTRACTORS_LICENSE_NO)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO contractors_engineers (
        license_no, engineer_code, specialization, license_expiry, account_status
    ) VALUES (
        'SF-ENG-10001', 'ENG-DUP', 'Structural', DATE '2028-12-31', 'ACTIVE'
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: UNIQUE test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - UNIQUE Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 3: FOREIGN KEY VIOLATION (ORA-02291 on FK_PAPP_PTYPE)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO permit_applications (
        permit_number, permit_type_id, permit_creation_date, current_status
    ) VALUES (
        'TEST-FK-999', 999, SYSDATE, 'FILED'
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: FK test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - FK Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 4: NOT NULL CONSTRAINT VIOLATION (ORA-01400 on NN_CONTR_LICENSE)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO contractors_engineers (
        license_no, engineer_code, specialization, license_expiry
    ) VALUES (
        NULL, 'ENG-NULL-LIC', 'Civil', DATE '2028-12-31'
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: NOT NULL test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - NOT NULL Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 5: CHECK CONSTRAINT VIOLATION - Negative Cost (ORA-02290 on CK_PAPP_EST_COST)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO permit_applications (
        permit_number, permit_type_id, permit_creation_date, estimated_cost
    ) VALUES (
        'TEST-CK-COST', 4, SYSDATE, -500
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: CHECK cost test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - CHECK Cost Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 6: CHECK CONSTRAINT VIOLATION - Invalid Severity (ORA-02290 on CK_VIOL_SEVERITY)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO structural_violations (
        inspection_id, severity_level, violation_description, remediation_deadline
    ) VALUES (
        (SELECT MIN(inspection_id) FROM inspection_records),
        'EXTREME_UNKNOWN',
        'Invalid severity test',
        SYSDATE + 14
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: CHECK severity test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - CHECK Severity Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 7: CHECK CONSTRAINT VIOLATION - Completed < Issued Date (CK_PAPP_DATES)
-- -----------------------------------------------------------------------------
BEGIN
    INSERT INTO permit_applications (
        permit_number, permit_type_id, permit_creation_date, issued_date, completed_date
    ) VALUES (
        'TEST-CK-DATE', 4, DATE '2026-01-01', DATE '2026-06-15', DATE '2026-05-01'
    );
    DBMS_OUTPUT.PUT_LINE('UNEXPECTED: CHECK date test succeeded');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - CHECK Date Rejected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- TEST 8: DEFAULT VALUE VERIFICATION (Defaults applied when omitted on INSERT)
-- -----------------------------------------------------------------------------
SAVEPOINT sp_default_test;

INSERT INTO permit_applications (
    permit_number, permit_type_id, permit_creation_date
) VALUES (
    'TEST-DEFAULT-01', 4, SYSDATE
);

SELECT permit_number,
       current_status,
       structural_notification,
       fire_only_permit,
       assessed_permit_fee,
       fee_status
FROM   permit_applications
WHERE  permit_number = 'TEST-DEFAULT-01';

ROLLBACK TO sp_default_test;
