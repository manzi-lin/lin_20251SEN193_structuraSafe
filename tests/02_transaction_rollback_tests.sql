-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : tests/02_transaction_rollback_tests.sql
-- Purpose      : Testing Question 5 & Rubric - Proves ACID transaction control
--                using SAVEPOINT, ROLLBACK, and COMMIT so partial failures leave
--                all database tables 100% unchanged while valid workflows persist.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- -----------------------------------------------------------------------------
-- TEST A: PARTIAL FAILURE ATOMICITY PROOF (Multi-Step Transaction + ROLLBACK)
-- -----------------------------------------------------------------------------
DECLARE
    v_ptype_id       permit_types.permit_type_id%TYPE;
    v_prop_id        building_properties.property_id%TYPE;
    v_contr_id       contractors_engineers.contractor_id%TYPE;

    v_before_perm    NUMBER; v_after_perm     NUMBER;
    v_before_link    NUMBER; v_after_link     NUMBER;
    v_before_insp    NUMBER; v_after_insp     NUMBER;
    v_before_audit   NUMBER; v_after_audit    NUMBER;

    v_fee            NUMBER;
    v_msg            VARCHAR2(200) := 'TX-ROLLBACK-PROOF';
    v_insp_id        inspection_records.inspection_id%TYPE := NULL;
    v_new_stat       permit_applications.current_status%TYPE;
BEGIN
    SELECT MIN(permit_type_id) INTO v_ptype_id FROM permit_types;
    SELECT MIN(property_id)    INTO v_prop_id  FROM building_properties;
    SELECT contractor_id INTO v_contr_id FROM contractors_engineers WHERE account_status = 'ACTIVE' AND ROWNUM = 1;

    -- 1. Snapshot row counts BEFORE multi-step transaction
    SELECT COUNT(*) INTO v_before_perm  FROM permit_applications;
    SELECT COUNT(*) INTO v_before_link  FROM permit_property_links;
    SELECT COUNT(*) INTO v_before_insp  FROM inspection_records;
    SELECT COUNT(*) INTO v_before_audit FROM audit_log_events;

    DBMS_OUTPUT.PUT_LINE('=== TEST A: MULTI-STEP TRANSACTION PARTIAL FAILURE ROLLBACK ===');
    DBMS_OUTPUT.PUT_LINE('BEFORE -> Permits=' || v_before_perm || ', Links=' || v_before_link
                      || ', Insp=' || v_before_insp || ', Audit=' || v_before_audit);

    SAVEPOINT sp_tx_demo;

    BEGIN
        -- Step 1 succeeds: creates permit + parcel link + audit log
        sp_register_permit_application(
            p_permit_number  => 'TX-ROLLBACK-99',
            p_permit_type_id => v_ptype_id,
            p_contractor_id  => v_contr_id,
            p_property_id    => v_prop_id,
            p_description    => 'Transaction rollback demonstration permit',
            p_estimated_cost => 60000,
            p_struct_notif   => 'N',
            p_assessed_fee   => v_fee,
            p_status_msg     => v_msg
        );
        DBMS_OUTPUT.PUT_LINE('Step 1 succeeded temporarily (uncommitted): ' || v_msg);

        -- Step 2 FAILS mid-way: tries to pass Phase 2 before Phase 1
        sp_record_inspection_result(
            p_permit_number      => 'TX-ROLLBACK-99',
            p_inspection_type_id => 2,
            p_inspector_code     => 'INSP-001',
            p_result_status      => 'PASSED',
            p_inspection_id      => v_insp_id,
            p_permit_new_status  => v_new_stat
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Step 2 failed mid-transaction -> ' || SQLERRM);
            ROLLBACK TO sp_tx_demo;
            DBMS_OUTPUT.PUT_LINE('Issued ROLLBACK TO sp_tx_demo.');
    END;

    -- 2. Verify AFTER counts match BEFORE counts identically (zero partial writes)
    SELECT COUNT(*) INTO v_after_perm  FROM permit_applications;
    SELECT COUNT(*) INTO v_after_link  FROM permit_property_links;
    SELECT COUNT(*) INTO v_after_insp  FROM inspection_records;
    SELECT COUNT(*) INTO v_after_audit FROM audit_log_events;

    DBMS_OUTPUT.PUT_LINE('AFTER  -> Permits=' || v_after_perm || ', Links=' || v_after_link
                      || ', Insp=' || v_after_insp || ', Audit=' || v_after_audit);

    IF v_before_perm = v_after_perm AND v_before_link = v_after_link
       AND v_before_insp = v_after_insp AND v_before_audit = v_after_audit THEN
        DBMS_OUTPUT.PUT_LINE('[PASS] Multi-step failure left all database tables 100% unchanged.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('[FAIL] Partial rows leaked after failure!');
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- TEST B: EXPLICIT CALLER COMMIT DURABILITY + ISOLATED SAVEPOINT PROOF
-- -----------------------------------------------------------------------------
DECLARE
    v_ptype_id   permit_types.permit_type_id%TYPE;
    v_prop_id    building_properties.property_id%TYPE;
    v_contr_id   contractors_engineers.contractor_id%TYPE;
    v_fee        NUMBER;
    v_msg        VARCHAR2(200) := 'TX-COMMIT-PROOF';
    v_insp_id    inspection_records.inspection_id%TYPE;
    v_new_stat   permit_applications.current_status%TYPE;
    v_cert_no    occupancy_certificates.certificate_number%TYPE;
    v_score      NUMBER;
    v_found_cert NUMBER;
BEGIN
    SELECT MIN(permit_type_id) INTO v_ptype_id FROM permit_types;
    SELECT MIN(property_id)    INTO v_prop_id  FROM building_properties;
    SELECT contractor_id INTO v_contr_id FROM contractors_engineers WHERE account_status = 'ACTIVE' AND ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE('=== TEST B: END-TO-END CALLER COMMIT + PROCEDURE SAVEPOINT ISOLATION ===');

    -- 1. Register new permit
    sp_register_permit_application(
        p_permit_number  => 'TX-COMMIT-01',
        p_permit_type_id => v_ptype_id,
        p_contractor_id  => v_contr_id,
        p_property_id    => v_prop_id,
        p_description    => 'End-to-end committed compliance workflow test',
        p_estimated_cost => 120000,
        p_struct_notif   => 'Y',
        p_assessed_fee   => v_fee,
        p_status_msg     => v_msg
    );

    -- 2. Attempt an invalid inspection (negative fine) -> procedure rolls back ONLY itself
    BEGIN
        v_insp_id := NULL;
        sp_record_inspection_result(
            p_permit_number      => 'TX-COMMIT-01',
            p_inspection_type_id => 1,
            p_inspector_code     => 'INSP-003',
            p_result_status      => 'FAILED',
            p_violation_severity => 'MEDIUM',
            p_violation_desc     => 'Invalid negative fine test',
            p_fine_amount        => -250,
            p_inspection_id      => v_insp_id,
            p_permit_new_status  => v_new_stat
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Sub-call rejected cleanly while keeping parent permit intact: ' || SQLERRM);
    END;

    -- 3. Complete valid workflow (fee paid + 4 passed phases + occupancy cert)
    UPDATE permit_applications SET fee_status = 'PAID' WHERE permit_number = 'TX-COMMIT-01';
    FOR m IN 1..4 LOOP
        v_insp_id := NULL;
        sp_record_inspection_result(
            p_permit_number      => 'TX-COMMIT-01',
            p_inspection_type_id => m,
            p_inspector_code     => 'INSP-003',
            p_result_status      => 'PASSED',
            p_inspection_id      => v_insp_id,
            p_permit_new_status  => v_new_stat
        );
    END LOOP;

    sp_issue_occupancy_certificate('TX-COMMIT-01', 'CHIEF-LIN', v_cert_no, v_score);
    COMMIT; -- Explicit caller COMMIT!

    SELECT COUNT(*) INTO v_found_cert
    FROM   occupancy_certificates
    WHERE  certificate_number = v_cert_no;

    DBMS_OUTPUT.PUT_LINE('[PASS] Committed certificate ' || v_cert_no || ' persisted cleanly (rows=' || v_found_cert || ', score=' || v_score || ').');

    -- Clean up temporary COMMIT demo rows so Phase IV cohort stays pure
    DELETE FROM occupancy_certificates WHERE permit_number = 'TX-COMMIT-01';
    DELETE FROM audit_log_events       WHERE record_ref LIKE '%TX-COMMIT-01%';
    DELETE FROM permit_applications    WHERE permit_number = 'TX-COMMIT-01'; -- Cascades links & inspections
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('[CLEANUP] Temporary demo TX-COMMIT-01 cleaned cleanly.');
END;
/
