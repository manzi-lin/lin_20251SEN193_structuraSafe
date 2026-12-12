-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/dml/05_staging_load.sql
-- Purpose      : Task 7 - Create all-text staging table STG_BUILDING_PERMITS
--                (and ETL_CLEANING_LOG), then load all 198,900 raw CSV rows via
--                SQL*Loader (stg_building_permits.ctl) with zero rejections.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET LINESIZE 160
SET PAGESIZE 60

-- 1. All-text raw staging table (43 columns matching data/raw/Building_Permits.csv)
CREATE TABLE stg_building_permits (
    permit_number                 VARCHAR2(100),
    permit_type                   VARCHAR2(50),
    permit_type_definition        VARCHAR2(200),
    permit_creation_date          VARCHAR2(50),
    block                         VARCHAR2(50),
    lot                           VARCHAR2(50),
    street_number                 VARCHAR2(50),
    street_number_suffix          VARCHAR2(50),
    street_name                   VARCHAR2(200),
    street_suffix                 VARCHAR2(50),
    unit                          VARCHAR2(50),
    unit_suffix                   VARCHAR2(50),
    description                   VARCHAR2(4000),
    current_status                VARCHAR2(80),
    current_status_date           VARCHAR2(50),
    filed_date                    VARCHAR2(50),
    issued_date                   VARCHAR2(50),
    completed_date                VARCHAR2(50),
    first_constr_doc_date         VARCHAR2(50),
    structural_notification       VARCHAR2(50),
    existing_stories              VARCHAR2(50),
    proposed_stories              VARCHAR2(50),
    voluntary_soft_story_retrofit VARCHAR2(50),
    fire_only_permit              VARCHAR2(50),
    permit_expiration_date        VARCHAR2(50),
    estimated_cost                VARCHAR2(80),
    revised_cost                  VARCHAR2(80),
    existing_use                  VARCHAR2(150),
    existing_units                VARCHAR2(50),
    proposed_use                  VARCHAR2(150),
    proposed_units                VARCHAR2(50),
    plansets                      VARCHAR2(50),
    tidf_compliance               VARCHAR2(50),
    existing_constr_type          VARCHAR2(50),
    existing_constr_type_desc     VARCHAR2(150),
    proposed_constr_type          VARCHAR2(50),
    proposed_constr_type_desc     VARCHAR2(150),
    site_permit                   VARCHAR2(50),
    supervisor_district           VARCHAR2(50),
    neighborhood_boundary         VARCHAR2(150),
    zipcode                       VARCHAR2(50),
    location_raw                  VARCHAR2(120),
    record_id                     VARCHAR2(60)
) TABLESPACE structurasafe_data;

-- 2. Cleaning audit table to record exact rows changed by each step in 06_clean.sql
CREATE TABLE etl_cleaning_log (
    step_no       NUMBER(4)     CONSTRAINT nn_etl_step_no NOT NULL,
    step_name     VARCHAR2(120) CONSTRAINT nn_etl_step_nm NOT NULL,
    rows_affected NUMBER(12)    CONSTRAINT nn_etl_rows    NOT NULL,
    notes         VARCHAR2(400),
    logged_at     TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT nn_etl_ts NOT NULL,
    CONSTRAINT pk_etl_cleaning_log PRIMARY KEY (step_no) USING INDEX TABLESPACE structurasafe_idx
) TABLESPACE structurasafe_data;

-- 3. Execute SQL*Loader from repository root to populate STG_BUILDING_PERMITS
HOST sqlldr userid=lin_admin/lin@localhost:1521/grpd_20251sen193_lin_ssafe_db control=database\dml\stg_building_permits.ctl log=database\dml\stg_building_permits.log

-- 4. Verify raw staged row count (expected: 198,900 rows, zero rejections)
SELECT COUNT(*) AS total_raw_staged_rows,
       COUNT(DISTINCT record_id) AS distinct_record_ids,
       COUNT(DISTINCT permit_number) AS distinct_permit_numbers
FROM   stg_building_permits;
