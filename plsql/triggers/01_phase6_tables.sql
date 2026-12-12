-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/01_phase6_tables.sql
-- Purpose      : Task 1 - Create HOLIDAYS and DML_AUDIT_LOG tables in
--                STRUCTURASAFE_DATA (indexes in STRUCTURASAFE_IDX) with named
--                constraints, and seed current + upcoming month holidays.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

-- Safely drop/recreate only if re-running Phase VI setup cleanly
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE dml_audit_log CASCADE CONSTRAINTS PURGE';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE holidays CASCADE CONSTRAINTS PURGE';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE seq_dml_audit_log';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE seq_holidays';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE SEQUENCE seq_holidays      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_dml_audit_log START WITH 1 INCREMENT BY 1 NOCACHE;

-- -----------------------------------------------------------------------------
-- 1. HOLIDAYS TABLE (Stores public holidays for active + upcoming month checks)
-- -----------------------------------------------------------------------------
CREATE TABLE holidays (
    holiday_id    NUMBER(6)     DEFAULT seq_holidays.NEXTVAL CONSTRAINT nn_hol_id     NOT NULL,
    holiday_date  DATE          CONSTRAINT nn_hol_date   NOT NULL,
    holiday_name  VARCHAR2(120) CONSTRAINT nn_hol_name   NOT NULL,
    holiday_scope VARCHAR2(20)  DEFAULT 'NATIONAL' CONSTRAINT nn_hol_scope NOT NULL,
    is_active     CHAR(1)       DEFAULT 'Y'        CONSTRAINT nn_hol_act   NOT NULL,
    created_at    DATE          DEFAULT SYSDATE    CONSTRAINT nn_hol_crt   NOT NULL,
    CONSTRAINT pk_holidays         PRIMARY KEY (holiday_id) USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT uq_holidays_date    UNIQUE (holiday_date)    USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT ck_holidays_trunc   CHECK (holiday_date = TRUNC(holiday_date)),
    CONSTRAINT ck_holidays_scope   CHECK (holiday_scope IN ('NATIONAL', 'MUNICIPAL', 'OBSERVED')),
    CONSTRAINT ck_holidays_active  CHECK (is_active IN ('Y', 'N'))
) TABLESPACE structurasafe_data;

-- -----------------------------------------------------------------------------
-- 2. DML_AUDIT_LOG TABLE (Logs EVERY DML attempt: ALLOWED or DENIED)
-- -----------------------------------------------------------------------------
CREATE TABLE dml_audit_log (
    audit_log_id        NUMBER(14)    DEFAULT seq_dml_audit_log.NEXTVAL CONSTRAINT nn_daud_id    NOT NULL,
    db_user             VARCHAR2(60)  DEFAULT USER                       CONSTRAINT nn_daud_user  NOT NULL,
    os_user             VARCHAR2(80)  DEFAULT SYS_CONTEXT('USERENV', 'OS_USER'),
    action_timestamp    TIMESTAMP     DEFAULT SYSTIMESTAMP               CONSTRAINT nn_daud_ts    NOT NULL,
    effective_rule_date DATE          CONSTRAINT nn_daud_eff_dt          NOT NULL,
    target_table        VARCHAR2(50)  CONSTRAINT nn_daud_tbl             NOT NULL,
    dml_operation       VARCHAR2(15)  CONSTRAINT nn_daud_op              NOT NULL,
    attempt_result      VARCHAR2(10)  CONSTRAINT nn_daud_res             NOT NULL,
    record_key          VARCHAR2(100),
    reason_message      VARCHAR2(500) CONSTRAINT nn_daud_msg             NOT NULL,
    CONSTRAINT pk_dml_audit_log    PRIMARY KEY (audit_log_id) USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT ck_daud_operation   CHECK (dml_operation IN ('INSERT', 'UPDATE', 'DELETE')),
    CONSTRAINT ck_daud_result      CHECK (attempt_result IN ('ALLOWED', 'DENIED'))
) TABLESPACE structurasafe_data;

CREATE INDEX idx_daud_tbl_ts ON dml_audit_log (target_table, action_timestamp) TABLESPACE structurasafe_idx;
CREATE INDEX idx_daud_res_user ON dml_audit_log (attempt_result, db_user) TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 3. SEED HOLIDAYS FOR CURRENT MONTH (DEC 2026) & UPCOMING MONTH (JAN 2027)
--    Includes both weekday & weekend holidays (e.g., Sat Jan 02, 2027)
-- -----------------------------------------------------------------------------
INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2026-12-25', 'Christmas Day', 'NATIONAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2026-12-26', 'Boxing Day (Weekend Holiday)', 'NATIONAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2027-01-01', 'New Year Day', 'NATIONAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2027-01-02', 'Day After New Year (Weekend Holiday - Upcoming Month)', 'OBSERVED', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2027-01-18', 'Municipal Infrastructure Civic Day', 'MUNICIPAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_active)
VALUES (DATE '2027-02-01', 'National Heroes Day (Future Month Boundary Test)', 'NATIONAL', 'Y');

COMMIT;

SELECT holiday_id,
       TO_CHAR(holiday_date, 'YYYY-MM-DD (DY)', 'NLS_DATE_LANGUAGE=ENGLISH') AS holiday_day,
       holiday_name,
       holiday_scope,
       is_active
FROM   holidays
ORDER BY holiday_date;
