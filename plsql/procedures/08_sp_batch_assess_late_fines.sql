-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/procedures/08_sp_batch_assess_late_fines.sql
-- Purpose      : Explicit Cursor + BULK COLLECT + FORALL (IN, IN OUT, OUT) -
--                Fetches overdue UNPAID violations in chunks of 100, applies
--                progressive late penalties with FORALL, and bulk-logs audits.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF

CREATE OR REPLACE PROCEDURE sp_batch_assess_late_fines (
    p_cutoff_date         IN     DATE DEFAULT SYSDATE,
    p_penalty_pct         IN     NUMBER DEFAULT 0.10,
    p_running_total_added IN OUT NUMBER,
    p_rows_updated        OUT    NUMBER
)
IS
    c_batch_size CONSTANT PLS_INTEGER := 100;

    -- Explicit cursor scanning overdue UNPAID citations with row locks
    CURSOR c_overdue_violations (cp_cutoff IN DATE) IS
        SELECT sv.violation_id,
               sv.fine_amount,
               ir.permit_number
        FROM   structural_violations sv
        JOIN   inspection_records ir
          ON   ir.inspection_id = sv.inspection_id
        WHERE  sv.fine_status = 'UNPAID'
          AND  sv.remediation_deadline < TRUNC(cp_cutoff)
          AND  sv.fine_amount > 0
        FOR UPDATE OF sv.fine_amount;

    TYPE t_id_tab     IS TABLE OF structural_violations.violation_id%TYPE;
    TYPE t_fine_tab   IS TABLE OF structural_violations.fine_amount%TYPE;
    TYPE t_permit_tab IS TABLE OF permit_applications.permit_number%TYPE;

    l_viol_ids   t_id_tab;
    l_old_fines  t_fine_tab;
    l_new_fines  t_fine_tab := t_fine_tab();
    l_added_amts t_fine_tab := t_fine_tab();
    l_permits    t_permit_tab;

    v_eff_cutoff DATE;

    e_invalid_pct EXCEPTION;
    e_bulk_dml    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_pct, -20030);
    PRAGMA EXCEPTION_INIT(e_bulk_dml,    -24381);
BEGIN
    p_rows_updated := 0;
    p_running_total_added := NVL(p_running_total_added, 0);

    SAVEPOINT sp_before_batch_fines;

    IF p_penalty_pct IS NULL OR p_penalty_pct <= 0 OR p_penalty_pct > 1 THEN
        RAISE e_invalid_pct;
    END IF;

    v_eff_cutoff := TRUNC(NVL(p_cutoff_date, SYSDATE));

    OPEN c_overdue_violations(v_eff_cutoff);
    LOOP
        FETCH c_overdue_violations
        BULK COLLECT INTO l_viol_ids, l_old_fines, l_permits
        LIMIT c_batch_size;

        EXIT WHEN l_viol_ids.COUNT = 0;

        l_new_fines.DELETE;
        l_added_amts.DELETE;
        l_new_fines.EXTEND(l_viol_ids.COUNT);
        l_added_amts.EXTEND(l_viol_ids.COUNT);

        FOR i IN 1 .. l_viol_ids.COUNT LOOP
            l_added_amts(i) := ROUND(l_old_fines(i) * p_penalty_pct, 2);
            l_new_fines(i)  := l_old_fines(i) + l_added_amts(i);
            p_running_total_added := p_running_total_added + l_added_amts(i);
        END LOOP;

        -- Bulk update fines in a single context switch per 100-row chunk
        FORALL i IN 1 .. l_viol_ids.COUNT SAVE EXCEPTIONS
            UPDATE structural_violations sv
            SET    sv.fine_amount = l_new_fines(i)
            WHERE  sv.violation_id = l_viol_ids(i);

        -- Bulk insert audit ledger records matching each adjusted fine
        FORALL i IN 1 .. l_viol_ids.COUNT SAVE EXCEPTIONS
            INSERT INTO audit_log_events (
                entity_name, action_type, record_ref, old_value, new_value
            ) VALUES (
                'STRUCTURAL_VIOLATIONS',
                'UPDATE',
                'VIOL-' || TO_CHAR(l_viol_ids(i)) || ' (' || l_permits(i) || ')',
                'FINE=' || TO_CHAR(l_old_fines(i)),
                'FINE=' || TO_CHAR(l_new_fines(i)) || ' (+LATE_PENALTY ' || TO_CHAR(p_penalty_pct * 100) || '%)'
            );

        p_rows_updated := p_rows_updated + l_viol_ids.COUNT;
    END LOOP;
    CLOSE c_overdue_violations;
EXCEPTION
    WHEN e_invalid_pct THEN
        IF c_overdue_violations%ISOPEN THEN
            CLOSE c_overdue_violations;
        END IF;
        ROLLBACK TO sp_before_batch_fines;
        RAISE_APPLICATION_ERROR(-20030,
            'Late fine assessment rejected: p_penalty_pct must be > 0 and <= 1.0 (e.g. 0.10 for 10%).');
    WHEN e_bulk_dml THEN
        IF c_overdue_violations%ISOPEN THEN
            CLOSE c_overdue_violations;
        END IF;
        ROLLBACK TO sp_before_batch_fines;
        RAISE_APPLICATION_ERROR(-20031,
            'Bulk fine update encountered ' || TO_CHAR(SQL%BULK_EXCEPTIONS.COUNT) || ' row error(s); batch rolled back.');
    WHEN OTHERS THEN
        IF c_overdue_violations%ISOPEN THEN
            CLOSE c_overdue_violations;
        END IF;
        ROLLBACK TO sp_before_batch_fines;
        RAISE_APPLICATION_ERROR(-20092,
            'Unexpected error in sp_batch_assess_late_fines: ' || SQLERRM);
END sp_batch_assess_late_fines;
/

SHOW ERRORS PROCEDURE sp_batch_assess_late_fines
