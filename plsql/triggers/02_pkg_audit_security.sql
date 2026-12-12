-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/02_pkg_audit_security.sql
-- Purpose      : Tasks 2, 4 & 6 - Creates:
--                1) pkg_audit_security (autonomous DML audit logger, controlled
--                   date simulation for testing, & SQL-injection-safe lookup)
--                2) Standalone function fn_check_dml_window_rule(p_check_date)
--                3) Standalone procedure sp_safe_search_permits (bind + assert)
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

-- -----------------------------------------------------------------------------
-- 1. PACKAGE SPECIFICATION: pkg_audit_security
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_audit_security AS

    -- Admin-only date override for deterministic weekday/weekend/holiday tests
    PROCEDURE set_simulated_date (
        p_test_date IN DATE DEFAULT NULL
    );

    FUNCTION get_effective_date RETURN DATE;

    -- Autonomous audit logger (commits ALLOWED & DENIED attempts independently)
    PROCEDURE pr_log_dml_attempt (
        p_db_user        IN dml_audit_log.db_user%TYPE,
        p_eff_rule_date  IN dml_audit_log.effective_rule_date%TYPE,
        p_target_table   IN dml_audit_log.target_table%TYPE,
        p_dml_operation  IN dml_audit_log.dml_operation%TYPE,
        p_attempt_result IN dml_audit_log.attempt_result%TYPE,
        p_record_key     IN dml_audit_log.record_key%TYPE,
        p_reason_message IN dml_audit_log.reason_message%TYPE
    );

END pkg_audit_security;
/

SHOW ERRORS PACKAGE pkg_audit_security

-- -----------------------------------------------------------------------------
-- 2. PACKAGE BODY: pkg_audit_security
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_audit_security AS

    g_simulated_date DATE := NULL;

    PROCEDURE set_simulated_date (
        p_test_date IN DATE DEFAULT NULL
    ) IS
    BEGIN
        -- Defense-in-depth: block non-owner callers even if EXECUTE were granted accidentally
        IF USER <> 'LIN_ADMIN' THEN
            RAISE_APPLICATION_ERROR(-20120,
                'Security violation: only LIN_ADMIN may adjust simulated audit test dates.');
        END IF;

        IF p_test_date IS NULL THEN
            g_simulated_date := NULL;
        ELSE
            g_simulated_date := TRUNC(p_test_date);
        END IF;
    END set_simulated_date;

    FUNCTION get_effective_date RETURN DATE IS
    BEGIN
        RETURN TRUNC(NVL(g_simulated_date, SYSDATE));
    END get_effective_date;

    PROCEDURE pr_log_dml_attempt (
        p_db_user        IN dml_audit_log.db_user%TYPE,
        p_eff_rule_date  IN dml_audit_log.effective_rule_date%TYPE,
        p_target_table   IN dml_audit_log.target_table%TYPE,
        p_dml_operation  IN dml_audit_log.dml_operation%TYPE,
        p_attempt_result IN dml_audit_log.attempt_result%TYPE,
        p_record_key     IN dml_audit_log.record_key%TYPE,
        p_reason_message IN dml_audit_log.reason_message%TYPE
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO dml_audit_log (
            db_user, os_user, action_timestamp, effective_rule_date,
            target_table, dml_operation, attempt_result, record_key, reason_message
        ) VALUES (
            NVL(p_db_user, USER),
            SYS_CONTEXT('USERENV', 'OS_USER'),
            SYSTIMESTAMP,
            TRUNC(NVL(p_eff_rule_date, SYSDATE)),
            UPPER(TRIM(p_target_table)),
            UPPER(TRIM(p_dml_operation)),
            UPPER(TRIM(p_attempt_result)),
            SUBSTR(p_record_key, 1, 100),
            SUBSTR(p_reason_message, 1, 500)
        );
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END pr_log_dml_attempt;

END pkg_audit_security;
/

SHOW ERRORS PACKAGE BODY pkg_audit_security

-- -----------------------------------------------------------------------------
-- 3. STANDALONE FUNCTION: fn_check_dml_window_rule (Task 2)
--    Checks whether the effective date is:
--      a) A weekday (Monday-Friday), OR
--      b) A public holiday in the active upcoming-month / current window
--    Returns 'ALLOWED' or 'DENIED: <clear explanation>'.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_check_dml_window_rule (
    p_check_date IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
    v_eff_date         DATE;
    v_day_abbr         VARCHAR2(10);
    v_day_full         VARCHAR2(20);
    v_anchor_month     DATE;
    v_win_start        DATE;
    v_win_end          DATE;
    v_holiday_name     holidays.holiday_name%TYPE;
BEGIN
    v_eff_date := TRUNC(NVL(p_check_date, pkg_audit_security.get_effective_date));

    -- Locale-independent English weekday check
    v_day_abbr := TO_CHAR(v_eff_date, 'DY',  'NLS_DATE_LANGUAGE=ENGLISH');
    v_day_full := RTRIM(TO_CHAR(v_eff_date, 'Day', 'NLS_DATE_LANGUAGE=ENGLISH'));

    IF v_day_abbr IN ('MON', 'TUE', 'WED', 'THU', 'FRI') THEN
        RETURN 'DENIED: Employee DML is blocked on weekdays ('
            || v_day_full || ', ' || TO_CHAR(v_eff_date, 'YYYY-MM-DD') || ').';
    END IF;

    -- Compute month-safe & year-safe upcoming-month boundary using TRUNC(..., 'MM')
    -- Window spans current month start through the end of the upcoming month relative to SYSDATE.
    v_anchor_month := TRUNC(LEAST(TRUNC(SYSDATE), v_eff_date), 'MM');
    v_win_start    := v_anchor_month;
    v_win_end      := LAST_DAY(ADD_MONTHS(TRUNC(TRUNC(SYSDATE), 'MM'), 1));

    BEGIN
        SELECT h.holiday_name
        INTO   v_holiday_name
        FROM   holidays h
        WHERE  h.holiday_date = v_eff_date
          AND  h.is_active    = 'Y'
          AND  h.holiday_date BETWEEN v_win_start AND v_win_end;

        RETURN 'DENIED: Employee DML is blocked on public holiday "'
            || v_holiday_name || '" (' || TO_CHAR(v_eff_date, 'YYYY-MM-DD') || ').';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    RETURN 'ALLOWED';
EXCEPTION
    WHEN OTHERS THEN
        RETURN 'DENIED: Rule validation error (' || SQLERRM || ').';
END fn_check_dml_window_rule;
/

SHOW ERRORS FUNCTION fn_check_dml_window_rule

-- -----------------------------------------------------------------------------
-- 4. SQL-INJECTION-SAFE SEARCH PROCEDURE: sp_safe_search_permits (Task 6)
--    Rejects metacharacters/tautologies via regex allowlist and binds inputs.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_safe_search_permits (
    p_permit_pattern IN  VARCHAR2,
    p_match_count    OUT NUMBER
)
IS
    v_clean_input VARCHAR2(30);
    v_sql         VARCHAR2(400);

    e_sqli_detected EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_sqli_detected, -20110);
BEGIN
    p_match_count := 0;

    IF p_permit_pattern IS NULL THEN
        RAISE e_sqli_detected;
    END IF;

    -- Strict alphanumeric allowlist: permits are only A-Z, 0-9, '-' or '_' (no quotes, spaces, semicolons, OR '--')
    IF NOT REGEXP_LIKE(TRIM(p_permit_pattern), '^[A-Za-z0-9_-]{1,30}$') THEN
        RAISE e_sqli_detected;
    END IF;

    v_clean_input := TRIM(p_permit_pattern);

    -- Parameterized bind execution guarantees literals can never alter SQL syntax
    v_sql := 'SELECT COUNT(*) FROM permit_applications WHERE permit_number = :p_perm';
    EXECUTE IMMEDIATE v_sql INTO p_match_count USING v_clean_input;
EXCEPTION
    WHEN e_sqli_detected THEN
        RAISE_APPLICATION_ERROR(-20110,
            'Security block (SQL Injection defense): permit input "'
            || SUBSTR(NVL(p_permit_pattern, 'NULL'), 1, 40)
            || '" contains disallowed characters or SQL syntax.');
    WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20199,
            'Unexpected error in sp_safe_search_permits: ' || SQLERRM);
END sp_safe_search_permits;
/

SHOW ERRORS PROCEDURE sp_safe_search_permits
