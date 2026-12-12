-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/analytics/02_lag_lead_inspection_turnaround.sql
-- Purpose      : Window Analysis 2 (LAG, LEAD) - Tracks consecutive milestone
--                progression per permit, measuring elapsed turnaround days since
--                the prior inspection and previewing the next scheduled milestone.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

-- Business Question:
--   How many calendar days elapse between consecutive structural inspection
--   milestones (Foundation -> Framing -> MEP -> Final) on each building permit,
--   and which milestone comes next?
-- Business Decision:
--   Identify long turnaround gaps between structural milestones so field staff
--   can optimize inspector dispatch and clear scheduling bottlenecks.

SET LINESIZE 180
SET PAGESIZE 60

COLUMN permit_number     FORMAT A16
COLUMN current_milestone FORMAT A30
COLUMN next_milestone    FORMAT A30
COLUMN result_status     FORMAT A14

WITH milestone_timeline AS (
    SELECT ir.permit_number,
           it.phase_sequence_order,
           it.type_name AS current_milestone,
           ir.result_status,
           COALESCE(ir.inspection_date, ir.scheduled_date) AS milestone_dt,
           LAG(COALESCE(ir.inspection_date, ir.scheduled_date)) OVER (
               PARTITION BY ir.permit_number
               ORDER BY it.phase_sequence_order, ir.scheduled_date, ir.inspection_id
           ) AS prev_milestone_dt,
           LEAD(it.type_name) OVER (
               PARTITION BY ir.permit_number
               ORDER BY it.phase_sequence_order, ir.scheduled_date, ir.inspection_id
           ) AS next_milestone
    FROM   inspection_records ir
    JOIN   inspection_types it
      ON   it.inspection_type_id = ir.inspection_type_id
)
SELECT mt.permit_number,
       mt.phase_sequence_order AS seq,
       mt.current_milestone,
       mt.result_status,
       TO_CHAR(mt.milestone_dt, 'YYYY-MM-DD')      AS milestone_date,
       TO_CHAR(mt.prev_milestone_dt, 'YYYY-MM-DD') AS prev_date,
       NVL(TRUNC(mt.milestone_dt - mt.prev_milestone_dt), 0) AS days_since_prev_phase,
       NVL(mt.next_milestone, 'FINAL_STAGE_REACHED') AS next_milestone
FROM   milestone_timeline mt
WHERE  mt.permit_number IN (
    SELECT ir2.permit_number
    FROM   inspection_records ir2
    GROUP BY ir2.permit_number
    HAVING COUNT(*) >= 3
)
ORDER BY mt.permit_number, mt.phase_sequence_order, mt.milestone_dt
FETCH FIRST 24 ROWS ONLY;
