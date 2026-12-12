-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/procedures/05_sp_register_permit_application.sql
-- Purpose      : Procedure (IN, OUT, IN OUT) - Validates contractor license,
--                computes assessed fee, inserts PERMIT_APPLICATIONS, links parcel
--                in PERMIT_PROPERTY_LINKS, and records an audit event atomically.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE PROCEDURE sp_register_permit_application (
    p_permit_number   IN     permit_applications.permit_number%TYPE,
    p_permit_type_id  IN     permit_applications.permit_type_id%TYPE,
    p_contractor_id   IN     permit_applications.contractor_id%TYPE,
    p_property_id     IN     building_properties.property_id%TYPE,
    p_description     IN     permit_applications.description%TYPE,
    p_estimated_cost  IN     permit_applications.estimated_cost%TYPE,
    p_struct_notif    IN     permit_applications.structural_notification%TYPE DEFAULT 'N',
    p_assessed_fee    OUT    permit_applications.assessed_permit_fee%TYPE,
    p_status_msg      IN OUT VARCHAR2
)
IS
    v_contractor_state VARCHAR2(30);
    v_prop_exists      NUMBER := 0;
    v_next_link_id     permit_property_links.record_id%TYPE;
    v_req_tag          VARCHAR2(100);

    e_missing_required  EXCEPTION;
    e_invalid_contr     EXCEPTION;
    e_property_missing  EXCEPTION;
    e_duplicate_permit  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_missing_required, -20007);
    PRAGMA EXCEPTION_INIT(e_invalid_contr,    -20004);
    PRAGMA EXCEPTION_INIT(e_property_missing, -20008);
    PRAGMA EXCEPTION_INIT(e_duplicate_permit, -20005);
BEGIN
    v_req_tag := NVL(TRIM(p_status_msg), 'INTAKE-API');
    p_assessed_fee := 0;

    SAVEPOINT sp_before_register;

    IF TRIM(p_permit_number) IS NULL OR p_permit_type_id IS NULL OR p_property_id IS NULL THEN
        RAISE e_missing_required;
    END IF;

    -- 1. Validate contractor accreditation via standalone function
    v_contractor_state := fn_validate_contractor(p_contractor_id, SYSDATE);
    IF v_contractor_state <> 'VALID' THEN
        RAISE e_invalid_contr;
    END IF;

    -- 2. Confirm target parcel exists in BUILDING_PROPERTIES
    SELECT COUNT(*)
    INTO   v_prop_exists
    FROM   building_properties bp
    WHERE  bp.property_id = p_property_id;

    IF v_prop_exists = 0 THEN
        RAISE e_property_missing;
    END IF;

    -- 3. Calculate permit fee using centralized calculation function
    p_assessed_fee := fn_calc_permit_fee(
        p_estimated_cost => p_estimated_cost,
        p_permit_type_id => p_permit_type_id,
        p_struct_notif   => p_struct_notif
    );

    -- 4. Insert permit master record
    BEGIN
        INSERT INTO permit_applications (
            permit_number, permit_type_id, contractor_id, description,
            permit_creation_date, filed_date, current_status, current_status_date,
            estimated_cost, structural_notification, assessed_permit_fee, fee_status
        ) VALUES (
            TRIM(p_permit_number), p_permit_type_id, p_contractor_id, p_description,
            TRUNC(SYSDATE), TRUNC(SYSDATE), 'FILED', TRUNC(SYSDATE),
            p_estimated_cost, UPPER(NVL(TRIM(p_struct_notif), 'N')), p_assessed_fee, 'UNPAID'
        );
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE e_duplicate_permit;
    END;

    -- 5. Link permit to parcel via junction table PERMIT_PROPERTY_LINKS
    SELECT NVL(MAX(ppl.record_id), 0) + 1
    INTO   v_next_link_id
    FROM   permit_property_links ppl;

    INSERT INTO permit_property_links (record_id, permit_number, property_id)
    VALUES (v_next_link_id, TRIM(p_permit_number), p_property_id);

    -- 6. Log intake event in AUDIT_LOG_EVENTS
    INSERT INTO audit_log_events (
        entity_name, action_type, record_ref, old_value, new_value
    ) VALUES (
        'PERMIT_APPLICATIONS',
        'INSERT',
        TRIM(p_permit_number),
        NULL,
        'STATUS=FILED; FEE=' || TO_CHAR(p_assessed_fee) || '; TAG=' || v_req_tag
    );

    p_status_msg := '[' || v_req_tag || '] Registered permit ' || TRIM(p_permit_number)
                 || ' with assessed fee $' || TO_CHAR(p_assessed_fee, 'FM999,999,990.00');
EXCEPTION
    WHEN e_missing_required THEN
        ROLLBACK TO sp_before_register;
        RAISE_APPLICATION_ERROR(-20007,
            'Registration failed: permit_number, permit_type_id, and property_id are mandatory.');
    WHEN e_invalid_contr THEN
        ROLLBACK TO sp_before_register;
        RAISE_APPLICATION_ERROR(-20004,
            'Registration failed: contractor status is ' || v_contractor_state || ' (must be VALID/ACTIVE).');
    WHEN e_property_missing THEN
        ROLLBACK TO sp_before_register;
        RAISE_APPLICATION_ERROR(-20008,
            'Registration failed: parcel property_id ' || TO_CHAR(p_property_id) || ' not found.');
    WHEN e_duplicate_permit THEN
        ROLLBACK TO sp_before_register;
        RAISE_APPLICATION_ERROR(-20005,
            'Registration failed: permit_number "' || TRIM(p_permit_number) || '" already exists.');
    WHEN OTHERS THEN
        ROLLBACK TO sp_before_register;
        IF SQLCODE BETWEEN -20999 AND -20000 THEN
            RAISE;
        END IF;
        RAISE_APPLICATION_ERROR(-20095,
            'Registration failed in sp_register_permit_application: ' || SQLERRM);
END sp_register_permit_application;
/

SHOW ERRORS PROCEDURE sp_register_permit_application
