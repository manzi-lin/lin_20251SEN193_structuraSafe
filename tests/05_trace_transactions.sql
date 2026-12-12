-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : tests/05_trace_transactions.sql
-- Purpose      : Task 5 - Trace two contrasting database transactions using
--                SQL Trace (DBMS_SESSION.SESSION_TRACE_ENABLE) in separate
--                connections so each produces a standalone .trc file for TKPROF.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 80

-- -----------------------------------------------------------------------------
-- TRANSACTION 1 (UNOPTIMIZED): Row-by-Row Literal Dynamic SQL + Unindexed Scan
-- -----------------------------------------------------------------------------
CONNECT lin_admin/lin@localhost:1521/grpd_20251sen193_lin_ssafe_db
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'SSAFE_TX1_UNOPT';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE);

DECLARE
    v_cnt        NUMBER := 0;
    v_insp_cnt   NUMBER := 0;
    v_street_cnt NUMBER := 0;
BEGIN
    -- Intentional anti-pattern for TKPROF comparison:
    -- 1) Non-bind literal EXECUTE IMMEDIATE causes 250 hard parses
    -- 2) Full table scan hint bypasses IDX_BPROP_UPPER_STREET repeatedly
    FOR r IN (
        SELECT permit_number
        FROM   permit_applications
        WHERE  ROWNUM <= 250
    ) LOOP
        EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM inspection_records WHERE permit_number = ''' || r.permit_number || ''''
            INTO v_cnt;
        v_insp_cnt := v_insp_cnt + v_cnt;

        SELECT /*+ NO_INDEX(bp idx_bprop_upper_street) */ COUNT(*)
        INTO   v_cnt
        FROM   building_properties bp
        WHERE  UPPER(bp.street_name) = 'PACIFIC';
        v_street_cnt := v_street_cnt + v_cnt;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('TX1 (Unoptimized) completed: inspections_scanned=' || v_insp_cnt);
END;
/

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE;

COLUMN tx1_trace_file FORMAT A130
SELECT value AS tx1_trace_file
FROM   v$diag_info
WHERE  name = 'Default Trace File';

-- -----------------------------------------------------------------------------
-- TRANSACTION 2 (OPTIMIZED): Set-Based Join + Bind Variables + Function Index
-- Reconnects first so Oracle guarantees a separate clean .trc file for TX2!
-- -----------------------------------------------------------------------------
CONNECT lin_admin/lin@localhost:1521/grpd_20251sen193_lin_ssafe_db
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'SSAFE_TX2_BULK';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE);

DECLARE
    TYPE t_perm_tab IS TABLE OF permit_applications.permit_number%TYPE;
    TYPE t_cnt_tab  IS TABLE OF NUMBER;
    l_permits    t_perm_tab;
    l_counts     t_cnt_tab;
    v_insp_cnt   NUMBER := 0;
    v_street_cnt NUMBER := 0;
    v_target_st  VARCHAR2(30) := 'PACIFIC';
BEGIN
    -- Single set-based BULK COLLECT query replacing 250 row-by-row lookups
    SELECT pa.permit_number, COUNT(ir.inspection_id)
    BULK COLLECT INTO l_permits, l_counts
    FROM   (SELECT permit_number FROM permit_applications WHERE ROWNUM <= 250) pa
    LEFT JOIN inspection_records ir
      ON   ir.permit_number = pa.permit_number
    GROUP BY pa.permit_number;

    FOR i IN 1 .. l_counts.COUNT LOOP
        v_insp_cnt := v_insp_cnt + l_counts(i);
    END LOOP;

    -- Single indexed bind-variable query utilizing IDX_BPROP_UPPER_STREET
    SELECT /*+ INDEX(bp idx_bprop_upper_street) */ COUNT(*)
    INTO   v_street_cnt
    FROM   building_properties bp
    WHERE  UPPER(bp.street_name) = v_target_st;

    DBMS_OUTPUT.PUT_LINE('TX2 (Optimized Bulk/Bind) completed: inspections_scanned=' || v_insp_cnt
                      || ', street_matches=' || v_street_cnt);
END;
/

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE;

COLUMN tx2_trace_file FORMAT A130
SELECT value AS tx2_trace_file
FROM   v$diag_info
WHERE  name = 'Default Trace File';
