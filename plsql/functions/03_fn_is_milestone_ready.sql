-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/functions/03_fn_is_milestone_ready.sql
-- Purpose      : Function (Validation) - Dynamically verifies that all prior
--                mandatory milestones in INSPECTION_TYPES hold a PASSED record
--                and the permit is not halted/cancelled.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE FUNCTION fn_is_milestone_ready (
    p_permit_number      IN permit_applications.permit_number%TYPE,
    p_inspection_type_id IN inspection_types.inspection_type_id%TYPE
) RETURN VARCHAR2
IS
    v_permit_status  permit_applications.current_status%TYPE;
    v_target_seq     inspection_types.phase_sequence_order%TYPE;
    v_missing_cnt    NUMBER := 0;

    e_permit_missing EXCEPTION;
    e_itype_missing  EXCEPTION;
BEGIN
    IF p_permit_number IS NULL OR p_inspection_type_id IS NULL THEN
        RETURN 'INVALID_INPUT';
    END IF;

    BEGIN
        SELECT pa.current_status
        INTO   v_permit_status
        FROM   permit_applications pa
        WHERE  pa.permit_number = p_permit_number;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_permit_missing;
    END;

    IF v_permit_status IN ('STOP_WORK_ORDER', 'CANCELLED', 'REVOKED', 'DISAPPROVED', 'WITHDRAWN', 'EXPIRED') THEN
        RETURN 'PERMIT_STOPPED';
    END IF;

    BEGIN
        SELECT it.phase_sequence_order
        INTO   v_target_seq
        FROM   inspection_types it
        WHERE  it.inspection_type_id = p_inspection_type_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_itype_missing;
    END;

    -- Count prior mandatory phases lacking a verified PASSED inspection
    SELECT COUNT(*)
    INTO   v_missing_cnt
    FROM   inspection_types prev_it
    WHERE  prev_it.mandatory_flag = 'Y'
      AND  prev_it.phase_sequence_order < v_target_seq
      AND  NOT EXISTS (
          SELECT 1
          FROM   inspection_records ir
          WHERE  ir.permit_number      = p_permit_number
            AND  ir.inspection_type_id = prev_it.inspection_type_id
            AND  ir.result_status      = 'PASSED'
      );

    IF v_missing_cnt > 0 THEN
        RETURN 'MISSING_PREREQUISITE';
    END IF;

    RETURN 'READY';
EXCEPTION
    WHEN e_permit_missing THEN
        RETURN 'INVALID_INPUT';
    WHEN e_itype_missing THEN
        RETURN 'INVALID_INPUT';
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20097,
            'Unexpected error in fn_is_milestone_ready: ' || SQLERRM);
END fn_is_milestone_ready;
/

SHOW ERRORS FUNCTION fn_is_milestone_ready
