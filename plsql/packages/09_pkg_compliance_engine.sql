-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/packages/09_pkg_compliance_engine.sql
-- Purpose      : Package Spec + Body - Centralizes StructuraSafe business
--                constants, exceptions, inspection scheduling, violation
--                settlement / stop-work lifting, district bulk compliance sweep,
--                and PRIVATE internal helpers hidden from external callers.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

-- -----------------------------------------------------------------------------
-- 1. PACKAGE SPECIFICATION (Public API, Constants & Shared Exceptions)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_compliance_engine AS

    -- Centralized configurable policy constants (Design Question 3)
    gc_min_permit_fee         CONSTANT NUMBER := 150;
    gc_base_fee_rate          CONSTANT NUMBER := 0.015;
    gc_struct_surcharge_rate  CONSTANT NUMBER := 0.005;
    gc_remediation_grace_days CONSTANT NUMBER := 14;
    gc_default_lead_days      CONSTANT NUMBER := 7;
    gc_critical_fine_default  CONSTANT NUMBER := 5000;
    gc_late_penalty_rate      CONSTANT NUMBER := 0.10;

    -- Named business exceptions
    e_violation_not_found     EXCEPTION;
    e_insufficient_payment    EXCEPTION;
    e_already_settled         EXCEPTION;
    e_invalid_district        EXCEPTION;
    e_permit_not_found        EXCEPTION;
    e_invalid_sched_lead      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_permit_not_found,     -20006);
    PRAGMA EXCEPTION_INIT(e_violation_not_found,  -20040);
    PRAGMA EXCEPTION_INIT(e_insufficient_payment, -20041);
    PRAGMA EXCEPTION_INIT(e_already_settled,      -20042);
    PRAGMA EXCEPTION_INIT(e_invalid_district,     -20043);
    PRAGMA EXCEPTION_INIT(e_invalid_sched_lead,   -20044);

    -- Public readiness & scoring functions
    FUNCTION get_compliance_score (
        p_permit_number IN permit_applications.permit_number%TYPE
    ) RETURN NUMBER;

    FUNCTION is_permit_occupiable (
        p_permit_number IN permit_applications.permit_number%TYPE
    ) RETURN VARCHAR2;

    -- Public workflow procedures
    PROCEDURE schedule_reinspection (
        p_permit_number      IN  permit_applications.permit_number%TYPE,
        p_inspection_type_id IN  inspection_types.inspection_type_id%TYPE,
        p_inspector_code     IN  inspection_records.inspector_code%TYPE,
        p_lead_days          IN  NUMBER DEFAULT gc_default_lead_days,
        p_new_insp_id        OUT inspection_records.inspection_id%TYPE
    );

    PROCEDURE resolve_violation_and_lift_stop (
        p_violation_id    IN     structural_violations.violation_id%TYPE,
        p_payment_amount  IN     structural_violations.fine_amount%TYPE,
        p_payment_ref     IN OUT VARCHAR2,
        p_permit_restored OUT    VARCHAR2
    );

    PROCEDURE run_district_compliance_sweep (
        p_supervisor_district IN  neighborhood_zones.supervisor_district%TYPE,
        p_evaluated_cnt       OUT NUMBER,
        p_avg_score           OUT NUMBER
    );

END pkg_compliance_engine;
/

SHOW ERRORS PACKAGE pkg_compliance_engine

-- -----------------------------------------------------------------------------
-- 2. PACKAGE BODY (Public Implementations + PRIVATE Internal Subprograms)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_compliance_engine AS

    -- =========================================================================
    -- PRIVATE HELPER 1: Centralized tamper-resistant audit writer
    -- Hidden from external users so arbitrary audit entries cannot be forged.
    -- =========================================================================
    PROCEDURE pr_write_audit_log (
        p_entity_name IN audit_log_events.entity_name%TYPE,
        p_action_type IN audit_log_events.action_type%TYPE,
        p_record_ref  IN audit_log_events.record_ref%TYPE,
        p_old_value   IN audit_log_events.old_value%TYPE,
        p_new_value   IN audit_log_events.new_value%TYPE
    ) IS
    BEGIN
        INSERT INTO audit_log_events (
            entity_name, action_type, record_ref, old_value, new_value
        ) VALUES (
            p_entity_name, p_action_type, p_record_ref, p_old_value, p_new_value
        );
    END pr_write_audit_log;

    -- =========================================================================
    -- PRIVATE HELPER 2: Internal open-defect counter for a permit
    -- Hidden helper used before lifting STOP_WORK_ORDER or answering occupancy.
    -- =========================================================================
    FUNCTION fn_priv_count_open_defects (
        p_permit_number IN permit_applications.permit_number%TYPE
    ) RETURN NUMBER IS
        v_open_cnt NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO   v_open_cnt
        FROM   structural_violations sv
        JOIN   inspection_records ir
          ON   ir.inspection_id = sv.inspection_id
        WHERE  ir.permit_number = p_permit_number
          AND  sv.fine_status   = 'UNPAID';

        RETURN v_open_cnt;
    END fn_priv_count_open_defects;

    -- =========================================================================
    -- PUBLIC FUNCTION 1: Compliance Score Wrapper
    -- =========================================================================
    FUNCTION get_compliance_score (
        p_permit_number IN permit_applications.permit_number%TYPE
    ) RETURN NUMBER IS
    BEGIN
        RETURN fn_get_permit_compliance_score(p_permit_number);
    END get_compliance_score;

    -- =========================================================================
    -- PUBLIC FUNCTION 2: Pre-check Whether Permit Qualifies for Occupancy
    -- =========================================================================
    FUNCTION is_permit_occupiable (
        p_permit_number IN permit_applications.permit_number%TYPE
    ) RETURN VARCHAR2 IS
        v_status       permit_applications.current_status%TYPE;
        v_fee_status   permit_applications.fee_status%TYPE;
        v_missing_cnt  NUMBER := 0;
        v_open_defects NUMBER := 0;
    BEGIN
        IF TRIM(p_permit_number) IS NULL THEN
            RETURN 'INVALID_INPUT';
        END IF;

        SELECT pa.current_status, pa.fee_status
        INTO   v_status, v_fee_status
        FROM   permit_applications pa
        WHERE  pa.permit_number = p_permit_number;

        IF v_status IN ('STOP_WORK_ORDER', 'CANCELLED', 'REVOKED', 'DISAPPROVED', 'WITHDRAWN', 'EXPIRED') THEN
            RETURN 'BLOCKED: Permit status is ' || v_status;
        END IF;

        IF v_fee_status NOT IN ('PAID', 'WAIVED') THEN
            RETURN 'BLOCKED: Permit fee status is ' || v_fee_status;
        END IF;

        SELECT COUNT(*)
        INTO   v_missing_cnt
        FROM   inspection_types it
        WHERE  it.mandatory_flag = 'Y'
          AND  NOT EXISTS (
              SELECT 1
              FROM   inspection_records ir
              WHERE  ir.permit_number      = p_permit_number
                AND  ir.inspection_type_id = it.inspection_type_id
                AND  ir.result_status      = 'PASSED'
          );

        IF v_missing_cnt > 0 THEN
            RETURN 'BLOCKED: ' || TO_CHAR(v_missing_cnt) || ' mandatory milestone(s) incomplete';
        END IF;

        v_open_defects := fn_priv_count_open_defects(p_permit_number);
        IF v_open_defects > 0 THEN
            RETURN 'BLOCKED: ' || TO_CHAR(v_open_defects) || ' unpaid violation(s)';
        END IF;

        RETURN 'YES';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'NOT_FOUND';
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20091,
                'Unexpected error in pkg_compliance_engine.is_permit_occupiable: ' || SQLERRM);
    END is_permit_occupiable;

    -- =========================================================================
    -- PUBLIC PROCEDURE 1: Schedule Reinspection Visit
    -- =========================================================================
    PROCEDURE schedule_reinspection (
        p_permit_number      IN  permit_applications.permit_number%TYPE,
        p_inspection_type_id IN  inspection_types.inspection_type_id%TYPE,
        p_inspector_code     IN  inspection_records.inspector_code%TYPE,
        p_lead_days          IN  NUMBER DEFAULT gc_default_lead_days,
        p_new_insp_id        OUT inspection_records.inspection_id%TYPE
    ) IS
        v_ready_code VARCHAR2(30);
    BEGIN
        p_new_insp_id := NULL;
        SAVEPOINT sp_before_reinsp;

        IF p_lead_days IS NULL OR p_lead_days < 0 THEN
            RAISE e_invalid_sched_lead;
        END IF;

        IF TRIM(p_inspector_code) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20045, 'Reinspection scheduling failed: inspector_code is required.');
        END IF;

        v_ready_code := fn_is_milestone_ready(p_permit_number, p_inspection_type_id);
        IF v_ready_code = 'MISSING_PREREQUISITE' THEN
            RAISE_APPLICATION_ERROR(-20010,
                'Cannot schedule reinspection: prior mandatory milestone has not PASSED.');
        ELSIF v_ready_code = 'INVALID_INPUT' THEN
            RAISE e_permit_not_found;
        END IF;

        INSERT INTO inspection_records (
            permit_number, inspection_type_id, inspector_code,
            scheduled_date, result_status, audit_notes
        ) VALUES (
            p_permit_number, p_inspection_type_id, TRIM(p_inspector_code),
            TRUNC(SYSDATE) + TRUNC(p_lead_days),
            'SCHEDULED',
            'Follow-up inspection scheduled via pkg_compliance_engine.'
        )
        RETURNING inspection_id INTO p_new_insp_id;

        pr_write_audit_log(
            p_entity_name => 'INSPECTION_RECORDS',
            p_action_type => 'INSERT',
            p_record_ref  => p_permit_number || '#REINSP-' || TO_CHAR(p_new_insp_id),
            p_old_value   => NULL,
            p_new_value   => 'STATUS=SCHEDULED; DATE=' || TO_CHAR(TRUNC(SYSDATE) + TRUNC(p_lead_days), 'YYYY-MM-DD')
        );
    EXCEPTION
        WHEN e_invalid_sched_lead THEN
            ROLLBACK TO sp_before_reinsp;
            RAISE_APPLICATION_ERROR(-20044,
                'Reinspection scheduling failed: p_lead_days must be zero or positive.');
        WHEN e_permit_not_found THEN
            ROLLBACK TO sp_before_reinsp;
            RAISE_APPLICATION_ERROR(-20006,
                'Reinspection scheduling failed: invalid permit_number or inspection_type_id.');
        WHEN OTHERS THEN
            ROLLBACK TO sp_before_reinsp;
            IF SQLCODE BETWEEN -20999 AND -20000 THEN
                RAISE;
            END IF;
            RAISE_APPLICATION_ERROR(-20090,
                'Unexpected error in pkg_compliance_engine.schedule_reinspection: ' || SQLERRM);
    END schedule_reinspection;

    -- =========================================================================
    -- PUBLIC PROCEDURE 2: Settle Violation Fine & Lift STOP_WORK_ORDER Safely
    -- =========================================================================
    PROCEDURE resolve_violation_and_lift_stop (
        p_violation_id    IN     structural_violations.violation_id%TYPE,
        p_payment_amount  IN     structural_violations.fine_amount%TYPE,
        p_payment_ref     IN OUT VARCHAR2,
        p_permit_restored OUT    VARCHAR2
    ) IS
        v_fine_due        structural_violations.fine_amount%TYPE;
        v_curr_fine_stat  structural_violations.fine_status%TYPE;
        v_permit_number   permit_applications.permit_number%TYPE;
        v_permit_status   permit_applications.current_status%TYPE;
        v_remaining_open  NUMBER := 0;
    BEGIN
        p_permit_restored := 'NO';
        p_payment_ref := NVL(TRIM(p_payment_ref), 'PAY-' || TO_CHAR(SYSDATE, 'YYYYMMDD') || '-' || TO_CHAR(p_violation_id));

        SAVEPOINT sp_before_resolve;

        IF p_violation_id IS NULL THEN
            RAISE e_violation_not_found;
        END IF;

        BEGIN
            SELECT sv.fine_amount, sv.fine_status, ir.permit_number, pa.current_status
            INTO   v_fine_due, v_curr_fine_stat, v_permit_number, v_permit_status
            FROM   structural_violations sv
            JOIN   inspection_records ir
              ON   ir.inspection_id = sv.inspection_id
            JOIN   permit_applications pa
              ON   pa.permit_number = ir.permit_number
            WHERE  sv.violation_id = p_violation_id
            FOR UPDATE OF sv.fine_status, pa.current_status;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE e_violation_not_found;
        END;

        IF v_curr_fine_stat IN ('PAID', 'RESOLVED') THEN
            RAISE e_already_settled;
        END IF;

        IF p_payment_amount IS NULL OR p_payment_amount < v_fine_due THEN
            RAISE e_insufficient_payment;
        END IF;

        -- Mark violation RESOLVED
        UPDATE structural_violations sv
        SET    sv.fine_status = 'RESOLVED'
        WHERE  sv.violation_id = p_violation_id;

        pr_write_audit_log(
            p_entity_name => 'STRUCTURAL_VIOLATIONS',
            p_action_type => 'UPDATE',
            p_record_ref  => 'VIOL-' || TO_CHAR(p_violation_id),
            p_old_value   => 'FINE_STATUS=' || v_curr_fine_stat,
            p_new_value   => 'FINE_STATUS=RESOLVED; PAID=' || TO_CHAR(p_payment_amount) || '; REF=' || p_payment_ref
        );

        -- Check via PRIVATE helper whether any other unpaid violations remain
        v_remaining_open := fn_priv_count_open_defects(v_permit_number);

        IF v_permit_status = 'STOP_WORK_ORDER' AND v_remaining_open = 0 THEN
            UPDATE permit_applications pa
            SET    pa.current_status      = 'REINSTATED',
                   pa.current_status_date = TRUNC(SYSDATE)
            WHERE  pa.permit_number       = v_permit_number;

            pr_write_audit_log(
                p_entity_name => 'PERMIT_APPLICATIONS',
                p_action_type => 'UPDATE',
                p_record_ref  => v_permit_number,
                p_old_value   => 'STATUS=STOP_WORK_ORDER',
                p_new_value   => 'STATUS=REINSTATED (All open violations resolved)'
            );
            p_permit_restored := 'YES';
        END IF;

        p_payment_ref := p_payment_ref || ' [SETTLED $' || TO_CHAR(v_fine_due, 'FM999,990.00') || ']';
    EXCEPTION
        WHEN e_violation_not_found THEN
            ROLLBACK TO sp_before_resolve;
            RAISE_APPLICATION_ERROR(-20040,
                'Resolution failed: structural violation ID ' || NVL(TO_CHAR(p_violation_id), 'NULL') || ' was not found.');
        WHEN e_already_settled THEN
            ROLLBACK TO sp_before_resolve;
            RAISE_APPLICATION_ERROR(-20042,
                'Resolution skipped: violation ID ' || TO_CHAR(p_violation_id) || ' is already ' || v_curr_fine_stat || '.');
        WHEN e_insufficient_payment THEN
            ROLLBACK TO sp_before_resolve;
            RAISE_APPLICATION_ERROR(-20041,
                'Payment rejected: amount $' || NVL(TO_CHAR(p_payment_amount), '0')
                || ' is less than due fine $' || TO_CHAR(v_fine_due) || '.');
        WHEN OTHERS THEN
            ROLLBACK TO sp_before_resolve;
            RAISE_APPLICATION_ERROR(-20089,
                'Unexpected error in pkg_compliance_engine.resolve_violation_and_lift_stop: ' || SQLERRM);
    END resolve_violation_and_lift_stop;

    -- =========================================================================
    -- PUBLIC PROCEDURE 3: Bulk District Compliance Sweep (Explicit Cursor)
    -- =========================================================================
    PROCEDURE run_district_compliance_sweep (
        p_supervisor_district IN  neighborhood_zones.supervisor_district%TYPE,
        p_evaluated_cnt       OUT NUMBER,
        p_avg_score           OUT NUMBER
    ) IS
        CURSOR c_district_permits (cp_dist IN neighborhood_zones.supervisor_district%TYPE) IS
            SELECT DISTINCT pa.permit_number
            FROM   permit_applications pa
            JOIN   permit_property_links ppl ON ppl.permit_number = pa.permit_number
            JOIN   building_properties bp    ON bp.property_id    = ppl.property_id
            JOIN   neighborhood_zones nz     ON nz.zone_id        = bp.zone_id
            WHERE  nz.supervisor_district = cp_dist;

        TYPE t_perm_tab IS TABLE OF permit_applications.permit_number%TYPE;
        l_permits   t_perm_tab;
        v_score_sum NUMBER := 0;
        v_cnt       NUMBER := 0;
    BEGIN
        p_evaluated_cnt := 0;
        p_avg_score     := 0;

        IF p_supervisor_district IS NULL OR p_supervisor_district NOT BETWEEN 1 AND 20 THEN
            RAISE e_invalid_district;
        END IF;

        OPEN c_district_permits(p_supervisor_district);
        LOOP
            FETCH c_district_permits BULK COLLECT INTO l_permits LIMIT 100;
            EXIT WHEN l_permits.COUNT = 0;

            FOR i IN 1 .. l_permits.COUNT LOOP
                v_score_sum := v_score_sum + fn_get_permit_compliance_score(l_permits(i));
                v_cnt := v_cnt + 1;
            END LOOP;
        END LOOP;
        CLOSE c_district_permits;

        p_evaluated_cnt := v_cnt;
        IF v_cnt > 0 THEN
            p_avg_score := ROUND(v_score_sum / v_cnt, 2);
        ELSE
            p_avg_score := 0;
        END IF;
    EXCEPTION
        WHEN e_invalid_district THEN
            IF c_district_permits%ISOPEN THEN
                CLOSE c_district_permits;
            END IF;
            RAISE_APPLICATION_ERROR(-20043,
                'District sweep failed: supervisor_district must be between 1 and 20.');
        WHEN OTHERS THEN
            IF c_district_permits%ISOPEN THEN
                CLOSE c_district_permits;
            END IF;
            RAISE_APPLICATION_ERROR(-20088,
                'Unexpected error in pkg_compliance_engine.run_district_compliance_sweep: ' || SQLERRM);
    END run_district_compliance_sweep;

END pkg_compliance_engine;
/

SHOW ERRORS PACKAGE BODY pkg_compliance_engine
