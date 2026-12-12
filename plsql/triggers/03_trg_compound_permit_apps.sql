-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/triggers/03_trg_compound_permit_apps.sql
-- Purpose      : Task 3 & Task 4 - COMPOUND TRIGGER on PERMIT_APPLICATIONS.
--                Evaluates weekday/holiday rule ONCE per statement (BEFORE STMT),
--                buffers affected keys (AFTER EACH ROW), and queries total table
--                count safely in AFTER STATEMENT without ORA-04091 mutating error.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE TRIGGER trg_cmp_permit_app_guard
FOR INSERT OR UPDATE OR DELETE ON permit_applications
COMPOUND TRIGGER

    TYPE t_row_audit IS RECORD (
        op_type    dml_audit_log.operation_type%TYPE,
        permit_no  permit_applications.permit_number%TYPE
    );
    TYPE t_row_audit_tab IS TABLE OF t_row_audit INDEX BY PLS_INTEGER;

    g_rows         t_row_audit_tab;
    g_eval_dt      DATE;
    g_verdict      VARCHAR2(300);
    g_stmt_op      dml_audit_log.operation_type%TYPE;

    -- -------------------------------------------------------------------------
    -- 1. BEFORE STATEMENT: Evaluate date/holiday policy ONCE per SQL statement
    -- -------------------------------------------------------------------------
    BEFORE STATEMENT IS
    BEGIN
        g_rows.DELETE;
        g_eval_dt := pkg_audit_security.get_effective_date;
        g_verdict := fn_check_weekday_or_holiday(g_eval_dt);

        g_stmt_op := CASE
                         WHEN INSERTING THEN 'INSERT'
                         WHEN UPDATING  THEN 'UPDATE'
                         ELSE 'DELETE'
                     END;

        IF g_verdict LIKE 'DENIED_HOLIDAY:%' THEN
            pkg_audit_security.pr_log_dml_audit(
                p_table_name => 'PERMIT_APPLICATIONS',
                p_operation  => g_stmt_op,
                p_result     => 'DENIED',
                p_record_key => 'STATEMENT_BLOCKED',
                p_reason     => g_verdict,
                p_eval_date  => g_eval_dt
            );
            RAISE_APPLICATION_ERROR(-20602,
                'ACCESS DENIED on PERMIT_APPLICATIONS (' || g_stmt_op || '): '
                || g_verdict || '. Changes are prohibited on upcoming public holidays.');
        ELSIF g_verdict LIKE 'DENIED_WEEKDAY:%' THEN
            pkg_audit_security.pr_log_dml_audit(
                p_table_name => 'PERMIT_APPLICATIONS',
                p_operation  => g_stmt_op,
                p_result     => 'DENIED',
                p_record_key => 'STATEMENT_BLOCKED',
                p_reason     => g_verdict,
                p_eval_date  => g_eval_dt
            );
            RAISE_APPLICATION_ERROR(-20601,
                'ACCESS DENIED on PERMIT_APPLICATIONS (' || g_stmt_op || '): '
                || g_verdict || '. Employee DML is only allowed on non-holiday weekends.');
        END IF;
    END BEFORE STATEMENT;

    -- -------------------------------------------------------------------------
    -- 2. AFTER EACH ROW: Collect affected primary keys without mutating queries
    -- -------------------------------------------------------------------------
    AFTER EACH ROW IS
        v_idx PLS_INTEGER := g_rows.COUNT + 1;
    BEGIN
        g_rows(v_idx).op_type   := g_stmt_op;
        g_rows(v_idx).permit_no := CASE
                                       WHEN DELETING THEN :OLD.permit_number
                                       ELSE :NEW.permit_number
                                   END;
    END AFTER EACH ROW;

    -- -------------------------------------------------------------------------
    -- 3. AFTER STATEMENT: Query table safely (no ORA-04091) & persist audit log
    -- -------------------------------------------------------------------------
    AFTER STATEMENT IS
        v_total_permits NUMBER := 0;
    BEGIN
        -- Reading PERMIT_APPLICATIONS here would raise ORA-04091 in a simple row trigger
        SELECT COUNT(*)
        INTO   v_total_permits
        FROM   permit_applications;

        IF g_rows.COUNT > 0 THEN
            FOR i IN 1 .. g_rows.COUNT LOOP
                pkg_audit_security.pr_log_dml_audit(
                    p_table_name => 'PERMIT_APPLICATIONS',
                    p_operation  => g_rows(i).op_type,
                    p_result     => 'ALLOWED',
                    p_record_key => g_rows(i).permit_no,
                    p_reason     => 'Permitted non-holiday weekend window; post-DML permit count=' || TO_CHAR(v_total_permits),
                    p_eval_date  => g_eval_dt
                );
            END LOOP;
        ELSE
            pkg_audit_security.pr_log_dml_audit(
                p_table_name => 'PERMIT_APPLICATIONS',
                p_operation  => g_stmt_op,
                p_result     => 'ALLOWED',
                p_record_key => '0_ROWS_MATCHED',
                p_reason     => 'Permitted non-holiday weekend window (0 rows affected); count=' || TO_CHAR(v_total_permits),
                p_eval_date  => g_eval_dt
            );
        END IF;
    END AFTER STATEMENT;

END trg_cmp_permit_app_guard;
/

SHOW ERRORS TRIGGER trg_cmp_permit_app_guard
