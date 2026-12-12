-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/tests/09_cascade_tests.sql
-- Purpose      : Task 4 - Demonstrate all three Oracle referential actions live
--                on isolated test rows (ON DELETE CASCADE, ON DELETE SET NULL,
--                and NO ACTION), then roll back cleanly.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET AUTOCOMMIT OFF
SET LINESIZE 180

SHOW CON_NAME
SHOW USER

-- Create isolated test records under a SAVEPOINT so production rows are untouched
SAVEPOINT sp_referential_demo;

DECLARE
    v_test_contr_id NUMBER;
    v_test_insp_id  NUMBER;
    v_cnt           NUMBER;
BEGIN
    -- Setup isolated parent & child records
    INSERT INTO contractors_engineers (
        license_no, engineer_code, specialization, license_expiry, account_status
    ) VALUES (
        'SF-DEMO-99999', 'ENG-DEMO', 'Structural', DATE '2029-12-31', 'ACTIVE'
    ) RETURNING contractor_id INTO v_test_contr_id;

    INSERT INTO permit_applications (
        permit_number, permit_type_id, contractor_id, permit_creation_date, current_status
    ) VALUES (
        'DEMO-PERM-001', 4, v_test_contr_id, SYSDATE, 'ISSUED'
    );

    INSERT INTO permit_applications (
        permit_number, permit_type_id, contractor_id, permit_creation_date, current_status
    ) VALUES (
        'DEMO-PERM-002', 4, v_test_contr_id, SYSDATE, 'COMPLETE'
    );

    INSERT INTO inspection_records (
        permit_number, inspection_type_id, inspector_code, scheduled_date, inspection_date, result_status
    ) VALUES (
        'DEMO-PERM-001', 1, 'INSP-DEMO', SYSDATE - 2, SYSDATE - 1, 'FAILED'
    ) RETURNING inspection_id INTO v_test_insp_id;

    INSERT INTO structural_violations (
        inspection_id, severity_level, violation_description, remediation_deadline, fine_amount, fine_status
    ) VALUES (
        v_test_insp_id, 'HIGH', 'Demo violation linked to DEMO-PERM-001', SYSDATE + 15, 2000, 'UNPAID'
    );

    INSERT INTO occupancy_certificates (
        permit_number, certificate_number, issue_date, approved_by_code
    ) VALUES (
        'DEMO-PERM-002', 'CERT-DEMO-99999', SYSDATE, 'CHIEF-DEMO'
    );

    DBMS_OUTPUT.PUT_LINE('=== DEMO SETUP COMPLETE ===');

    -- -------------------------------------------------------------------------
    -- 1. DEMONSTRATE ON DELETE SET NULL (FK_PAPP_CONTR)
    -- Deleting parent contractor sets child PERMIT_APPLICATIONS.contractor_id = NULL
    -- -------------------------------------------------------------------------
    DELETE FROM contractors_engineers WHERE contractor_id = v_test_contr_id;

    SELECT COUNT(*) INTO v_cnt
    FROM   permit_applications
    WHERE  permit_number = 'DEMO-PERM-001' AND contractor_id IS NULL;

    DBMS_OUTPUT.PUT_LINE('[1. ON DELETE SET NULL] Deleted contractor ' || v_test_contr_id ||
                         '; DEMO-PERM-001 still exists with contractor_id IS NULL count = ' || v_cnt);

    -- -------------------------------------------------------------------------
    -- 2. DEMONSTRATE ON DELETE CASCADE (FK_IREC_PERMIT & FK_VIOL_IREC)
    -- Deleting DEMO-PERM-001 automatically cascades to INSPECTION_RECORDS & STRUCTURAL_VIOLATIONS
    -- -------------------------------------------------------------------------
    DELETE FROM permit_applications WHERE permit_number = 'DEMO-PERM-001';

    SELECT COUNT(*) INTO v_cnt FROM inspection_records WHERE permit_number = 'DEMO-PERM-001';
    DBMS_OUTPUT.PUT_LINE('[2. ON DELETE CASCADE] Child INSPECTION_RECORDS remaining for DEMO-PERM-001 = ' || v_cnt);

    SELECT COUNT(*) INTO v_cnt FROM structural_violations WHERE inspection_id = v_test_insp_id;
    DBMS_OUTPUT.PUT_LINE('[2. ON DELETE CASCADE] Grandchild STRUCTURAL_VIOLATIONS remaining = ' || v_cnt);

    -- -------------------------------------------------------------------------
    -- 3. DEMONSTRATE NO ACTION (FK_OCERT_PERMIT)
    -- Attempting to delete DEMO-PERM-002 while it has an Occupancy Certificate is REJECTED
    -- -------------------------------------------------------------------------
    BEGIN
        DELETE FROM permit_applications WHERE permit_number = 'DEMO-PERM-002';
        DBMS_OUTPUT.PUT_LINE('UNEXPECTED: NO ACTION delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[3. NO ACTION Rejected] Cannot delete certified permit DEMO-PERM-002 -> ' || SQLERRM);
    END;
END;
/

ROLLBACK TO sp_referential_demo;
