-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/analytics/01_rank_high_risk_neighborhoods.sql
-- Purpose      : Window Analysis 1 (RANK, DENSE_RANK, NTILE) - Ranks municipal
--                neighborhoods by stop-work incidence and structural fines both
--                citywide and within each Supervisor District.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

-- Business Question:
--   Which San Francisco neighborhoods rank highest in structural safety fines
--   and STOP_WORK_ORDER incidents within each Supervisor District and citywide?
-- Business Decision:
--   Deploy proactive surprise field inspections to Risk Quartile 1 neighborhoods
--   ranked #1-#3 inside their respective Supervisor Districts.

SET LINESIZE 180
SET PAGESIZE 60

COLUMN neighborhood_name FORMAT A34
COLUMN risk_tier         FORMAT A16

WITH zone_metrics AS (
    SELECT nz.supervisor_district,
           NVL(nz.neighborhood_name, 'UNSPECIFIED') AS neighborhood_name,
           COUNT(DISTINCT pa.permit_number)         AS total_permits,
           COUNT(DISTINCT CASE WHEN pa.current_status = 'STOP_WORK_ORDER'
                               THEN pa.permit_number END) AS stop_work_cnt,
           COUNT(DISTINCT sv.violation_id)          AS violation_cnt,
           NVL(SUM(sv.fine_amount), 0)              AS total_fines
    FROM   neighborhood_zones nz
    JOIN   building_properties bp
      ON   bp.zone_id = nz.zone_id
    JOIN   permit_property_links ppl
      ON   ppl.property_id = bp.property_id
    JOIN   permit_applications pa
      ON   pa.permit_number = ppl.permit_number
    LEFT JOIN inspection_records ir
      ON   ir.permit_number = pa.permit_number
    LEFT JOIN structural_violations sv
      ON   sv.inspection_id = ir.inspection_id
    WHERE  nz.supervisor_district IS NOT NULL
    GROUP BY nz.supervisor_district, NVL(nz.neighborhood_name, 'UNSPECIFIED')
)
SELECT zm.supervisor_district AS district,
       zm.neighborhood_name,
       zm.total_permits,
       zm.stop_work_cnt,
       zm.violation_cnt,
       zm.total_fines,
       DENSE_RANK() OVER (
           PARTITION BY zm.supervisor_district
           ORDER BY zm.total_fines DESC, zm.stop_work_cnt DESC
       ) AS district_risk_rank,
       RANK() OVER (
           ORDER BY zm.stop_work_cnt DESC, zm.total_fines DESC
       ) AS citywide_risk_rank,
       CASE NTILE(4) OVER (ORDER BY zm.total_fines DESC, zm.stop_work_cnt DESC)
           WHEN 1 THEN 'TIER 1 (CRITICAL)'
           WHEN 2 THEN 'TIER 2 (ELEVATED)'
           WHEN 3 THEN 'TIER 3 (MODERATE)'
           ELSE        'TIER 4 (LOW)'
       END AS risk_tier
FROM   zone_metrics zm
ORDER BY zm.total_fines DESC, zm.stop_work_cnt DESC
FETCH FIRST 20 ROWS ONLY;
