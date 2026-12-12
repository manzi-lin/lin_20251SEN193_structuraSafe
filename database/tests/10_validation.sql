-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/tests/10_validation.sql
-- Purpose      : Task 10 - Compare staging vs. target row counts, verify ZERO
--                orphan foreign keys across all 11 relationships, and verify
--                all constraints remain ENABLED and VALIDATED after loading.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 100

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS validated_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- -----------------------------------------------------------------------------
-- 1. STAGING VS. CLEAN VS. TARGET 3NF ROW COUNT COMPARISON
-- -----------------------------------------------------------------------------
SELECT 'STG_BUILDING_PERMITS (Raw CSV)'    AS stage_or_table, COUNT(*) AS row_count FROM stg_building_permits UNION ALL
SELECT 'STG_BUILDING_PERMITS_CLEAN',       COUNT(*) FROM stg_building_permits_clean UNION ALL
SELECT '1. PERMIT_TYPES (Lookup)',         COUNT(*) FROM permit_types UNION ALL
SELECT '2. CONSTRUCTION_TYPES (Lookup)',   COUNT(*) FROM construction_types UNION ALL
SELECT '3. NEIGHBORHOOD_ZONES (Lookup)',   COUNT(*) FROM neighborhood_zones UNION ALL
SELECT '4. CONTRACTORS_ENGINEERS',         COUNT(*) FROM contractors_engineers UNION ALL
SELECT '5. BUILDING_PROPERTIES',           COUNT(*) FROM building_properties UNION ALL
SELECT '6. PERMIT_APPLICATIONS',           COUNT(*) FROM permit_applications UNION ALL
SELECT '7. PERMIT_PROPERTY_LINKS',         COUNT(*) FROM permit_property_links UNION ALL
SELECT '8. INSPECTION_TYPES (Lookup)',     COUNT(*) FROM inspection_types UNION ALL
SELECT '9. INSPECTION_RECORDS',            COUNT(*) FROM inspection_records UNION ALL
SELECT '10. STRUCTURAL_VIOLATIONS',        COUNT(*) FROM structural_violations UNION ALL
SELECT '11. OCCUPANCY_CERTIFICATES',       COUNT(*) FROM occupancy_certificates UNION ALL
SELECT '12. AUDIT_LOG_EVENTS',             COUNT(*) FROM audit_log_events;

-- -----------------------------------------------------------------------------
-- 2. ORPHAN FOREIGN KEY CHECK ACROSS ALL 11 CHILD-TO-PARENT LINKS (Expect 0)
-- -----------------------------------------------------------------------------
SELECT 'fk_papp_ptype'      AS fk_check, COUNT(*) AS orphan_rows FROM permit_applications pa    WHERE NOT EXISTS (SELECT 1 FROM permit_types pt          WHERE pt.permit_type_id       = pa.permit_type_id) UNION ALL
SELECT 'fk_papp_contr',                  COUNT(*)                FROM permit_applications pa    WHERE pa.contractor_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM contractors_engineers ce WHERE ce.contractor_id = pa.contractor_id) UNION ALL
SELECT 'fk_bprop_ex_constr',             COUNT(*)                FROM building_properties bp    WHERE bp.existing_constr_type_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM construction_types ct WHERE ct.construction_type_id = bp.existing_constr_type_id) UNION ALL
SELECT 'fk_bprop_pr_constr',             COUNT(*)                FROM building_properties bp    WHERE bp.proposed_constr_type_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM construction_types ct WHERE ct.construction_type_id = bp.proposed_constr_type_id) UNION ALL
SELECT 'fk_bprop_zone',                  COUNT(*)                FROM building_properties bp    WHERE bp.zone_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM neighborhood_zones nz WHERE nz.zone_id = bp.zone_id) UNION ALL
SELECT 'fk_pplink_permit',               COUNT(*)                FROM permit_property_links ppl WHERE NOT EXISTS (SELECT 1 FROM permit_applications pa   WHERE pa.permit_number        = ppl.permit_number) UNION ALL
SELECT 'fk_pplink_prop',                 COUNT(*)                FROM permit_property_links ppl WHERE NOT EXISTS (SELECT 1 FROM building_properties bp   WHERE bp.property_id          = ppl.property_id) UNION ALL
SELECT 'fk_irec_permit',                 COUNT(*)                FROM inspection_records ir     WHERE NOT EXISTS (SELECT 1 FROM permit_applications pa   WHERE pa.permit_number        = ir.permit_number) UNION ALL
SELECT 'fk_irec_itype',                  COUNT(*)                FROM inspection_records ir     WHERE NOT EXISTS (SELECT 1 FROM inspection_types it      WHERE it.inspection_type_id   = ir.inspection_type_id) UNION ALL
SELECT 'fk_viol_irec',                   COUNT(*)                FROM structural_violations sv  WHERE NOT EXISTS (SELECT 1 FROM inspection_records ir    WHERE ir.inspection_id        = sv.inspection_id) UNION ALL
SELECT 'fk_ocert_permit',                COUNT(*)                FROM occupancy_certificates oc WHERE NOT EXISTS (SELECT 1 FROM permit_applications pa   WHERE pa.permit_number        = oc.permit_number);

-- -----------------------------------------------------------------------------
-- 3. CONSTRAINT STATUS SUMMARY (Must be 100% ENABLED and VALIDATED)
-- -----------------------------------------------------------------------------
SELECT constraint_type,
       status,
       validated,
       COUNT(*) AS total_constraints
FROM   user_constraints
GROUP BY constraint_type, status, validated
ORDER BY constraint_type;
