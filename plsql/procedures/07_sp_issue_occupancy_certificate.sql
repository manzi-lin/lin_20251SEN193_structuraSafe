-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/procedures/07_sp_issue_occupancy_certificate.sql
-- Purpose      : Procedure (IN, OUT) - Hard gate enforcing 100% passed mandatory
--                milestones, zero unpaid violations, and settled permit fees
--                prior to granting OCCUPANCY_CERTIFICATES clearance.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE PROCEDURE sp_issue_occupancy_certificate (
    p_permit_number    IN  permit_applications.permit_number%TYPE,
    p_approved_by_code IN  occupancy_certificates.approved_by_code%TYPE,
    p_cert_number      OUT occupancy_certificates.certificate_number%TYPE,
    p_compliance_score OUT NUMBER
)
IS
    v_curr_status       permit_applications.current_status%TYPE;
    v_fee_status        permit_applications.fee_status%TYPE;
    v_missing_phases    NUMBER := 0;
    v_unpaid_violations NUMBER := 0;

    e_permit_missing    EXCEPTION;
    e_missing_phases    EXCEPTION;
    e_open_violations   EXCEPTION;
    e_unpaid_fee        EXCEPTION;
    e_already_certified EXCEPTION;
    e_halted_permit     EXCEPTION;
    e_invalid_approver  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_permit_missing,    -20006);
    PRAGMA EXCEPTION_INIT(e_missing_phases,    -20020);
    PRAGMA EXCEPTION_INIT(e_open_violations,   -20021);
    PRAGMA EXCEPTION_INIT(e_unpaid_fee,        -20022);
    PRAGMA EXCEPTION_INIT(e_already_certified, -20023);
    PRAGMA EXCEPTION_INIT(e_halted_permit,     -20024);
    PRAGMA EXCEPTION_INIT(e_invalid_approver,  -20025);
BEGIN
    p_cert_number := NULL;
    p_compliance_score := 0;

    SAVEPOINT sp_before_cert;

    IF TRIM(p_permit_number) IS NULL THEN
        RAISE e_permit_missing;
    END IF;

    IF TRIM(p_approved_by_code) IS NULL THEN
        RAISE e_invalid_approver;
    END IF;

    BEGIN
        SELECT pa.current_status, pa.fee_status
        INTO   v_curr_status, v_fee_status
        FROM   permit_applications pa
        WHERE  pa.permit_number = p_permit_number;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_permit_missing;
    END;

    IF v_curr_status IN ('STOP_WORK_ORDER', 'CANCELLED', 'REVOKED', 'DISAPPROVED', 'WITHDRAWN', 'EXPIRED') THEN
        RAISE e_halted_permit;
    END IF;

    -- 1. Verify municipal permit fee clearance
    IF v_fee_status NOT IN ('PAID', 'WAIVED') THEN
        RAISE e_unpaid_fee;
    END IF;

    -- 2. Verify every mandatory milestone in INSPECTION_TYPES has PASSED
    SELECT COUNT(*)
    INTO   v_missing_phases
    FROM   inspection_types it
    WHERE  it.mandatory_flag = 'Y'
      AND  NOT EXISTS (
          SELECT 1
          FROM   inspection_records ir
          WHERE  ir.permit_number      = p_permit_number
            AND  ir.inspection_type_id = it.inspection_type_id
            AND  ir.result_status      = 'PASSED'
      );

    IF v_missing_phases > 0 THEN
        RAISE e_missing_phases;
    END IF;

    -- 3. Verify zero UNPAID structural violations remain
    SELECT COUNT(*)
    INTO   v_unpaid_violations
    FROM   structural_violations sv
    JOIN   inspection_records ir
      ON   ir.inspection_id = sv.inspection_id
    WHERE  ir.permit_number = p_permit_number
      AND  sv.fine_status   = 'UNPAID';

    IF v_unpaid_violations > 0 THEN
        RAISE e_open_violations;
    END IF;

    -- 4. Issue official occupancy certificate
    p_cert_number := 'OC-' || TO_CHAR(SYSDATE, 'YYYY') || '-' || TRIM(p_permit_number);

    BEGIN
        INSERT INTO occupancy_certificates (
            permit_number, certificate_number, issue_date, approved_by_code
        ) VALUES (
            p_permit_number, p_cert_number, TRUNC(SYSDATE), TRIM(p_approved_by_code)
        );
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE e_already_certified;
    END;

    -- 5. Finalize permit lifecycle status and completion date
    UPDATE permit_applications pa
    SET    pa.current_status      = 'COMPLETE',
           pa.completed_date      = COALESCE(pa.completed_date,
                                        CASE WHEN pa.issued_date IS NOT NULL THEN GREATEST(TRUNC(SYSDATE), pa.issued_date)
                                             ELSE TRUNC(SYSDATE) END),
           pa.current_status_date = TRUNC(SYSDATE)
    WHERE  pa.permit_number       = p_permit_number;

    -- 6. Log occupancy grant in audit ledger
    INSERT INTO audit_log_events (
        entity_name, action_type, record_ref, old_value, new_value
    ) VALUES (
        'OCCUPANCY_CERTIFICATES',
        'INSERT',
        p_cert_number,
        'PERMIT_STATUS=' || v_curr_status,
        'PERMIT_STATUS=COMPLETE; APPROVED_BY=' || TRIM(p_approved_by_code)
    );

    p_compliance_score := fn_get_permit_compliance_score(p_permit_number);
EXCEPTION
    WHEN e_permit_missing THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20006,
            'Occupancy clearance failed: permit_number "' || NVL(p_permit_number, 'NULL') || '" not found.');
    WHEN e_invalid_approver THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20025,
            'Occupancy clearance failed: approved_by_code is required.');
    WHEN e_halted_permit THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20024,
            'Occupancy blocked: permit ' || p_permit_number || ' is currently ' || v_curr_status || '.');
    WHEN e_unpaid_fee THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20022,
            'Occupancy blocked: permit ' || p_permit_number || ' has unpaid permit fees (' || v_fee_status || ').');
    WHEN e_missing_phases THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20020,
            'Occupancy blocked: permit ' || p_permit_number || ' has ' || TO_CHAR(v_missing_phases) || ' incomplete mandatory inspection milestone(s).');
    WHEN e_open_violations THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20021,
            'Occupancy blocked: permit ' || p_permit_number || ' still holds ' || TO_CHAR(v_unpaid_violations) || ' UNPAID structural violation(s).');
    WHEN e_already_certified THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20023,
            'Occupancy clearance failed: permit ' || p_permit_number || ' already holds an Occupancy Certificate.');
    WHEN OTHERS THEN
        ROLLBACK TO sp_before_cert;
        RAISE_APPLICATION_ERROR(-20093,
            'Unexpected error in sp_issue_occupancy_certificate: ' || SQLERRM);
END sp_issue_occupancy_certificate;
/

SHOW ERRORS PROCEDURE sp_issue_occupancy_certificate
