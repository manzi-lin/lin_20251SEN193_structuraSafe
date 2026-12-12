-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/ddl/04_views.sql
-- Purpose      : Task 6 - Create reporting, summary (GROUP BY), and protected
--                views (WITH READ ONLY & WITH CHECK OPTION) and verify outputs.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET LINESIZE 180
SET PAGESIZE 80

-- -----------------------------------------------------------------------------
-- 1. REPORTING VIEW: Full Multi-Table Permit & Parcel Compliance Overview
-- Purpose: Joins permit headers, categories, linked parcel addresses, zones,
--          contractors, and occupancy certificates into one readable view.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_permit_compliance_report AS
SELECT pa.permit_number,
       pt.permit_type_definition,
       pa.current_status,
       pa.filed_date,
       pa.issued_date,
       pa.estimated_cost,
       pa.assessed_permit_fee,
       pa.fee_status,
       bp.block,
       bp.lot,
       bp.street_number || NVL(bp.street_number_suffix, '') || ' ' || bp.street_name ||
           CASE WHEN bp.street_suffix IS NOT NULL THEN ' ' || bp.street_suffix ELSE '' END AS site_address,
       nz.supervisor_district,
       nz.neighborhood_name,
       nz.zipcode,
       ce.license_no      AS contractor_license,
       ce.specialization  AS contractor_specialization,
       oc.certificate_number
FROM   permit_applications pa
JOIN   permit_types pt
    ON pt.permit_type_id = pa.permit_type_id
LEFT JOIN permit_property_links ppl
    ON ppl.permit_number = pa.permit_number
LEFT JOIN building_properties bp
    ON bp.property_id = ppl.property_id
LEFT JOIN neighborhood_zones nz
    ON nz.zone_id = bp.zone_id
LEFT JOIN contractors_engineers ce
    ON ce.contractor_id = pa.contractor_id
LEFT JOIN occupancy_certificates oc
    ON oc.permit_number = pa.permit_number;

-- -----------------------------------------------------------------------------
-- 2. SUMMARY VIEW: Aggregated Municipal Compliance & Inspection Metrics by Zone
-- Purpose: Uses GROUP BY across districts/neighborhoods to summarize permit
--          counts, valuation totals, inspection failures, and open fines.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_neighborhood_safety_summary AS
SELECT NVL(TO_CHAR(nz.supervisor_district), 'UNASSIGNED') AS supervisor_district,
       NVL(nz.neighborhood_name, 'UNMAPPED')              AS neighborhood_name,
       COUNT(DISTINCT pa.permit_number)                   AS total_permits,
       SUM(NVL(pa.estimated_cost, 0))                     AS total_estimated_cost,
       COUNT(DISTINCT CASE WHEN pa.current_status = 'STOP_WORK_ORDER' THEN pa.permit_number END) AS stop_work_permits,
       COUNT(DISTINCT CASE WHEN ir.result_status = 'FAILED' THEN ir.inspection_id END)           AS failed_inspections,
       SUM(NVL(sv.fine_amount, 0))                        AS total_violation_fines
FROM   building_properties bp
LEFT JOIN neighborhood_zones nz
    ON nz.zone_id = bp.zone_id
JOIN   permit_property_links ppl
    ON ppl.property_id = bp.property_id
JOIN   permit_applications pa
    ON pa.permit_number = ppl.permit_number
LEFT JOIN inspection_records ir
    ON ir.permit_number = pa.permit_number
LEFT JOIN structural_violations sv
    ON sv.inspection_id = ir.inspection_id
GROUP BY NVL(TO_CHAR(nz.supervisor_district), 'UNASSIGNED'),
         NVL(nz.neighborhood_name, 'UNMAPPED');

-- -----------------------------------------------------------------------------
-- 3. PROTECTED VIEW #1 (WITH READ ONLY): Critical Stop-Work & Unpaid Defects
-- Protection Chosen: WITH READ ONLY
-- Why: Executive dashboards and field enforcement portals inspect stopped sites
--      and open defects through this view; WITH READ ONLY guarantees no client
--      can bypass audit triggers by issuing INSERT/UPDATE/DELETE via the view.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_active_stop_work_orders AS
SELECT pa.permit_number,
       pa.current_status,
       pa.structural_notification,
       ir.inspection_id,
       it.type_name       AS failed_milestone,
       sv.violation_id,
       sv.severity_level,
       sv.remediation_deadline,
       sv.fine_amount,
       sv.fine_status
FROM   permit_applications pa
JOIN   inspection_records ir
    ON ir.permit_number = pa.permit_number
JOIN   inspection_types it
    ON it.inspection_type_id = ir.inspection_type_id
JOIN   structural_violations sv
    ON sv.inspection_id = ir.inspection_id
WHERE  pa.current_status = 'STOP_WORK_ORDER'
   OR  sv.fine_status = 'UNPAID'
WITH READ ONLY;

-- -----------------------------------------------------------------------------
-- 4. PROTECTED VIEW #2 (WITH CHECK OPTION): Scheduled Inspection Dispatch Queue
-- Protection Chosen: WITH CHECK OPTION
-- Why: Allows clerks to schedule/update upcoming inspections while blocking any
--      DML through this queue view that sets result_status outside 'SCHEDULED'.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_scheduled_inspections AS
SELECT inspection_id,
       permit_number,
       inspection_type_id,
       inspector_code,
       scheduled_date,
       result_status,
       audit_notes
FROM   inspection_records
WHERE  result_status = 'SCHEDULED'
WITH CHECK OPTION CONSTRAINT ck_vw_sched_status;

-- -----------------------------------------------------------------------------
-- 5. VERIFY VIEWS EXIST IN DATA DICTIONARY
-- -----------------------------------------------------------------------------
COLUMN view_name FORMAT A32
COLUMN text_length FORMAT 99999
SELECT view_name, read_only, text_length
FROM   user_views
ORDER BY view_name;
