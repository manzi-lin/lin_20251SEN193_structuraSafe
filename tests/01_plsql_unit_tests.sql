-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : tests/01_plsql_unit_tests.sql
-- Purpose      : Compilation verification + Automated Normal, Edge-Case, and
--                Invalid-Input tests for ALL Phase V Functions, Procedures,
--                Explicit Cursor/Bulk Processing, and pkg_compliance_engine.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 100

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS tested_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- -----------------------------------------------------------------------------
-- PART 1: COMPILATION & OBJECT STATUS CHECK (Design Question 7)
-- -----------------------------------------------------------------------------
COLUMN object_name FORMAT A34
COLUMN object_type FORMAT A16
COLUMN status      FORMAT A10

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;

SELECT COUNT(*) AS compilation_error_count
FROM   user_errors;

-- -----------------------------------------------------------------------------
-- PART 2: COMPREHENSIVE UNIT TESTS (Normal, Edge-Case, Invalid Inputs)
-- -----------------------------------------------------------------------------
SAVEPOINT sp_unit_tests_start;

DECLARE
    v_ptype_id        permit_types.permit_type_id%TYPE;
    v_prop_id         building_properties.property_id%TYPE;
    v_active_contr    contractors_engineers.contractor_id%TYPE;
    v_active_expiry   contractors_engineers.license_expiry%TYPE;
    v_expired_contr   contractors_engineers.contractor_id%TYPE;
    v_susp_contr      contractors_engineers.contractor_id%TYPE;
    v_comp_permit     permit_applications.permit_number%TYPE;
    v_stop_permit     permit_applications.permit_number%TYPE;

    v_fee             NUMBER;
    v_status_str      VARCHAR2(200);
    v_score           NUMBER;
    v_insp_id         inspection_records.inspection_id%TYPE;
    v_insp_id_2       inspection_records.inspection_id%TYPE;
    v_new_status      permit_applications.current_status%TYPE;
    v_cert_no         occupancy_certificates.certificate_number%TYPE;
    v_viol_id         structural_violations.violation_id%TYPE;
    v_running_added   NUMBER := 0;
    v_rows_updated    NUMBER := 0;
    v_pay_ref         VARCHAR2(120);
    v_restored        VARCHAR2(10);
    v_sweep_cnt       NUMBER;
    v_sweep_avg       NUMBER;

    PROCEDURE log_result (p_tc IN VARCHAR2, p_status IN VARCHAR2, p_detail IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_tc, 14) || ' | ' || RPAD(p_status, 6) || ' | ' || p_detail);
    END log_result;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STRUCTURASAFE PHASE V UNIT TEST SUITE ===');

    -- Discover real reference keys from populated Phase IV tables
    SELECT MIN(permit_type_id) INTO v_ptype_id FROM permit_types;
    SELECT MIN(property_id)    INTO v_prop_id  FROM building_properties;

    SELECT contractor_id, license_expiry
    INTO   v_active_contr, v_active_expiry
    FROM   contractors_engineers
    WHERE  account_status = 'ACTIVE' AND ROWNUM = 1;

    SELECT contractor_id INTO v_expired_contr FROM contractors_engineers WHERE account_status = 'EXPIRED'   AND ROWNUM = 1;
    SELECT contractor_id INTO v_susp_contr    FROM contractors_engineers WHERE account_status = 'SUSPENDED' AND ROWNUM = 1;

    SELECT permit_number INTO v_comp_permit FROM permit_applications WHERE current_status = 'COMPLETE'        AND ROWNUM = 1;
    SELECT permit_number INTO v_stop_permit FROM permit_applications WHERE current_status = 'STOP_WORK_ORDER' AND ROWNUM = 1;

    -- =========================================================================
    -- 1. FUNCTION: fn_calc_permit_fee
    -- =========================================================================
    v_fee := fn_calc_permit_fee(100000, v_ptype_id, 'Y'); -- 100k * (1.5% + 0.5%) = 2000
    log_result('FN1-NORMAL', CASE WHEN v_fee = 2000 THEN 'PASS' ELSE 'FAIL' END,
        'Cost=100000, Struct=Y -> Expected=2000, Actual=' || v_fee);

    v_fee := fn_calc_permit_fee(0, v_ptype_id, 'N'); -- Floor $150
    log_result('FN1-EDGE', CASE WHEN v_fee = 150 THEN 'PASS' ELSE 'FAIL' END,
        'Cost=0 (min floor boundary) -> Expected=150, Actual=' || v_fee);

    BEGIN
        v_fee := fn_calc_permit_fee(-500, v_ptype_id, 'N');
        log_result('FN1-INVALID', 'FAIL', 'Negative cost should have raised -20001');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('FN1-INVALID', CASE WHEN SQLCODE = -20001 THEN 'PASS' ELSE 'FAIL' END,
                'Negative cost rejected -> ' || SQLERRM);
    END;

    -- =========================================================================
    -- 2. FUNCTION: fn_validate_contractor
    -- =========================================================================
    v_status_str := fn_validate_contractor(v_active_contr, v_active_expiry);
    log_result('FN2-NORMAL', CASE WHEN v_status_str = 'VALID' THEN 'PASS' ELSE 'FAIL' END,
        'Active contractor on exact expiry date -> Actual=' || v_status_str);

    v_status_str := fn_validate_contractor(v_active_contr, v_active_expiry + 1);
    log_result('FN2-EDGE', CASE WHEN v_status_str = 'EXPIRED' THEN 'PASS' ELSE 'FAIL' END,
        'Active contractor 1 day past expiry -> Actual=' || v_status_str);

    v_status_str := fn_validate_contractor(v_susp_contr, SYSDATE);
    log_result('FN2-INVALID1', CASE WHEN v_status_str = 'SUSPENDED' THEN 'PASS' ELSE 'FAIL' END,
        'Suspended contractor check -> Actual=' || v_status_str);

    v_status_str := fn_validate_contractor(999999, SYSDATE);
    log_result('FN2-INVALID2', CASE WHEN v_status_str = 'NOT_FOUND' THEN 'PASS' ELSE 'FAIL' END,
        'Unknown contractor ID 999999 -> Actual=' || v_status_str);

    -- =========================================================================
    -- 3. PROCEDURE: sp_register_permit_application (IN, OUT, IN OUT)
    -- =========================================================================
    v_status_str := 'UT-INTAKE-01';
    sp_register_permit_application(
        p_permit_number  => 'PH5-UT-PERM-01',
        p_permit_type_id => v_ptype_id,
        p_contractor_id  => v_active_contr,
        p_property_id    => v_prop_id,
        p_description    => 'Seismic steel brace retrofit test intake',
        p_estimated_cost => 80000,
        p_struct_notif   => 'Y',
        p_assessed_fee   => v_fee,
        p_status_msg     => v_status_str
    );
    log_result('SP5-NORMAL', CASE WHEN v_fee = 1600 THEN 'PASS' ELSE 'FAIL' END, v_status_str);

    v_status_str := 'UT-EDGE-ZERO';
    sp_register_permit_application(
        p_permit_number  => 'PH5-UT-PERM-02',
        p_permit_type_id => v_ptype_id,
        p_contractor_id  => v_active_contr,
        p_property_id    => v_prop_id,
        p_description    => 'Zero valuation boundary intake',
        p_estimated_cost => 0,
        p_struct_notif   => 'N',
        p_assessed_fee   => v_fee,
        p_status_msg     => v_status_str
    );
    log_result('SP5-EDGE', CASE WHEN v_fee = 150 THEN 'PASS' ELSE 'FAIL' END, v_status_str);

    BEGIN
        v_status_str := 'UT-BAD-CONTR';
        sp_register_permit_application(
            p_permit_number  => 'PH5-UT-BAD-01',
            p_permit_type_id => v_ptype_id,
            p_contractor_id  => v_expired_contr,
            p_property_id    => v_prop_id,
            p_description    => 'Should reject expired contractor',
            p_estimated_cost => 50000,
            p_struct_notif   => 'N',
            p_assessed_fee   => v_fee,
            p_status_msg     => v_status_str
        );
        log_result('SP5-INVALID', 'FAIL', 'Expired contractor should fail with -20004');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('SP5-INVALID', CASE WHEN SQLCODE = -20004 THEN 'PASS' ELSE 'FAIL' END,
                'Expired contractor rejected -> ' || SQLERRM);
    END;

    -- =========================================================================
    -- 4. FUNCTION: fn_is_milestone_ready & PROCEDURE: sp_record_inspection_result
    -- =========================================================================
    v_status_str := fn_is_milestone_ready('PH5-UT-PERM-01', 1);
    log_result('FN3-NORMAL', CASE WHEN v_status_str = 'READY' THEN 'PASS' ELSE 'FAIL' END,
        'Phase 1 readiness on new permit -> Actual=' || v_status_str);

    v_status_str := fn_is_milestone_ready('PH5-UT-PERM-01', 2);
    log_result('FN3-BLOCKED', CASE WHEN v_status_str = 'MISSING_PREREQUISITE' THEN 'PASS' ELSE 'FAIL' END,
        'Phase 2 readiness before Phase 1 PASS -> Actual=' || v_status_str);

    v_status_str := fn_is_milestone_ready(v_stop_permit, 1);
    log_result('FN3-STOPPED', CASE WHEN v_status_str = 'PERMIT_STOPPED' THEN 'PASS' ELSE 'FAIL' END,
        'Stopped permit check -> Actual=' || v_status_str);

    -- Invalid: Attempt Phase 2 out of sequence
    BEGIN
        v_insp_id := NULL;
        sp_record_inspection_result(
            p_permit_number      => 'PH5-UT-PERM-01',
            p_inspection_type_id => 2,
            p_inspector_code     => 'INSP-007',
            p_result_status      => 'PASSED',
            p_inspection_id      => v_insp_id,
            p_permit_new_status  => v_new_status
        );
        log_result('SP6-INVALID1', 'FAIL', 'Skipping Phase 1 should raise -20010');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('SP6-INVALID1', CASE WHEN SQLCODE = -20010 THEN 'PASS' ELSE 'FAIL' END,
                'Out-of-order Phase 2 blocked -> ' || SQLERRM);
    END;

    -- Normal: Pass Phase 1, then Pass Phases 2, 3, 4 on PH5-UT-PERM-01
    FOR m IN 1..4 LOOP
        v_insp_id := NULL;
        sp_record_inspection_result(
            p_permit_number      => 'PH5-UT-PERM-01',
            p_inspection_type_id => m,
            p_inspector_code     => 'INSP-007',
            p_result_status      => 'PASSED',
            p_audit_notes        => 'Phase ' || m || ' verified compliant.',
            p_inspection_id      => v_insp_id,
            p_permit_new_status  => v_new_status
        );
    END LOOP;
    log_result('SP6-NORMAL', CASE WHEN v_insp_id IS NOT NULL THEN 'PASS' ELSE 'FAIL' END,
        'Phases 1..4 PASSED sequentially; last insp_id=' || v_insp_id);

    -- Edge: Fail Phase 1 on PH5-UT-PERM-02 with CRITICAL_STOP_WORK -> triggers STOP_WORK_ORDER
    v_insp_id := NULL;
    sp_record_inspection_result(
        p_permit_number      => 'PH5-UT-PERM-02',
        p_inspection_type_id => 1,
        p_inspector_code     => 'INSP-009',
        p_result_status      => 'FAILED',
        p_audit_notes        => 'Footing rebar spacing below minimum spec.',
        p_violation_severity => 'CRITICAL_STOP_WORK',
        p_violation_desc     => 'Critical rebar non-compliance at footing.',
        p_fine_amount        => 5000,
        p_inspection_id      => v_insp_id,
        p_permit_new_status  => v_new_status
    );
    log_result('SP6-CRITICAL', CASE WHEN v_new_status = 'STOP_WORK_ORDER' THEN 'PASS' ELSE 'FAIL' END,
        'Critical failure escalated PH5-UT-PERM-02 to ' || v_new_status);

    -- =========================================================================
    -- 5. FUNCTION: fn_get_permit_compliance_score
    -- =========================================================================
    v_score := fn_get_permit_compliance_score('PH5-UT-PERM-02');
    log_result('FN4-EDGE', CASE WHEN v_score <= 25 THEN 'PASS' ELSE 'FAIL' END,
        'STOP_WORK_ORDER score cap check -> Score=' || v_score);

    BEGIN
        v_score := fn_get_permit_compliance_score('DOES-NOT-EXIST');
        log_result('FN4-INVALID', 'FAIL', 'Missing permit should raise -20006');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('FN4-INVALID', CASE WHEN SQLCODE = -20006 THEN 'PASS' ELSE 'FAIL' END,
                'Missing permit rejected -> ' || SQLERRM);
    END;

    -- =========================================================================
    -- 6. PROCEDURE: sp_issue_occupancy_certificate
    -- =========================================================================
    -- Invalid: Permit fee still UNPAID on PH5-UT-PERM-01
    BEGIN
        sp_issue_occupancy_certificate('PH5-UT-PERM-01', 'CHIEF-01', v_cert_no, v_score);
        log_result('SP7-INVALID', 'FAIL', 'Unpaid fee should block occupancy (-20022)');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('SP7-INVALID', CASE WHEN SQLCODE = -20022 THEN 'PASS' ELSE 'FAIL' END,
                'Unpaid fee blocked occupancy -> ' || SQLERRM);
    END;

    -- Settle permit fee -> Normal occupancy grant succeeds
    UPDATE permit_applications SET fee_status = 'PAID' WHERE permit_number = 'PH5-UT-PERM-01';
    sp_issue_occupancy_certificate('PH5-UT-PERM-01', 'CHIEF-01', v_cert_no, v_score);
    log_result('SP7-NORMAL', CASE WHEN v_cert_no LIKE 'OC-%' AND v_score = 100 THEN 'PASS' ELSE 'FAIL' END,
        'Issued ' || v_cert_no || ' with compliance score=' || v_score);

    -- =========================================================================
    -- 7. PROCEDURE: sp_batch_assess_late_fines (Explicit Cursor + BULK/FORALL)
    -- =========================================================================
    -- Backdate remediation deadline on PH5-UT-PERM-02 violation so it is overdue
    SELECT MAX(sv.violation_id)
    INTO   v_viol_id
    FROM   structural_violations sv
    WHERE  sv.inspection_id IN (
        SELECT ir.inspection_id FROM inspection_records ir WHERE ir.permit_number = 'PH5-UT-PERM-02'
    );
    UPDATE structural_violations SET remediation_deadline = TRUNC(SYSDATE) - 5 WHERE violation_id = v_viol_id;

    -- Edge: Cutoff far in past updates 0 rows
    v_running_added := 0;
    sp_batch_assess_late_fines(DATE '2000-01-01', 0.10, v_running_added, v_rows_updated);
    log_result('SP8-EDGE', CASE WHEN v_rows_updated = 0 THEN 'PASS' ELSE 'FAIL' END,
        'Past cutoff DATE 2000-01-01 updated rows=' || v_rows_updated);

    -- Normal: Assess 10% late fee as of SYSDATE
    sp_batch_assess_late_fines(SYSDATE, 0.10, v_running_added, v_rows_updated);
    log_result('SP8-NORMAL', CASE WHEN v_rows_updated >= 1 AND v_running_added >= 500 THEN 'PASS' ELSE 'FAIL' END,
        'Bulk updated rows=' || v_rows_updated || '; Total added=$' || v_running_added);

    -- Invalid: Negative penalty pct
    BEGIN
        sp_batch_assess_late_fines(SYSDATE, -0.25, v_running_added, v_rows_updated);
        log_result('SP8-INVALID', 'FAIL', 'Negative pct should fail (-20030)');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('SP8-INVALID', CASE WHEN SQLCODE = -20030 THEN 'PASS' ELSE 'FAIL' END,
                'Negative penalty rejected -> ' || SQLERRM);
    END;

    -- =========================================================================
    -- 8. PACKAGE: pkg_compliance_engine
    -- =========================================================================
    log_result('PKG-OCC-YES', CASE WHEN pkg_compliance_engine.is_permit_occupiable('PH5-UT-PERM-01') = 'YES' THEN 'PASS' ELSE 'FAIL' END,
        'Occupiable check -> ' || pkg_compliance_engine.is_permit_occupiable('PH5-UT-PERM-01'));
    log_result('PKG-OCC-NO',  CASE WHEN pkg_compliance_engine.is_permit_occupiable('PH5-UT-PERM-02') LIKE 'BLOCKED:%' THEN 'PASS' ELSE 'FAIL' END,
        'Stopped check -> ' || pkg_compliance_engine.is_permit_occupiable('PH5-UT-PERM-02'));

    -- Resolve violation & lift STOP_WORK_ORDER
    -- Invalid underpayment first
    BEGIN
        v_pay_ref := 'TEST-PAY';
        pkg_compliance_engine.resolve_violation_and_lift_stop(v_viol_id, 100, v_pay_ref, v_restored);
        log_result('PKG-RES-INV', 'FAIL', 'Underpayment should raise -20041');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('PKG-RES-INV', CASE WHEN SQLCODE = -20041 THEN 'PASS' ELSE 'FAIL' END,
                'Underpayment rejected -> ' || SQLERRM);
    END;

    -- Pay full adjusted fine ($5,500 after 10% late fee -> pass $6,000)
    v_pay_ref := 'RCPT-8801';
    pkg_compliance_engine.resolve_violation_and_lift_stop(v_viol_id, 6000, v_pay_ref, v_restored);
    log_result('PKG-RES-OK', CASE WHEN v_restored = 'YES' THEN 'PASS' ELSE 'FAIL' END,
        'Restored=' || v_restored || '; ' || v_pay_ref);

    -- Schedule reinspection on reinstated permit
    pkg_compliance_engine.schedule_reinspection('PH5-UT-PERM-02', 1, 'INSP-012', 5, v_insp_id_2);
    log_result('PKG-REINSP', CASE WHEN v_insp_id_2 IS NOT NULL THEN 'PASS' ELSE 'FAIL' END,
        'Scheduled reinspection ID=' || v_insp_id_2);

    -- District compliance sweep (Normal District 2, Invalid District 99)
    pkg_compliance_engine.run_district_compliance_sweep(2, v_sweep_cnt, v_sweep_avg);
    log_result('PKG-SWEEP-OK', CASE WHEN v_sweep_cnt > 0 THEN 'PASS' ELSE 'FAIL' END,
        'District 2 evaluated=' || v_sweep_cnt || ' permits; Avg Score=' || v_sweep_avg);

    BEGIN
        pkg_compliance_engine.run_district_compliance_sweep(99, v_sweep_cnt, v_sweep_avg);
        log_result('PKG-SWEEP-INV', 'FAIL', 'District 99 should raise -20043');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('PKG-SWEEP-INV', CASE WHEN SQLCODE = -20043 THEN 'PASS' ELSE 'FAIL' END,
                'Invalid district rejected -> ' || SQLERRM);
    END;

    -- Verify PRIVATE subprogram visibility restriction
    BEGIN
        EXECUTE IMMEDIATE 'BEGIN pkg_compliance_engine.pr_write_audit_log(''X'',''INSERT'',''1'',NULL,NULL); END;';
        log_result('PKG-PRIVATE', 'FAIL', 'Private procedure should NOT be callable externally');
    EXCEPTION
        WHEN OTHERS THEN
            log_result('PKG-PRIVATE', CASE WHEN SQLCODE = -6550 THEN 'PASS' ELSE 'FAIL' END,
                'Private helper blocked externally -> ' || SQLERRM);
    END;
END;
/

-- Restore clean pre-test state
ROLLBACK TO sp_unit_tests_start;
