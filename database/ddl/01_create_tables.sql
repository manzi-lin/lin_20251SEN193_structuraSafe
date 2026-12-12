-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/ddl/01_create_tables.sql
-- Purpose      : Task 3 - Create sequences and all 12 normalized 3NF tables in
--                TABLESPACE structurasafe_data (parent tables before children),
--                with explicit named NOT NULL constraints (zero SYS_C... names).
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON

-- -----------------------------------------------------------------------------
-- 1. SEQUENCES (for surrogate primary keys)
-- -----------------------------------------------------------------------------
CREATE SEQUENCE seq_neighborhood_zones     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_contractors_engineers  START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_building_properties    START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_inspection_types       START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_inspection_records     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_structural_violations  START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_occupancy_certificates START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_audit_log_events       START WITH 1 INCREMENT BY 1 NOCACHE;

-- -----------------------------------------------------------------------------
-- 2. PARENT / LOOKUP TABLES
-- -----------------------------------------------------------------------------

-- Table 1: PERMIT_TYPES
CREATE TABLE permit_types (
    permit_type_id         NUMBER(4)     CONSTRAINT nn_ptypes_id      NOT NULL,
    permit_type_definition VARCHAR2(100) CONSTRAINT nn_ptypes_def     NOT NULL,
    created_at             DATE          DEFAULT SYSDATE CONSTRAINT nn_ptypes_created NOT NULL
) TABLESPACE structurasafe_data;

-- Table 2: CONSTRUCTION_TYPES
CREATE TABLE construction_types (
    construction_type_id NUMBER(4)     CONSTRAINT nn_ctypes_id      NOT NULL,
    type_description     VARCHAR2(100) CONSTRAINT nn_ctypes_desc    NOT NULL,
    created_at           DATE          DEFAULT SYSDATE CONSTRAINT nn_ctypes_created NOT NULL
) TABLESPACE structurasafe_data;

-- Table 3: NEIGHBORHOOD_ZONES
CREATE TABLE neighborhood_zones (
    zone_id             NUMBER(10)    DEFAULT seq_neighborhood_zones.NEXTVAL CONSTRAINT nn_zones_id NOT NULL,
    supervisor_district NUMBER(4),
    neighborhood_name   VARCHAR2(100),
    zipcode             VARCHAR2(10)
) TABLESPACE structurasafe_data;

-- Table 4: CONTRACTORS_ENGINEERS
CREATE TABLE contractors_engineers (
    contractor_id  NUMBER(10)   DEFAULT seq_contractors_engineers.NEXTVAL CONSTRAINT nn_contr_id       NOT NULL,
    license_no     VARCHAR2(30) CONSTRAINT nn_contr_license  NOT NULL,
    engineer_code  VARCHAR2(30) CONSTRAINT nn_contr_eng_code NOT NULL,
    specialization VARCHAR2(60) CONSTRAINT nn_contr_spec     NOT NULL,
    license_expiry DATE         CONSTRAINT nn_contr_expiry   NOT NULL,
    account_status VARCHAR2(20) DEFAULT 'ACTIVE' CONSTRAINT nn_contr_status NOT NULL
) TABLESPACE structurasafe_data;

-- Table 5: INSPECTION_TYPES
CREATE TABLE inspection_types (
    inspection_type_id   NUMBER(4)    DEFAULT seq_inspection_types.NEXTVAL CONSTRAINT nn_itype_id   NOT NULL,
    type_name            VARCHAR2(80) CONSTRAINT nn_itype_name NOT NULL,
    phase_sequence_order NUMBER(2)    CONSTRAINT nn_itype_seq  NOT NULL,
    mandatory_flag       CHAR(1)      DEFAULT 'Y' CONSTRAINT nn_itype_mand NOT NULL,
    description          VARCHAR2(300)
) TABLESPACE structurasafe_data;

-- -----------------------------------------------------------------------------
-- 3. CORE & CHILD ENTITY TABLES
-- -----------------------------------------------------------------------------

-- Table 6: BUILDING_PROPERTIES
CREATE TABLE building_properties (
    property_id             NUMBER(12)    DEFAULT seq_building_properties.NEXTVAL CONSTRAINT nn_bprop_id      NOT NULL,
    block                   VARCHAR2(15)  CONSTRAINT nn_bprop_block   NOT NULL,
    lot                     VARCHAR2(15)  CONSTRAINT nn_bprop_lot     NOT NULL,
    street_number           NUMBER(10)    CONSTRAINT nn_bprop_st_num  NOT NULL,
    street_number_suffix    VARCHAR2(10),
    street_name             VARCHAR2(100) CONSTRAINT nn_bprop_st_name NOT NULL,
    street_suffix           VARCHAR2(15),
    unit                    VARCHAR2(25),
    unit_suffix             VARCHAR2(15),
    latitude                NUMBER(12,8),
    longitude               NUMBER(12,8),
    existing_use            VARCHAR2(80),
    proposed_use            VARCHAR2(80),
    existing_stories        NUMBER(5,1),
    proposed_stories        NUMBER(5,1),
    existing_units          NUMBER(7,1),
    proposed_units          NUMBER(7,1),
    existing_constr_type_id NUMBER(4),
    proposed_constr_type_id NUMBER(4),
    zone_id                 NUMBER(10)
) TABLESPACE structurasafe_data;

-- Table 7: PERMIT_APPLICATIONS
CREATE TABLE permit_applications (
    permit_number                VARCHAR2(30)   CONSTRAINT nn_papp_permit_no    NOT NULL,
    permit_type_id               NUMBER(4)      CONSTRAINT nn_papp_ptype_id     NOT NULL,
    contractor_id                NUMBER(10),
    description                  VARCHAR2(1000),
    permit_creation_date         DATE           CONSTRAINT nn_papp_crt_dt       NOT NULL,
    filed_date                   DATE,
    issued_date                  DATE,
    completed_date               DATE,
    first_constr_doc_date        DATE,
    permit_expiration_date       DATE,
    current_status               VARCHAR2(30)   DEFAULT 'FILED'  CONSTRAINT nn_papp_status       NOT NULL,
    current_status_date          DATE,
    estimated_cost               NUMBER(14,2),
    revised_cost                 NUMBER(14,2),
    plansets                     NUMBER(5),
    structural_notification      CHAR(1)        DEFAULT 'N'      CONSTRAINT nn_papp_struct_notif NOT NULL,
    voluntary_soft_story_retrofit CHAR(1)       DEFAULT 'N'      CONSTRAINT nn_papp_soft_story   NOT NULL,
    fire_only_permit             CHAR(1)        DEFAULT 'N'      CONSTRAINT nn_papp_fire_only    NOT NULL,
    tidf_compliance              CHAR(1),
    site_permit                  CHAR(1)        DEFAULT 'N'      CONSTRAINT nn_papp_site_permit  NOT NULL,
    assessed_permit_fee          NUMBER(12,2)   DEFAULT 0        CONSTRAINT nn_papp_fee          NOT NULL,
    fee_status                   VARCHAR2(20)   DEFAULT 'UNPAID' CONSTRAINT nn_papp_fee_stat     NOT NULL
) TABLESPACE structurasafe_data;

-- Table 8: PERMIT_PROPERTY_LINKS (M:N Junction)
CREATE TABLE permit_property_links (
    record_id     NUMBER(15)   CONSTRAINT nn_pplink_rec_id NOT NULL,
    permit_number VARCHAR2(30) CONSTRAINT nn_pplink_permit NOT NULL,
    property_id   NUMBER(12)   CONSTRAINT nn_pplink_prop   NOT NULL
) TABLESPACE structurasafe_data;

-- Table 9: INSPECTION_RECORDS (M:N Event Junction)
CREATE TABLE inspection_records (
    inspection_id      NUMBER(12)   DEFAULT seq_inspection_records.NEXTVAL CONSTRAINT nn_irec_id        NOT NULL,
    permit_number      VARCHAR2(30) CONSTRAINT nn_irec_permit    NOT NULL,
    inspection_type_id NUMBER(4)    CONSTRAINT nn_irec_itype     NOT NULL,
    inspector_code     VARCHAR2(30) CONSTRAINT nn_irec_inspector NOT NULL,
    scheduled_date     DATE         CONSTRAINT nn_irec_sched_dt  NOT NULL,
    inspection_date    DATE,
    result_status      VARCHAR2(20) DEFAULT 'SCHEDULED' CONSTRAINT nn_irec_result NOT NULL,
    audit_notes        VARCHAR2(500)
) TABLESPACE structurasafe_data;

-- Table 10: STRUCTURAL_VIOLATIONS
CREATE TABLE structural_violations (
    violation_id          NUMBER(12)    DEFAULT seq_structural_violations.NEXTVAL CONSTRAINT nn_viol_id       NOT NULL,
    inspection_id         NUMBER(12)    CONSTRAINT nn_viol_insp_id  NOT NULL,
    severity_level        VARCHAR2(25)  CONSTRAINT nn_viol_severity NOT NULL,
    violation_description VARCHAR2(500) CONSTRAINT nn_viol_desc     NOT NULL,
    remediation_deadline  DATE          CONSTRAINT nn_viol_deadline NOT NULL,
    fine_amount           NUMBER(10,2)  DEFAULT 0        CONSTRAINT nn_viol_fine_amt  NOT NULL,
    fine_status           VARCHAR2(20)  DEFAULT 'UNPAID' CONSTRAINT nn_viol_fine_stat NOT NULL
) TABLESPACE structurasafe_data;

-- Table 11: OCCUPANCY_CERTIFICATES
CREATE TABLE occupancy_certificates (
    certificate_id     NUMBER(12)   DEFAULT seq_occupancy_certificates.NEXTVAL CONSTRAINT nn_ocert_id          NOT NULL,
    permit_number      VARCHAR2(30) CONSTRAINT nn_ocert_permit      NOT NULL,
    certificate_number VARCHAR2(40) CONSTRAINT nn_ocert_cert_no     NOT NULL,
    issue_date         DATE         DEFAULT SYSDATE CONSTRAINT nn_ocert_issue_dt    NOT NULL,
    approved_by_code   VARCHAR2(30) CONSTRAINT nn_ocert_approved_by NOT NULL
) TABLESPACE structurasafe_data;

-- Table 12: AUDIT_LOG_EVENTS
CREATE TABLE audit_log_events (
    audit_id        NUMBER(14)    DEFAULT seq_audit_log_events.NEXTVAL CONSTRAINT nn_audit_id         NOT NULL,
    entity_name     VARCHAR2(50)  CONSTRAINT nn_audit_entity     NOT NULL,
    action_type     VARCHAR2(25)  CONSTRAINT nn_audit_action     NOT NULL,
    record_ref      VARCHAR2(60)  CONSTRAINT nn_audit_rec_ref    NOT NULL,
    changed_by      VARCHAR2(60)  DEFAULT USER         CONSTRAINT nn_audit_changed_by NOT NULL,
    event_timestamp TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_audit_ts         NOT NULL,
    old_value       VARCHAR2(500),
    new_value       VARCHAR2(500)
) TABLESPACE structurasafe_data;

-- Verify created tables and their tablespace assignment
SELECT table_name, tablespace_name
FROM   user_tables
ORDER BY table_name;
