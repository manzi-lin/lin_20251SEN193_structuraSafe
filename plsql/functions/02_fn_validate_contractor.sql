-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/functions/02_fn_validate_contractor.sql
-- Purpose      : Function (Validation) - Checks contractor existence, ACTIVE
--                status, and non-expired accreditation as of a given date.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE FUNCTION fn_validate_contractor (
    p_contractor_id IN contractors_engineers.contractor_id%TYPE,
    p_as_of_date    IN DATE DEFAULT SYSDATE
) RETURN VARCHAR2
IS
    v_status contractors_engineers.account_status%TYPE;
    v_expiry contractors_engineers.license_expiry%TYPE;
    v_ref_dt DATE;
BEGIN
    IF p_contractor_id IS NULL THEN
        RETURN 'INVALID_INPUT';
    END IF;

    v_ref_dt := TRUNC(NVL(p_as_of_date, SYSDATE));

    SELECT ce.account_status, ce.license_expiry
    INTO   v_status, v_expiry
    FROM   contractors_engineers ce
    WHERE  ce.contractor_id = p_contractor_id;

    IF v_status = 'SUSPENDED' THEN
        RETURN 'SUSPENDED';
    ELSIF v_status = 'EXPIRED' OR TRUNC(v_expiry) < v_ref_dt THEN
        RETURN 'EXPIRED';
    ELSIF v_status = 'ACTIVE' THEN
        RETURN 'VALID';
    ELSE
        RETURN 'INVALID_INPUT';
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'NOT_FOUND';
    WHEN TOO_MANY_ROWS THEN
        RETURN 'INVALID_INPUT';
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20098,
            'Unexpected error in fn_validate_contractor: ' || SQLERRM);
END fn_validate_contractor;
/

SHOW ERRORS FUNCTION fn_validate_contractor
