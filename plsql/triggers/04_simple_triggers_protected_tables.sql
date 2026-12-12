-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/04_simple_triggers_protected_tables.sql
-- Purpose      : Task 3 & Task 4 - Enforce weekday & upcoming-month holiday rule
--                via simple BEFORE INSERT OR UPDATE OR DELETE row triggers on
--                all remaining core operational StructuraSafe tables, logging
--                every ALLOWED or DENIED attempt to DML_AUDIT_LOG autonomously.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

-- -----------------------------------------------------------------------------
-- 1. SIMPLE TRIGGER: CONTRACTORS_ENGINEERS
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_contr_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON contractors_engineers
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.contractor_id ELSE :NEW.contractor_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('CONTRACTORS_ENGINEERS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on CONTRACTORS_ENGINEERS (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('CONTRACTORS_ENGINEERS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on CONTRACTORS_ENGINEERS (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('CONTRACTORS_ENGINEERS', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 2. SIMPLE TRIGGER: BUILDING_PROPERTIES
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_bprop_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON building_properties
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.property_id ELSE :NEW.property_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('BUILDING_PROPERTIES', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on BUILDING_PROPERTIES (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('BUILDING_PROPERTIES', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on BUILDING_PROPERTIES (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('BUILDING_PROPERTIES', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 3. SIMPLE TRIGGER: PERMIT_PROPERTY_LINKS
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_pplink_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON permit_property_links
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.record_id ELSE :NEW.record_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('PERMIT_PROPERTY_LINKS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on PERMIT_PROPERTY_LINKS (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('PERMIT_PROPERTY_LINKS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on PERMIT_PROPERTY_LINKS (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('PERMIT_PROPERTY_LINKS', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 4. SIMPLE TRIGGER: INSPECTION_RECORDS
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_irec_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON inspection_records
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.inspection_id ELSE :NEW.inspection_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('INSPECTION_RECORDS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on INSPECTION_RECORDS (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('INSPECTION_RECORDS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on INSPECTION_RECORDS (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('INSPECTION_RECORDS', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 5. SIMPLE TRIGGER: STRUCTURAL_VIOLATIONS
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_viol_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON structural_violations
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.violation_id ELSE :NEW.violation_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('STRUCTURAL_VIOLATIONS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on STRUCTURAL_VIOLATIONS (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('STRUCTURAL_VIOLATIONS', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on STRUCTURAL_VIOLATIONS (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('STRUCTURAL_VIOLATIONS', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 6. SIMPLE TRIGGER: OCCUPANCY_CERTIFICATES
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_ocert_weekday_holiday
BEFORE INSERT OR UPDATE OR DELETE ON occupancy_certificates
FOR EACH ROW
DECLARE
    v_eval_dt DATE;
    v_verdict VARCHAR2(300);
    v_op      dml_audit_log.operation_type%TYPE;
    v_key     dml_audit_log.record_key%TYPE;
BEGIN
    v_eval_dt := pkg_audit_security.get_effective_date;
    v_verdict := fn_check_weekday_or_holiday(v_eval_dt);
    v_op      := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key     := NVL(TO_CHAR(CASE WHEN DELETING THEN :OLD.certificate_id ELSE :NEW.certificate_id END), 'NEW_ROW');

    IF v_verdict LIKE 'DENIED_HOLIDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('OCCUPANCY_CERTIFICATES', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20602, 'ACCESS DENIED on OCCUPANCY_CERTIFICATES (' || v_op || '): ' || v_verdict);
    ELSIF v_verdict LIKE 'DENIED_WEEKDAY:%' THEN
        pkg_audit_security.pr_log_dml_audit('OCCUPANCY_CERTIFICATES', v_op, 'DENIED', v_key, v_verdict, v_eval_dt);
        RAISE_APPLICATION_ERROR(-20601, 'ACCESS DENIED on OCCUPANCY_CERTIFICATES (' || v_op || '): ' || v_verdict);
    ELSE
        pkg_audit_security.pr_log_dml_audit('OCCUPANCY_CERTIFICATES', v_op, 'ALLOWED', v_key, 'Permitted weekend maintenance window', v_eval_dt);
    END IF;
END;
/

SHOW ERRORS

-- Verify all 7 triggers compiled and are ENABLED
COLUMN trigger_name FORMAT A32
COLUMN table_name   FORMAT A28
SELECT trigger_name, trigger_type, triggering_event, table_name, status
FROM   user_triggers
ORDER BY table_name, trigger_name;
