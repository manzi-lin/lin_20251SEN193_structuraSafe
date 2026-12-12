-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/functions/01_fn_calc_permit_fee.sql
-- Purpose      : Function (Calculation) - Computes the assessed municipal permit
--                fee from estimated valuation, permit type, and structural flag.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE FUNCTION fn_calc_permit_fee (
    p_estimated_cost IN permit_applications.estimated_cost%TYPE,
    p_permit_type_id IN permit_types.permit_type_id%TYPE,
    p_struct_notif   IN permit_applications.structural_notification%TYPE DEFAULT 'N',
    p_base_rate      IN NUMBER DEFAULT 0.015,
    p_min_fee        IN NUMBER DEFAULT 150
) RETURN permit_applications.assessed_permit_fee%TYPE
IS
    v_type_exists   NUMBER := 0;
    v_surcharge     NUMBER := 0;
    v_effective_val permit_applications.estimated_cost%TYPE;
    v_fee           permit_applications.assessed_permit_fee%TYPE;
    v_flag          CHAR(1);

    e_negative_cost     EXCEPTION;
    e_invalid_ptype     EXCEPTION;
    e_invalid_flag      EXCEPTION;
    e_invalid_rates     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_negative_cost, -20001);
    PRAGMA EXCEPTION_INIT(e_invalid_ptype, -20002);
    PRAGMA EXCEPTION_INIT(e_invalid_flag,  -20003);
    PRAGMA EXCEPTION_INIT(e_invalid_rates, -20004);
BEGIN
    IF p_permit_type_id IS NULL THEN
        RAISE e_invalid_ptype;
    END IF;

    IF p_estimated_cost IS NOT NULL AND p_estimated_cost < 0 THEN
        RAISE e_negative_cost;
    END IF;

    IF NVL(p_base_rate, -1) < 0 OR NVL(p_min_fee, -1) < 0 THEN
        RAISE e_invalid_rates;
    END IF;

    v_flag := UPPER(NVL(TRIM(p_struct_notif), 'N'));
    IF v_flag NOT IN ('Y', 'N') THEN
        RAISE e_invalid_flag;
    END IF;

    -- Confirm the permit category exists in PERMIT_TYPES lookup
    SELECT COUNT(*)
    INTO   v_type_exists
    FROM   permit_types pt
    WHERE  pt.permit_type_id = p_permit_type_id;

    IF v_type_exists = 0 THEN
        RAISE e_invalid_ptype;
    END IF;

    -- Structural engineering review adds a 0.5% technical review surcharge
    IF v_flag = 'Y' THEN
        v_surcharge := 0.005;
    END IF;

    -- Null valuations default to minimum $5,000 municipal baseline
    v_effective_val := NVL(p_estimated_cost, 5000);
    v_fee := ROUND(GREATEST(v_effective_val * (p_base_rate + v_surcharge), p_min_fee), 2);

    RETURN v_fee;
EXCEPTION
    WHEN e_negative_cost THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Permit fee calculation failed: estimated cost cannot be negative.');
    WHEN e_invalid_ptype THEN
        RAISE_APPLICATION_ERROR(-20002,
            'Permit fee calculation failed: permit_type_id does not exist in PERMIT_TYPES.');
    WHEN e_invalid_flag THEN
        RAISE_APPLICATION_ERROR(-20003,
            'Permit fee calculation failed: structural_notification must be Y or N.');
    WHEN e_invalid_rates THEN
        RAISE_APPLICATION_ERROR(-20004,
            'Permit fee calculation failed: fee rate and minimum fee must be non-negative.');
    WHEN VALUE_ERROR THEN
        RAISE_APPLICATION_ERROR(-20005,
            'Permit fee calculation failed: numeric overflow or invalid numeric input.');
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20099,
            'Unexpected error in fn_calc_permit_fee: ' || SQLERRM);
END fn_calc_permit_fee;
/

SHOW ERRORS FUNCTION fn_calc_permit_fee
