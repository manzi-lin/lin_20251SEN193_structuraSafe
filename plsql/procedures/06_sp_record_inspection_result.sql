-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/procedures/06_sp_record_inspection_result.sql
-- Purpose      : Procedure (IN, IN OUT, OUT) - Enforces sequential milestone
--                order, records PASSED/FAILED/CONDITIONAL outcomes, logs
--                violations, triggers STOP_WORK_ORDER on CRITICAL_STOP_WORK, and
--                writes AUDIT_LOG_EVENTS inside one SAVEPOINT-guarded unit.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE PROCEDURE sp_record_inspection_result (
    p_permit_number       IN     permit_applications.permit_number%TYPE,
    p_inspection_type_id  IN     inspection_types.inspection_type_id%TYPE,
    p_inspector_code      IN     inspection_records.inspector_code%TYPE,
    p_result_status       IN     inspection_records.result_status%TYPE,
    p_audit_notes         IN     inspection_records.audit_notes%TYPE DEFAULT NULL,
    p_violation_severity  IN     structural_violations.severity_level%TYPE DEFAULT NULL,
    p_violation_desc      IN     structural_violations.violation_description%TYPE DEFAULT NULL,
    p_fine_amount         IN     structural_violations.fine_amount%TYPE DEFAULT NULL,
    p_inspection_id       IN OUT inspection_records.inspection_id%TYPE,
    p_permit_new_status   OUT    permit_applications.current_status%TYPE
)
IS
    v_ready_state       VARCHAR2(30);
    v_norm_result       inspection_records.result_status%TYPE;
    v_norm_severity     structural_violations.severity_level%TYPE;
    v_calc_fine         structural_violations.fine_amount%TYPE;
    v_prev_perm_status  permit_applications.current_status%TYPE;
    v_viol_id           structural_violations.violation_id%TYPE;

    e_milestone_blocked EXCEPTION;
    e_permit_stopped    EXCEPTION;
    e_invalid_input     EXCEPTION;
    e_insp_not_found    EXCEPTION;
    e_missing_viol_info EXCEPTION;
    e_negative_fine     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_milestone_blocked, -20010);
    PRAGMA EXCEPTION_INIT(e_permit_stopped,    -20011);
    PRAGMA EXCEPTION_INIT(e_missing_viol_info, -20012);
    PRAGMA EXCEPTION_INIT(e_invalid_input,     -20013);
    PRAGMA EXCEPTION_INIT(e_insp_not_found,    -20014);
    PRAGMA EXCEPTION_INIT(e_negative_fine,     -20015);
BEGIN
    SAVEPOINT sp_before_insp;

    v_norm_result := UPPER(TRIM(p_result_status));
    IF p_permit_number IS NULL OR p_inspection_type_id IS NULL OR TRIM(p_inspector_code) IS NULL THEN
        RAISE e_invalid_input;
    END IF;

    IF v_norm_result NOT IN ('PASSED', 'FAILED', 'CONDITIONAL', 'CANCELLED', 'SCHEDULED') THEN
        RAISE e_invalid_input;
    END IF;

    -- 1. Enforce sequential milestone readiness
    v_ready_state := fn_is_milestone_ready(p_permit_number, p_inspection_type_id);
    IF v_ready_state = 'MISSING_PREREQUISITE' THEN
        RAISE e_milestone_blocked;
    ELSIF v_ready_state = 'PERMIT_STOPPED' THEN
        RAISE e_permit_stopped;
    ELSIF v_ready_state = 'INVALID_INPUT' THEN
        RAISE e_invalid_input;
    END IF;

    SELECT pa.current_status
    INTO   v_prev_perm_status
    FROM   permit_applications pa
    WHERE  pa.permit_number = p_permit_number;

    -- 2. Insert new inspection or update existing scheduled inspection via IN OUT p_inspection_id
    IF p_inspection_id IS NULL THEN
        INSERT INTO inspection_records (
            permit_number, inspection_type_id, inspector_code,
            scheduled_date, inspection_date, result_status, audit_notes
        ) VALUES (
            p_permit_number, p_inspection_type_id, TRIM(p_inspector_code),
            TRUNC(SYSDATE),
            CASE WHEN v_norm_result IN ('PASSED', 'FAILED', 'CONDITIONAL') THEN TRUNC(SYSDATE) ELSE NULL END,
            v_norm_result,
            p_audit_notes
        )
        RETURNING inspection_id INTO p_inspection_id;
    ELSE
        UPDATE inspection_records ir
        SET    ir.inspector_code  = TRIM(p_inspector_code),
               ir.inspection_date = CASE
                                        WHEN v_norm_result IN ('PASSED', 'FAILED', 'CONDITIONAL')
                                            THEN GREATEST(TRUNC(SYSDATE), ir.scheduled_date)
                                        ELSE ir.inspection_date
                                    END,
               ir.result_status   = v_norm_result,
               ir.audit_notes     = NVL(p_audit_notes, ir.audit_notes)
        WHERE  ir.inspection_id = p_inspection_id
          AND  ir.permit_number = p_permit_number;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE e_insp_not_found;
        END IF;
    END IF;

    -- 3. Log structural violation on failure or explicit severity citation
    IF v_norm_result = 'FAILED' OR p_violation_severity IS NOT NULL THEN
        IF p_violation_severity IS NULL OR TRIM(p_violation_desc) IS NULL THEN
            RAISE e_missing_viol_info;
        END IF;

        v_norm_severity := UPPER(TRIM(p_violation_severity));
        IF v_norm_severity NOT IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL_STOP_WORK') THEN
            RAISE e_invalid_input;
        END IF;

        IF p_fine_amount IS NOT NULL AND p_fine_amount < 0 THEN
            RAISE e_negative_fine;
        END IF;

        v_calc_fine := NVL(p_fine_amount,
            CASE v_norm_severity
                WHEN 'CRITICAL_STOP_WORK' THEN 5000
                WHEN 'HIGH'               THEN 2500
                WHEN 'MEDIUM'             THEN 1500
                ELSE                           500
            END
        );

        INSERT INTO structural_violations (
            inspection_id, severity_level, violation_description,
            remediation_deadline, fine_amount, fine_status
        ) VALUES (
            p_inspection_id, v_norm_severity, TRIM(p_violation_desc),
            TRUNC(SYSDATE) + 14, v_calc_fine, 'UNPAID'
        )
        RETURNING violation_id INTO v_viol_id;

        -- Escalate permit immediately when CRITICAL_STOP_WORK occurs
        IF v_norm_severity = 'CRITICAL_STOP_WORK' THEN
            UPDATE permit_applications pa
            SET    pa.current_status      = 'STOP_WORK_ORDER',
                   pa.current_status_date = TRUNC(SYSDATE)
            WHERE  pa.permit_number       = p_permit_number;
        END IF;
    END IF;

    SELECT pa.current_status
    INTO   p_permit_new_status
    FROM   permit_applications pa
    WHERE  pa.permit_number = p_permit_number;

    -- 4. Write audit log entry
    INSERT INTO audit_log_events (
        entity_name, action_type, record_ref, old_value, new_value
    ) VALUES (
        'INSPECTION_RECORDS',
        'INSERT',
        p_permit_number || '#INSP-' || TO_CHAR(p_inspection_id),
        'PERMIT_STATUS=' || v_prev_perm_status,
        'INSP_RESULT=' || v_norm_result
            || '; PERMIT_STATUS=' || p_permit_new_status
            || CASE WHEN v_viol_id IS NOT NULL THEN '; VIOL_ID=' || TO_CHAR(v_viol_id) ELSE '' END
    );
EXCEPTION
    WHEN e_milestone_blocked THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20010,
            'Inspection blocked: prior mandatory milestone(s) have not PASSED for permit ' || p_permit_number || '.');
    WHEN e_permit_stopped THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20011,
            'Inspection blocked: permit ' || p_permit_number || ' is halted or inactive (STOP_WORK_ORDER / cancelled).');
    WHEN e_missing_viol_info THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20012,
            'Inspection failed validation: FAILED inspections require both severity_level and violation_description.');
    WHEN e_invalid_input THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20013,
            'Inspection recording rejected: invalid permit, inspection_type_id, result_status, or severity_level.');
    WHEN e_insp_not_found THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20014,
            'Inspection update failed: inspection_id ' || TO_CHAR(p_inspection_id) || ' does not match permit ' || p_permit_number || '.');
    WHEN e_negative_fine THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20015,
            'Violation penalty cannot be negative.');
    WHEN OTHERS THEN
        ROLLBACK TO sp_before_insp;
        RAISE_APPLICATION_ERROR(-20094,
            'Unexpected error in sp_record_inspection_result: ' || SQLERRM);
END sp_record_inspection_result;
/

SHOW ERRORS PROCEDURE sp_record_inspection_result
