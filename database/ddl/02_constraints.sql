-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/ddl/02_constraints.sql
-- Purpose      : Task 3 & Task 4 - Add named PRIMARY KEY, UNIQUE, FOREIGN KEY
--                (with ON DELETE CASCADE / SET NULL / NO ACTION), and CHECK
--                constraints, store PK/UQ indexes in STRUCTURASAFE_IDX, and
--                verify all constraints are ENABLED and VALIDATED.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET LINESIZE 180
SET PAGESIZE 120

-- -----------------------------------------------------------------------------
-- 1. PRIMARY KEY CONSTRAINTS (Backed by indexes in STRUCTURASAFE_IDX)
-- -----------------------------------------------------------------------------
ALTER TABLE permit_types
    ADD CONSTRAINT pk_permit_types
        PRIMARY KEY (permit_type_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE construction_types
    ADD CONSTRAINT pk_construction_types
        PRIMARY KEY (construction_type_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE neighborhood_zones
    ADD CONSTRAINT pk_neighborhood_zones
        PRIMARY KEY (zone_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE contractors_engineers
    ADD CONSTRAINT pk_contractors_engineers
        PRIMARY KEY (contractor_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE inspection_types
    ADD CONSTRAINT pk_inspection_types
        PRIMARY KEY (inspection_type_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE building_properties
    ADD CONSTRAINT pk_building_properties
        PRIMARY KEY (property_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE permit_applications
    ADD CONSTRAINT pk_permit_applications
        PRIMARY KEY (permit_number) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE permit_property_links
    ADD CONSTRAINT pk_permit_property_links
        PRIMARY KEY (record_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE inspection_records
    ADD CONSTRAINT pk_inspection_records
        PRIMARY KEY (inspection_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE structural_violations
    ADD CONSTRAINT pk_structural_violations
        PRIMARY KEY (violation_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE occupancy_certificates
    ADD CONSTRAINT pk_occupancy_certificates
        PRIMARY KEY (certificate_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE audit_log_events
    ADD CONSTRAINT pk_audit_log_events
        PRIMARY KEY (audit_id) USING INDEX TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 2. UNIQUE CONSTRAINTS (Backed by indexes in STRUCTURASAFE_IDX)
-- -----------------------------------------------------------------------------
ALTER TABLE permit_types
    ADD CONSTRAINT uq_permit_types_def
        UNIQUE (permit_type_definition) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE construction_types
    ADD CONSTRAINT uq_construction_types_desc
        UNIQUE (type_description) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE neighborhood_zones
    ADD CONSTRAINT uq_neighborhood_zones_combo
        UNIQUE (supervisor_district, neighborhood_name, zipcode) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE contractors_engineers
    ADD CONSTRAINT uq_contractors_license_no
        UNIQUE (license_no) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE building_properties
    ADD CONSTRAINT uq_building_prop_addr_unit
        UNIQUE (block, lot, street_number, street_number_suffix, street_name, unit, unit_suffix)
        USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE permit_property_links
    ADD CONSTRAINT uq_permit_prop_link_pair
        UNIQUE (permit_number, property_id) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE inspection_types
    ADD CONSTRAINT uq_inspection_types_name
        UNIQUE (type_name) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE inspection_types
    ADD CONSTRAINT uq_inspection_types_seq
        UNIQUE (phase_sequence_order) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE occupancy_certificates
    ADD CONSTRAINT uq_occupancy_cert_permit
        UNIQUE (permit_number) USING INDEX TABLESPACE structurasafe_idx;

ALTER TABLE occupancy_certificates
    ADD CONSTRAINT uq_occupancy_cert_number
        UNIQUE (certificate_number) USING INDEX TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 3. FOREIGN KEY CONSTRAINTS (With explicit Task 4 Referential Actions)
-- -----------------------------------------------------------------------------

-- BUILDING_PROPERTIES -> CONSTRUCTION_TYPES / NEIGHBORHOOD_ZONES (ON DELETE SET NULL)
ALTER TABLE building_properties
    ADD CONSTRAINT fk_bprop_ex_constr
        FOREIGN KEY (existing_constr_type_id)
        REFERENCES construction_types (construction_type_id)
        ON DELETE SET NULL;

ALTER TABLE building_properties
    ADD CONSTRAINT fk_bprop_pr_constr
        FOREIGN KEY (proposed_constr_type_id)
        REFERENCES construction_types (construction_type_id)
        ON DELETE SET NULL;

ALTER TABLE building_properties
    ADD CONSTRAINT fk_bprop_zone
        FOREIGN KEY (zone_id)
        REFERENCES neighborhood_zones (zone_id)
        ON DELETE SET NULL;

-- PERMIT_APPLICATIONS -> PERMIT_TYPES (NO ACTION) & CONTRACTORS (ON DELETE SET NULL)
ALTER TABLE permit_applications
    ADD CONSTRAINT fk_papp_ptype
        FOREIGN KEY (permit_type_id)
        REFERENCES permit_types (permit_type_id);

ALTER TABLE permit_applications
    ADD CONSTRAINT fk_papp_contr
        FOREIGN KEY (contractor_id)
        REFERENCES contractors_engineers (contractor_id)
        ON DELETE SET NULL;

-- PERMIT_PROPERTY_LINKS -> PERMIT_APPLICATIONS (CASCADE) & BUILDING_PROPERTIES (NO ACTION)
ALTER TABLE permit_property_links
    ADD CONSTRAINT fk_pplink_permit
        FOREIGN KEY (permit_number)
        REFERENCES permit_applications (permit_number)
        ON DELETE CASCADE;

ALTER TABLE permit_property_links
    ADD CONSTRAINT fk_pplink_prop
        FOREIGN KEY (property_id)
        REFERENCES building_properties (property_id);

-- INSPECTION_RECORDS -> PERMIT_APPLICATIONS (CASCADE) & INSPECTION_TYPES (NO ACTION)
ALTER TABLE inspection_records
    ADD CONSTRAINT fk_irec_permit
        FOREIGN KEY (permit_number)
        REFERENCES permit_applications (permit_number)
        ON DELETE CASCADE;

ALTER TABLE inspection_records
    ADD CONSTRAINT fk_irec_itype
        FOREIGN KEY (inspection_type_id)
        REFERENCES inspection_types (inspection_type_id);

-- STRUCTURAL_VIOLATIONS -> INSPECTION_RECORDS (ON DELETE CASCADE)
ALTER TABLE structural_violations
    ADD CONSTRAINT fk_viol_irec
        FOREIGN KEY (inspection_id)
        REFERENCES inspection_records (inspection_id)
        ON DELETE CASCADE;

-- OCCUPANCY_CERTIFICATES -> PERMIT_APPLICATIONS (NO ACTION)
ALTER TABLE occupancy_certificates
    ADD CONSTRAINT fk_ocert_permit
        FOREIGN KEY (permit_number)
        REFERENCES permit_applications (permit_number);

-- -----------------------------------------------------------------------------
-- 4. CHECK CONSTRAINTS (Business & Domain Rules)
-- -----------------------------------------------------------------------------
ALTER TABLE neighborhood_zones
    ADD CONSTRAINT ck_zones_district
        CHECK (supervisor_district IS NULL OR supervisor_district BETWEEN 1 AND 20);

ALTER TABLE neighborhood_zones
    ADD CONSTRAINT ck_zones_has_info
        CHECK (supervisor_district IS NOT NULL OR neighborhood_name IS NOT NULL OR zipcode IS NOT NULL);

ALTER TABLE contractors_engineers
    ADD CONSTRAINT ck_contractors_status
        CHECK (account_status IN ('ACTIVE', 'SUSPENDED', 'EXPIRED'));

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_street_num CHECK (street_number >= 0);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_latitude CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_longitude CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_ex_stories CHECK (existing_stories IS NULL OR existing_stories >= 0);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_pr_stories CHECK (proposed_stories IS NULL OR proposed_stories >= 0);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_ex_units CHECK (existing_units IS NULL OR existing_units >= 0);

ALTER TABLE building_properties
    ADD CONSTRAINT ck_bprop_pr_units CHECK (proposed_units IS NULL OR proposed_units >= 0);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_status
        CHECK (current_status IN (
            'FILED', 'PLANCHECK', 'APPROVED', 'ISSUED', 'COMPLETE',
            'WITHDRAWN', 'CANCELLED', 'EXPIRED', 'REINSTATED',
            'SUSPEND', 'REVOKED', 'APPEAL', 'DISAPPROVED', 'INCOMPLETE',
            'STOP_WORK_ORDER'
        ));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_dates
        CHECK (completed_date IS NULL OR issued_date IS NULL OR completed_date >= issued_date);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_est_cost CHECK (estimated_cost IS NULL OR estimated_cost >= 0);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_rev_cost CHECK (revised_cost IS NULL OR revised_cost >= 0);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_plansets CHECK (plansets IS NULL OR plansets >= 0);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_struct_notif CHECK (structural_notification IN ('Y', 'N'));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_soft_story CHECK (voluntary_soft_story_retrofit IN ('Y', 'N'));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_fire_only CHECK (fire_only_permit IN ('Y', 'N'));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_tidf CHECK (tidf_compliance IS NULL OR tidf_compliance IN ('Y', 'N'));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_site_permit CHECK (site_permit IN ('Y', 'N'));

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_fee CHECK (assessed_permit_fee >= 0);

ALTER TABLE permit_applications
    ADD CONSTRAINT ck_papp_fee_stat CHECK (fee_status IN ('UNPAID', 'PAID', 'WAIVED'));

ALTER TABLE inspection_types
    ADD CONSTRAINT ck_itype_seq CHECK (phase_sequence_order BETWEEN 1 AND 10);

ALTER TABLE inspection_types
    ADD CONSTRAINT ck_itype_mand CHECK (mandatory_flag IN ('Y', 'N'));

ALTER TABLE inspection_records
    ADD CONSTRAINT ck_irec_dates
        CHECK (inspection_date IS NULL OR inspection_date >= scheduled_date);

ALTER TABLE inspection_records
    ADD CONSTRAINT ck_irec_result
        CHECK (result_status IN ('SCHEDULED', 'PASSED', 'FAILED', 'CONDITIONAL', 'CANCELLED'));

ALTER TABLE structural_violations
    ADD CONSTRAINT ck_viol_severity
        CHECK (severity_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL_STOP_WORK'));

ALTER TABLE structural_violations
    ADD CONSTRAINT ck_viol_fine_amt CHECK (fine_amount >= 0);

ALTER TABLE structural_violations
    ADD CONSTRAINT ck_viol_fine_stat CHECK (fine_status IN ('UNPAID', 'PAID', 'RESOLVED'));

ALTER TABLE audit_log_events
    ADD CONSTRAINT ck_audit_action
        CHECK (action_type IN ('INSERT', 'UPDATE', 'DELETE', 'BLOCKED_ATTEMPT'));

-- -----------------------------------------------------------------------------
-- 5. DATA DICTIONARY AUDIT (Task 3: Confirm ENABLED, VALIDATED, Zero SYS_C...)
-- -----------------------------------------------------------------------------
COLUMN constraint_name FORMAT A30
COLUMN constraint_type FORMAT A6
COLUMN table_name      FORMAT A26
COLUMN delete_rule     FORMAT A12
COLUMN status          FORMAT A10
COLUMN validated       FORMAT A14

SELECT constraint_name,
       constraint_type,
       table_name,
       delete_rule,
       status,
       validated
FROM   user_constraints
ORDER BY table_name, constraint_type, constraint_name;

SELECT COUNT(*) AS system_generated_sys_c_count
FROM   user_constraints
WHERE  constraint_name LIKE 'SYS\_C%' ESCAPE '\';
