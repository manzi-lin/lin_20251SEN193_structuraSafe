-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/dml/07_load_tables.sql
-- Purpose      : Task 9 - Populate all 12 normalized 3NF tables in strict parent-
--                before-child order from STG_BUILDING_PERMITS_CLEAN (plus
--                realistic compliance records so main tables hold 300-2,500+ rows).
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET LINESIZE 160
SET PAGESIZE 80

-- Make script safely re-runnable: clear child-to-parent tables and temp cohort table
BEGIN
    DELETE FROM audit_log_events;
    DELETE FROM occupancy_certificates;
    DELETE FROM structural_violations;
    DELETE FROM inspection_records;
    DELETE FROM permit_property_links;
    DELETE FROM permit_applications;
    DELETE FROM building_properties;
    DELETE FROM inspection_types;
    DELETE FROM contractors_engineers;
    DELETE FROM neighborhood_zones;
    DELETE FROM construction_types;
    DELETE FROM permit_types;
    COMMIT;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'TRUNCATE TABLE gtt_load_cohort';
    EXECUTE IMMEDIATE 'DROP TABLE gtt_load_cohort PURGE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- Reset sequences cleanly so surrogate FKs align deterministically
BEGIN
    FOR s IN (SELECT sequence_name FROM user_sequences WHERE sequence_name LIKE 'SEQ\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'ALTER SEQUENCE ' || s.sequence_name || ' RESTART START WITH 1';
    END LOOP;
END;
/

-- -----------------------------------------------------------------------------
-- 1. PARENT LOOKUP TABLE: PERMIT_TYPES
-- -----------------------------------------------------------------------------
INSERT INTO permit_types (permit_type_id, permit_type_definition)
SELECT permit_type_num,
       NVL(MIN(permit_type_definition) KEEP (DENSE_RANK FIRST ORDER BY LENGTH(permit_type_definition)),
           'permit type ' || permit_type_num)
FROM   stg_building_permits_clean
WHERE  permit_type_num IS NOT NULL
GROUP BY permit_type_num;

-- -----------------------------------------------------------------------------
-- 2. PARENT LOOKUP TABLE: CONSTRUCTION_TYPES
-- -----------------------------------------------------------------------------
INSERT INTO construction_types (construction_type_id, type_description)
SELECT ctype_id, NVL(MIN(ctype_desc), 'construction type ' || ctype_id)
FROM (
    SELECT ex_constr_type_num AS ctype_id, ex_constr_type_desc AS ctype_desc
    FROM   stg_building_permits_clean
    WHERE  ex_constr_type_num IS NOT NULL
    UNION ALL
    SELECT pr_constr_type_num AS ctype_id, pr_constr_type_desc AS ctype_desc
    FROM   stg_building_permits_clean
    WHERE  pr_constr_type_num IS NOT NULL
)
GROUP BY ctype_id;

-- -----------------------------------------------------------------------------
-- 3. PARENT LOOKUP TABLE: NEIGHBORHOOD_ZONES
-- -----------------------------------------------------------------------------
INSERT INTO neighborhood_zones (supervisor_district, neighborhood_name, zipcode)
SELECT DISTINCT sup_district_num, neighborhood_name, zipcode
FROM   stg_building_permits_clean
WHERE  sup_district_num IS NOT NULL
   OR  neighborhood_name IS NOT NULL
   OR  zipcode IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 4. PARENT ENTITY: CONTRACTORS_ENGINEERS (150 accredited professionals)
-- -----------------------------------------------------------------------------
BEGIN
    FOR i IN 1..150 LOOP
        INSERT INTO contractors_engineers (
            license_no, engineer_code, specialization, license_expiry, account_status
        ) VALUES (
            'SF-ENG-' || LPAD(10000 + i, 5, '0'),
            'ENG-' || LPAD(i, 4, '0'),
            CASE MOD(i, 5)
                WHEN 0 THEN 'Structural'
                WHEN 1 THEN 'Civil'
                WHEN 2 THEN 'Fire Safety'
                WHEN 3 THEN 'MEP Systems'
                ELSE 'General Building'
            END,
            CASE WHEN MOD(i, 15) = 0 THEN DATE '2025-12-31' ELSE DATE '2028-12-31' END,
            CASE
                WHEN MOD(i, 15) = 0 THEN 'EXPIRED'
                WHEN MOD(i, 23) = 0 THEN 'SUSPENDED'
                ELSE 'ACTIVE'
            END
        );
    END LOOP;
END;
/

-- -----------------------------------------------------------------------------
-- 5. PARENT ENTITY: INSPECTION_TYPES (4 Sequential Milestones)
-- -----------------------------------------------------------------------------
INSERT INTO inspection_types (type_name, phase_sequence_order, mandatory_flag, description)
VALUES ('Excavation & Foundation', 1, 'Y',
        'Verifies soil bearing, footings, foundation rebar placement, and setback compliance.');

INSERT INTO inspection_types (type_name, phase_sequence_order, mandatory_flag, description)
VALUES ('Structural Concrete & Framing', 2, 'Y',
        'Audits structural steel/concrete columns, load-bearing framing, seismic bracing, and slab strength.');

INSERT INTO inspection_types (type_name, phase_sequence_order, mandatory_flag, description)
VALUES ('MEP & Fire Protection', 3, 'Y',
        'Inspects mechanical, electrical, plumbing rough-ins, fire suppression sprinklers, and egress doors.');

INSERT INTO inspection_types (type_name, phase_sequence_order, mandatory_flag, description)
VALUES ('Final Occupancy Audit', 4, 'Y',
        'Final holistic life-safety sign-off confirming all prior milestones passed with zero open violations.');

-- -----------------------------------------------------------------------------
-- 6. SELECT COHORT OF 2,500+ CLEAN REAL PERMITS (Recent 2017-2018 + Phase II examples)
-- -----------------------------------------------------------------------------
CREATE GLOBAL TEMPORARY TABLE gtt_load_cohort ON COMMIT PRESERVE ROWS AS
SELECT * FROM (
    SELECT c.*,
           ROW_NUMBER() OVER (ORDER BY
               CASE WHEN c.permit_number IN ('201505065519', '201605278609', '201611072166', 'M893328') THEN 0 ELSE 1 END,
               c.permit_creation_dt DESC,
               c.record_id_num DESC
           ) AS cohort_rn
    FROM stg_building_permits_clean c
)
WHERE cohort_rn <= 2550;

-- -----------------------------------------------------------------------------
-- 7. ENTITY: BUILDING_PROPERTIES (Deduplicated Physical Parcels from Cohort)
-- -----------------------------------------------------------------------------
INSERT INTO building_properties (
    block, lot, street_number, street_number_suffix, street_name, street_suffix,
    unit, unit_suffix, latitude, longitude, existing_use, proposed_use,
    existing_stories, proposed_stories, existing_units, proposed_units,
    existing_constr_type_id, proposed_constr_type_id, zone_id
)
SELECT src.block,
       src.lot,
       src.street_number_num,
       src.street_number_suffix,
       src.street_name,
       src.street_suffix,
       src.unit,
       src.unit_suffix,
       src.latitude_num,
       src.longitude_num,
       src.existing_use,
       src.proposed_use,
       src.ex_stories_num,
       src.pr_stories_num,
       src.ex_units_num,
       src.pr_units_num,
       src.ex_constr_type_num,
       src.pr_constr_type_num,
       (SELECT nz.zone_id
        FROM   neighborhood_zones nz
        WHERE  NVL(nz.supervisor_district, -1) = NVL(src.sup_district_num, -1)
          AND  NVL(nz.neighborhood_name, '~')  = NVL(src.neighborhood_name, '~')
          AND  NVL(nz.zipcode, '~')            = NVL(src.zipcode, '~')
          AND  ROWNUM = 1)
FROM (
    SELECT g.*,
           ROW_NUMBER() OVER (
               PARTITION BY g.block, g.lot, g.street_number_num,
                            g.street_number_suffix, g.street_name, g.unit, g.unit_suffix
               ORDER BY g.record_id_num DESC
           ) AS addr_rn
    FROM gtt_load_cohort g
) src
WHERE src.addr_rn = 1;

-- -----------------------------------------------------------------------------
-- 8. MASTER ENTITY: PERMIT_APPLICATIONS (Distinct Permit Numbers from Cohort)
-- -----------------------------------------------------------------------------
INSERT INTO permit_applications (
    permit_number, permit_type_id, contractor_id, description,
    permit_creation_date, filed_date, issued_date, completed_date,
    first_constr_doc_date, permit_expiration_date,
    current_status, current_status_date,
    estimated_cost, revised_cost, plansets,
    structural_notification, voluntary_soft_story_retrofit, fire_only_permit,
    tidf_compliance, site_permit, assessed_permit_fee, fee_status
)
SELECT src.permit_number,
       src.permit_type_num,
       MOD(ABS(ORA_HASH(src.permit_number)), 150) + 1,
       src.description,
       src.permit_creation_dt,
       src.filed_dt,
       src.issued_dt,
       src.completed_dt,
       src.first_constr_doc_dt,
       src.permit_expiration_dt,
       src.current_status,
       src.current_status_dt,
       src.estimated_cost_num,
       src.revised_cost_num,
       src.plansets_num,
       src.structural_notification,
       src.voluntary_soft_story_retrofit,
       src.fire_only_permit,
       src.tidf_compliance,
       src.site_permit,
       ROUND(GREATEST(NVL(src.estimated_cost_num, 5000) * 0.015, 150), 2),
       CASE
           WHEN src.current_status IN ('COMPLETE', 'ISSUED') THEN 'PAID'
           WHEN src.current_status IN ('WITHDRAWN', 'CANCELLED') THEN 'WAIVED'
           ELSE 'UNPAID'
       END
FROM (
    SELECT g.*,
           ROW_NUMBER() OVER (PARTITION BY g.permit_number ORDER BY g.record_id_num DESC) AS perm_rn
    FROM gtt_load_cohort g
) src
WHERE src.perm_rn = 1;

-- -----------------------------------------------------------------------------
-- 9. JUNCTION ENTITY: PERMIT_PROPERTY_LINKS
-- -----------------------------------------------------------------------------
INSERT INTO permit_property_links (record_id, permit_number, property_id)
SELECT MIN(g.record_id_num),
       g.permit_number,
       bp.property_id
FROM   gtt_load_cohort g
JOIN   building_properties bp
  ON   bp.block                        = g.block
 AND   bp.lot                          = g.lot
 AND   bp.street_number                = g.street_number_num
 AND   NVL(bp.street_number_suffix,'~') = NVL(g.street_number_suffix,'~')
 AND   bp.street_name                  = g.street_name
 AND   NVL(bp.unit,'~')                = NVL(g.unit,'~')
 AND   NVL(bp.unit_suffix,'~')         = NVL(g.unit_suffix,'~')
GROUP BY g.permit_number, bp.property_id;

-- -----------------------------------------------------------------------------
-- 10. EVENT / COMPLIANCE TABLES: INSPECTION_RECORDS, STRUCTURAL_VIOLATIONS,
--     OCCUPANCY_CERTIFICATES, AND AUDIT_LOG_EVENTS
-- -----------------------------------------------------------------------------
DECLARE
    v_insp_id   NUMBER;
    v_seq       NUMBER := 0;
    v_cert_seq  NUMBER := 0;
BEGIN
    -- Populate sequential inspection milestones across COMPLETE & ISSUED cohort permits
    FOR p IN (
        SELECT permit_number, current_status, permit_creation_date,
               NVL(issued_date, permit_creation_date + 7) AS base_dt
        FROM   permit_applications
        WHERE  current_status IN ('COMPLETE', 'ISSUED')
        ORDER BY permit_creation_date DESC
    ) LOOP
        v_seq := v_seq + 1;

        IF p.current_status = 'COMPLETE' THEN
            -- Log all 4 passed milestones sequentially
            FOR m IN 1..4 LOOP
                INSERT INTO inspection_records (
                    permit_number, inspection_type_id, inspector_code,
                    scheduled_date, inspection_date, result_status, audit_notes
                ) VALUES (
                    p.permit_number,
                    m,
                    'INSP-' || LPAD(MOD(v_seq + m, 25) + 1, 3, '0'),
                    p.base_dt + (m * 10),
                    p.base_dt + (m * 10) + 1,
                    'PASSED',
                    'Phase ' || m || ' verified compliant with structural safety standards.'
                );
            END LOOP;

            -- Issue Occupancy Certificate for completed compliant permits (~400+)
            v_cert_seq := v_cert_seq + 1;
            INSERT INTO occupancy_certificates (
                permit_number, certificate_number, issue_date, approved_by_code
            ) VALUES (
                p.permit_number,
                'CERT-' || TO_CHAR(p.base_dt, 'YYYY') || '-' || LPAD(v_cert_seq, 5, '0'),
                p.base_dt + 45,
                'CHIEF-ENG-' || LPAD(MOD(v_cert_seq, 5) + 1, 2, '0')
            );
        ELSE
            -- Active ISSUED permit: Phase 1 PASSED, Phase 2 either FAILED (with violation) or SCHEDULED
            INSERT INTO inspection_records (
                permit_number, inspection_type_id, inspector_code,
                scheduled_date, inspection_date, result_status, audit_notes
            ) VALUES (
                p.permit_number, 1, 'INSP-' || LPAD(MOD(v_seq, 25) + 1, 3, '0'),
                p.base_dt + 7, p.base_dt + 8, 'PASSED',
                'Excavation and foundation inspection approved.'
            );

            IF MOD(v_seq, 2) = 0 THEN
                INSERT INTO inspection_records (
                    permit_number, inspection_type_id, inspector_code,
                    scheduled_date, inspection_date, result_status, audit_notes
                ) VALUES (
                    p.permit_number, 2, 'INSP-' || LPAD(MOD(v_seq + 1, 25) + 1, 3, '0'),
                    p.base_dt + 20, p.base_dt + 21, 'FAILED',
                    'Structural defect noted during framing/concrete load check.'
                ) RETURNING inspection_id INTO v_insp_id;

                INSERT INTO structural_violations (
                    inspection_id, severity_level, violation_description,
                    remediation_deadline, fine_amount, fine_status
                ) VALUES (
                    v_insp_id,
                    CASE WHEN MOD(v_seq, 6) = 0 THEN 'CRITICAL_STOP_WORK'
                         WHEN MOD(v_seq, 4) = 0 THEN 'HIGH'
                         ELSE 'MEDIUM' END,
                    'Non-compliant structural load bracing / rebar spacing tolerance deviation.',
                    p.base_dt + 35,
                    CASE WHEN MOD(v_seq, 6) = 0 THEN 5000 ELSE 1500 END,
                    CASE WHEN MOD(v_seq, 8) = 0 THEN 'PAID' ELSE 'UNPAID' END
                );

                IF MOD(v_seq, 6) = 0 THEN
                    UPDATE permit_applications
                    SET    current_status = 'STOP_WORK_ORDER',
                           current_status_date = p.base_dt + 21
                    WHERE  permit_number = p.permit_number;

                    INSERT INTO audit_log_events (
                        entity_name, action_type, record_ref, old_value, new_value
                    ) VALUES (
                        'PERMIT_APPLICATIONS', 'UPDATE', p.permit_number,
                        'ISSUED', 'STOP_WORK_ORDER (Critical Structural Violation)'
                    );
                END IF;
            ELSE
                INSERT INTO inspection_records (
                    permit_number, inspection_type_id, inspector_code,
                    scheduled_date, inspection_date, result_status, audit_notes
                ) VALUES (
                    p.permit_number, 2, 'INSP-' || LPAD(MOD(v_seq + 2, 25) + 1, 3, '0'),
                    p.base_dt + 25, NULL, 'SCHEDULED',
                    'Upcoming structural concrete and framing audit.'
                );
            END IF;
        END IF;
    END LOOP;

    -- Log bulk ETL load event
    INSERT INTO audit_log_events (entity_name, action_type, record_ref, old_value, new_value)
    VALUES ('SYSTEM_ETL', 'INSERT', 'PHASE_IV_LOAD', NULL,
            'Completed initial Phase IV load from STG_BUILDING_PERMITS_CLEAN.');

    COMMIT;
END;
/

-- Clean up session temp cohort table (truncate first to release GTT lock)
TRUNCATE TABLE gtt_load_cohort;
DROP TABLE gtt_load_cohort PURGE;

-- Summary counts across all 12 tables
SELECT 'PERMIT_TYPES'           AS table_name, COUNT(*) AS row_count FROM permit_types UNION ALL
SELECT 'CONSTRUCTION_TYPES',     COUNT(*) FROM construction_types UNION ALL
SELECT 'NEIGHBORHOOD_ZONES',     COUNT(*) FROM neighborhood_zones UNION ALL
SELECT 'CONTRACTORS_ENGINEERS',  COUNT(*) FROM contractors_engineers UNION ALL
SELECT 'BUILDING_PROPERTIES',    COUNT(*) FROM building_properties UNION ALL
SELECT 'PERMIT_APPLICATIONS',    COUNT(*) FROM permit_applications UNION ALL
SELECT 'PERMIT_PROPERTY_LINKS',  COUNT(*) FROM permit_property_links UNION ALL
SELECT 'INSPECTION_TYPES',       COUNT(*) FROM inspection_types UNION ALL
SELECT 'INSPECTION_RECORDS',     COUNT(*) FROM inspection_records UNION ALL
SELECT 'STRUCTURAL_VIOLATIONS',  COUNT(*) FROM structural_violations UNION ALL
SELECT 'OCCUPANCY_CERTIFICATES', COUNT(*) FROM occupancy_certificates UNION ALL
SELECT 'AUDIT_LOG_EVENTS',       COUNT(*) FROM audit_log_events;
