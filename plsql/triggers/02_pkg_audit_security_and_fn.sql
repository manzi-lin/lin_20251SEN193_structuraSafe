-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/02_pkg_audit_security_and_fn.sql
-- Purpose      : Task 2 & Task 4 - Centralized audit logger using PRAGMA
--                AUTONOMOUS_TRANSACTION, upcoming-month holiday & weekday check
--                package/function, and session test-date helper.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

-- -----------------------------------------------------------------------------
-- 1. PACKAGE SPECIFICATION: PKG_AUDIT_SECURITY
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_audit_security AS

    -- Custom rule exceptions
    e_weekday_denied EXCEPTION;
    e_holiday_denied EXCEPTION;
    e_sqli_blocked   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_weekday_denied, -20601);
    PRAGMA EXCEPTION_INIT(e_holiday_denied, -20602);
    PRAGMA EXCEPTION_INIT(e_sqli_blocked,   -20650);

    -- Controlled test-date simulation API (returns SYSDATE in production when NULL)
    PROCEDURE set_test_date (
        p_eval_date   IN DATE,
        p_anchor_date IN DATE DEFAULT NULL
    );
    PROCEDURE clear_test_date;
    FUNCTION get_effective_date RETURN DATE;
    FUNCTION get_anchor_date    RETURN DATE;

    -- Core weekday + upcoming-month holiday evaluator
    FUNCTION fn_check_dml_window (
        p_eval_date   IN DATE DEFAULT NULL,
        p_anchor_date IN DATE DEFAULT NULL
    ) RETURN VARCHAR2;

    -- Autonomous audit writer so DENIED attempts commit even after rollback
    PROCEDURE pr_log_dml_audit (
        p_table_name   IN dml_audit_log.table_name%TYPE,
        p_operation    IN dml_audit_log.operation_type%TYPE,
        p_result       IN dml_audit_log.action_result%TYPE,
        p_record_key   IN dml_audit_log.record_key%TYPE,
        p_reason       IN dml_audit_log.reason_message%TYPE,
        p_eval_date    IN DATE DEFAULT NULL
    );

END pkg_audit_security;
/

SHOW ERRORS PACKAGE pkg_audit_security

-- -----------------------------------------------------------------------------
-- 2. PACKAGE BODY: PKG_AUDIT_SECURITY
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_audit_security AS

    g_sim_eval_date   DATE := NULL;
    g_sim_anchor_date DATE := NULL;

    PROCEDURE set_test_date (
        p_eval_date   IN DATE,
        p_anchor_date IN DATE DEFAULT NULL
    ) IS
    BEGIN
        g_sim_eval_date   := TRUNC(p_eval_date);
        g_sim_anchor_date := TRUNC(NVL(p_anchor_date, p_eval_date));
    END set_test_date;

    PROCEDURE clear_test_date IS
    BEGIN
        g_sim_eval_date   := NULL;
        g_sim_anchor_date := NULL;
    END clear_test_date;

    FUNCTION get_effective_date RETURN DATE IS
    BEGIN
        RETURN NVL(g_sim_eval_date, SYSDATE);
    END get_effective_date;

    FUNCTION get_anchor_date RETURN DATE IS
    BEGIN
        RETURN NVL(g_sim_anchor_date, NVL(g_sim_eval_date, SYSDATE));
    END get_anchor_date;

    FUNCTION fn_check_dml_window (
        p_eval_date   IN DATE DEFAULT NULL,
        p_anchor_date IN DATE DEFAULT NULL
    ) RETURN VARCHAR2 IS
        v_eval_dt       DATE;
        v_anchor_dt     DATE;
        v_window_start  DATE;
        v_window_end    DATE;
        v_day_abbr      VARCHAR2(10);
        v_day_full      VARCHAR2(20);
        v_holiday_name  holidays.holiday_name%TYPE;
    BEGIN
        v_eval_dt   := TRUNC(NVL(p_eval_date, get_effective_date));
        v_anchor_dt := TRUNC(NVL(p_anchor_date, get_anchor_date));

        -- Upcoming-month boundary: start of reference month/day through LAST_DAY of next month.
        -- ADD_MONTHS + LAST_DAY handles 28/29/30/31 day month-ends & Dec->Jan year rollovers cleanly.
        v_window_start := TRUNC(v_anchor_dt);
        v_window_end   := LAST_DAY(ADD_MONTHS(TRUNC(v_anchor_dt, 'MM'), 1));

        -- 1. Check HOLIDAYS table within active upcoming-month horizon
        BEGIN
            SELECT h.holiday_name
            INTO   v_holiday_name
            FROM   holidays h
            WHERE  TRUNC(h.holiday_date) = v_eval_dt
              AND  TRUNC(h.holiday_date) BETWEEN v_window_start AND v_window_end
              AND  ROWNUM = 1;

            RETURN 'DENIED_HOLIDAY: ' || v_holiday_name || ' (' || TO_CHAR(v_eval_dt, 'YYYY-MM-DD') || ')';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

        -- 2. Check Mon-Fri using fixed ENGLISH date language (locale-independent)
        v_day_abbr := TO_CHAR(v_eval_dt, 'DY',  'NLS_DATE_LANGUAGE=ENGLISH');
        v_day_full := TRIM(TO_CHAR(v_eval_dt, 'DAY', 'NLS_DATE_LANGUAGE=ENGLISH'));

        IF v_day_abbr IN ('MON', 'TUE', 'WED', 'THU', 'FRI') THEN
            RETURN 'DENIED_WEEKDAY: ' || v_day_full || ' (' || TO_CHAR(v_eval_dt, 'YYYY-MM-DD') || ')';
        END IF;

        -- 3. Non-holiday Saturday or Sunday
        RETURN 'ALLOWED';
    EXCEPTION
        WHEN OTHERS THEN
            RETURN 'DENIED_WEEKDAY: Safety fallback block (' || SQLERRM || ')';
    END fn_check_dml_window;

    PROCEDURE pr_log_dml_audit (
        p_table_name   IN dml_audit_log.table_name%TYPE,
        p_operation    IN dml_audit_log.operation_type%TYPE,
        p_result       IN dml_audit_log.action_result%TYPE,
        p_record_key   IN dml_audit_log.record_key%TYPE,
        p_reason       IN dml_audit_log.reason_message%TYPE,
        p_eval_date    IN DATE DEFAULT NULL
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        v_dt       DATE;
        v_dow      VARCHAR2(15);
    BEGIN
        v_dt  := TRUNC(NVL(p_eval_date, get_effective_date));
        v_dow := TRIM(TO_CHAR(v_dt, 'DAY', 'NLS_DATE_LANGUAGE=ENGLISH'));

        INSERT INTO dml_audit_log (
            checked_business_date, day_of_week, table_name,
            operation_type, action_result, record_key, reason_message
        ) VALUES (
            v_dt, v_dow, p_table_name,
            p_operation, p_result, SUBSTR(p_record_key, 1, 100), SUBSTR(p_reason, 1, 500)
        );
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
    END pr_log_dml_audit;

END pkg_audit_security;
/

SHOW ERRORS PACKAGE BODY pkg_audit_security

-- -----------------------------------------------------------------------------
-- 3. STANDALONE FUNCTION: FN_CHECK_WEEKDAY_OR_HOLIDAY (Task 2 Deliverable)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_check_weekday_or_holiday (
    p_check_date IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
BEGIN
    RETURN pkg_audit_security.fn_check_dml_window(p_eval_date => p_check_date);
END fn_check_weekday_or_holiday;
/

SHOW ERRORS FUNCTION fn_check_weekday_or_holiday
