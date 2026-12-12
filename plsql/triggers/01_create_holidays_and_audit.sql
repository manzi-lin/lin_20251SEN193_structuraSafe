-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/01_create_holidays_and_audit.sql
-- Purpose      : Task 1 - Create HOLIDAYS and DML_AUDIT_LOG tables in
--                STRUCTURASAFE_DATA with named constraints in STRUCTURASAFE_IDX,
--                and seed upcoming-month public holidays.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

-- Drop safely if re-running Phase VI setup
BEGIN
    FOR t IN (
        SELECT table_name FROM user_tables WHERE table_name IN ('HOLIDAYS', 'DML_AUDIT_LOG')
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
    FOR s IN (
        SELECT sequence_name FROM user_sequences WHERE sequence_name IN ('SEQ_HOLIDAYS', 'SEQ_DML_AUDIT_LOG')
    ) LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/

-- -----------------------------------------------------------------------------
-- 1. SEQUENCES
-- -----------------------------------------------------------------------------
CREATE SEQUENCE seq_holidays      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_dml_audit_log START WITH 1 INCREMENT BY 1 NOCACHE;

-- -----------------------------------------------------------------------------
-- 2. HOLIDAYS TABLE (Stores Public Holidays Checked by DML Restriction Rule)
-- -----------------------------------------------------------------------------
CREATE TABLE holidays (
    holiday_id    NUMBER(6)     DEFAULT seq_holidays.NEXTVAL CONSTRAINT nn_hol_id      NOT NULL,
    holiday_date  DATE          CONSTRAINT nn_hol_date    NOT NULL,
    holiday_name  VARCHAR2(120) CONSTRAINT nn_hol_name    NOT NULL,
    holiday_scope VARCHAR2(30)  DEFAULT 'PUBLIC' CONSTRAINT nn_hol_scope NOT NULL,
    is_recurring  CHAR(1)       DEFAULT 'N'      CONSTRAINT nn_hol_recur NOT NULL,
    created_at    DATE          DEFAULT SYSDATE  CONSTRAINT nn_hol_crt   NOT NULL,
    CONSTRAINT pk_holidays       PRIMARY KEY (holiday_id) USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT uq_holidays_date  UNIQUE (holiday_date)    USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT ck_holidays_scope CHECK (holiday_scope IN ('PUBLIC', 'MUNICIPAL', 'NATIONAL')),
    CONSTRAINT ck_holidays_recur CHECK (is_recurring IN ('Y', 'N'))
) TABLESPACE structurasafe_data;

-- -----------------------------------------------------------------------------
-- 3. DML_AUDIT_LOG TABLE (Tracks Every DML Attempt: ALLOWED or DENIED)
-- -----------------------------------------------------------------------------
CREATE TABLE dml_audit_log (
    audit_log_id          NUMBER(14)    DEFAULT seq_dml_audit_log.NEXTVAL CONSTRAINT nn_daud_id    NOT NULL,
    db_user               VARCHAR2(60)  DEFAULT USER CONSTRAINT nn_daud_dbuser NOT NULL,
    os_user               VARCHAR2(60)  DEFAULT NVL(SYS_CONTEXT('USERENV', 'OS_USER'), 'UNKNOWN') CONSTRAINT nn_daud_osuser NOT NULL,
    client_host           VARCHAR2(80)  DEFAULT NVL(SYS_CONTEXT('USERENV', 'HOST'), 'LOCAL'),
    event_timestamp       TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_daud_ts NOT NULL,
    checked_business_date DATE          CONSTRAINT nn_daud_bdate NOT NULL,
    day_of_week           VARCHAR2(15)  CONSTRAINT nn_daud_dow   NOT NULL,
    table_name            VARCHAR2(50)  CONSTRAINT nn_daud_tbl   NOT NULL,
    operation_type        VARCHAR2(15)  CONSTRAINT nn_daud_op    NOT NULL,
    action_result         VARCHAR2(10)  CONSTRAINT nn_daud_res   NOT NULL,
    record_key            VARCHAR2(100),
    reason_message        VARCHAR2(500),
    CONSTRAINT pk_dml_audit_log    PRIMARY KEY (audit_log_id) USING INDEX TABLESPACE structurasafe_idx,
    CONSTRAINT ck_dml_audit_op     CHECK (operation_type IN ('INSERT', 'UPDATE', 'DELETE', 'SQLI_CHECK', 'SECURITY')),
    CONSTRAINT ck_dml_audit_result CHECK (action_result IN ('ALLOWED', 'DENIED'))
) TABLESPACE structurasafe_data;

CREATE INDEX idx_dml_audit_ts      ON dml_audit_log (event_timestamp)           TABLESPACE structurasafe_idx;
CREATE INDEX idx_dml_audit_tbl_res ON dml_audit_log (table_name, action_result) TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 4. SEED PUBLIC HOLIDAYS (Current & Upcoming Month + Year-Rollover Dates)
-- -----------------------------------------------------------------------------
INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2026-12-25', 'Christmas Day', 'NATIONAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2026-12-26', 'Boxing Day / Weekend Holiday Boundary', 'PUBLIC', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2027-01-01', 'New Year''s Day', 'NATIONAL', 'Y');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2027-01-02', 'Day After New Year''s (Weekend Holiday Test)', 'PUBLIC', 'N');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2027-01-18', 'Martin Luther King Jr. Day', 'PUBLIC', 'N');

INSERT INTO holidays (holiday_date, holiday_name, holiday_scope, is_recurring)
VALUES (DATE '2027-02-01', 'National Heroes Day', 'NATIONAL', 'Y');

COMMIT;

-- Verify created tables, constraints (zero SYS_C...), and seeded holidays
SELECT holiday_id, TO_CHAR(holiday_date, 'YYYY-MM-DD (DY)') AS holiday_day, holiday_name, holiday_scope
FROM   holidays
ORDER BY holiday_date;

SELECT constraint_name, constraint_type, table_name, status, validated
FROM   user_constraints
WHERE  table_name IN ('HOLIDAYS', 'DML_AUDIT_LOG')
ORDER BY table_name, constraint_type, constraint_name;
