-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/functions/04_fn_get_permit_compliance_score.sql
-- Purpose      : Function (Lookup + Calculation) - Returns a 0..100 compliance
--                score summarizing passed mandatory phases, open violations,
--                fee clearance, and stop-work locks.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE FUNCTION fn_get_permit_compliance_score (
    p_permit_number IN permit_applications.permit_number%TYPE
) RETURN NUMBER
IS
    v_status         permit_applications.current_status%TYPE;
    v_fee_status     permit_applications.fee_status%TYPE;
    v_total_mand     NUMBER := 0;
    v_passed_mand    NUMBER := 0;
    v_unpaid_viol    NUMBER := 0;
    v_crit_unpaid    NUMBER := 0;
    v_milestone_pts  NUMBER := 0;
    v_fee_pts        NUMBER := 0;
    v_safety_pts     NUMBER := 0;
    v_score          NUMBER := 0;

    e_permit_not_found EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_permit_not_found, -20006);
BEGIN
    IF p_permit_number IS NULL THEN
        RAISE e_permit_not_found;
    END IF;

    BEGIN
        SELECT pa.current_status, pa.fee_status
        INTO   v_status, v_fee_status
        FROM   permit_applications pa
        WHERE  pa.permit_number = p_permit_number;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_permit_not_found;
    END;

    -- Dynamically read total mandatory milestones from catalog
    SELECT COUNT(*)
    INTO   v_total_mand
    FROM   inspection_types it
    WHERE  it.mandatory_flag = 'Y';

    -- Count distinct mandatory milestones passed for this permit
    SELECT COUNT(DISTINCT ir.inspection_type_id)
    INTO   v_passed_mand
    FROM   inspection_records ir
    JOIN   inspection_types it
      ON   it.inspection_type_id = ir.inspection_type_id
    WHERE  ir.permit_number = p_permit_number
      AND  it.mandatory_flag = 'Y'
      AND  ir.result_status  = 'PASSED';

    -- Count open unpaid violations and critical stop-work citations
    SELECT COUNT(*),
           NVL(SUM(CASE WHEN sv.severity_level = 'CRITICAL_STOP_WORK' THEN 1 ELSE 0 END), 0)
    INTO   v_unpaid_viol, v_crit_unpaid
    FROM   inspection_records ir
    JOIN   structural_violations sv
      ON   sv.inspection_id = ir.inspection_id
    WHERE  ir.permit_number = p_permit_number
      AND  sv.fine_status   = 'UNPAID';

    -- Guarded milestone calculation (70 points max)
    IF v_total_mand > 0 THEN
        v_milestone_pts := (v_passed_mand / v_total_mand) * 70;
    ELSE
        v_milestone_pts := 70;
    END IF;

    -- Fee settlement contributes 10 points
    IF v_fee_status IN ('PAID', 'WAIVED') THEN
        v_fee_pts := 10;
    END IF;

    -- Zero open violations retains full 20 safety points
    v_safety_pts := GREATEST(20 - (v_unpaid_viol * 5) - (v_crit_unpaid * 15), 0);

    v_score := ROUND(LEAST(GREATEST(v_milestone_pts + v_fee_pts + v_safety_pts, 0), 100), 2);

    -- Active STOP_WORK_ORDER caps overall readiness score at 25
    IF v_status = 'STOP_WORK_ORDER' THEN
        v_score := LEAST(v_score, 25);
    END IF;

    RETURN v_score;
EXCEPTION
    WHEN e_permit_not_found THEN
        RAISE_APPLICATION_ERROR(-20006,
            'Compliance scoring failed: permit_number "' || NVL(p_permit_number, 'NULL') || '" does not exist.');
    WHEN ZERO_DIVIDE THEN
        RETURN 0;
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20096,
            'Unexpected error in fn_get_permit_compliance_score: ' || SQLERRM);
END fn_get_permit_compliance_score;
/

SHOW ERRORS FUNCTION fn_get_permit_compliance_score
