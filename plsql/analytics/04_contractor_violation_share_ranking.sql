-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/analytics/04_contractor_violation_share_ranking.sql
-- Purpose      : Window Analysis 4 (ROW_NUMBER Partitioned Top-N + SUM() OVER
--                Percentage Share) - Ranks top-3 non-compliant contractors inside
--                each engineering specialization and calculates fine shares.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

-- Business Question:
--   Within each engineering specialization, which top 3 contractors account for
--   the highest number of violations and largest share of citywide penalties?
-- Business Decision:
--   Schedule targeted accreditation audits or provisional suspensions for top
--   offenders before license renewal cycles.

SET LINESIZE 180
SET PAGESIZE 60

COLUMN specialization FORMAT A18
COLUMN engineer_code  FORMAT A12
COLUMN license_no     FORMAT A14
COLUMN account_status FORMAT A11

WITH contractor_risk AS (
    SELECT ce.contractor_id,
           ce.engineer_code,
           ce.license_no,
           ce.specialization,
           ce.account_status,
           COUNT(DISTINCT pa.permit_number)  AS total_permits,
           COUNT(DISTINCT sv.violation_id)   AS total_violations,
           NVL(SUM(sv.fine_amount), 0)       AS total_fines
    FROM   contractors_engineers ce
    JOIN   permit_applications pa
      ON   pa.contractor_id = ce.contractor_id
    LEFT JOIN inspection_records ir
      ON   ir.permit_number = pa.permit_number
    LEFT JOIN structural_violations sv
      ON   sv.inspection_id = ir.inspection_id
    GROUP BY ce.contractor_id, ce.engineer_code, ce.license_no,
             ce.specialization, ce.account_status
    HAVING COUNT(DISTINCT sv.violation_id) > 0
),
ranked_risk AS (
    SELECT cr.*,
           ROW_NUMBER() OVER (
               PARTITION BY cr.specialization
               ORDER BY cr.total_fines DESC, cr.total_violations DESC, cr.contractor_id
           ) AS spec_rank,
           ROUND(cr.total_fines * 100 / NULLIF(SUM(cr.total_fines) OVER (
               PARTITION BY cr.specialization
           ), 0), 2) AS pct_of_spec_fines,
           ROUND(cr.total_fines * 100 / NULLIF(SUM(cr.total_fines) OVER (), 0), 2) AS pct_of_city_fines
    FROM   contractor_risk cr
)
SELECT rr.specialization,
       rr.spec_rank,
       rr.engineer_code,
       rr.license_no,
       rr.account_status,
       rr.total_permits,
       rr.total_violations,
       rr.total_fines,
       rr.pct_of_spec_fines,
       rr.pct_of_city_fines
FROM   ranked_risk rr
WHERE  rr.spec_rank <= 3
ORDER BY rr.specialization, rr.spec_rank;
