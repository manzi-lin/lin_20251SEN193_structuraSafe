-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- File         : database/dml/stg_building_permits.ctl
-- Purpose      : Task 7 - SQL*Loader control file loading all 43 untouched CSV
--                columns as text into STG_BUILDING_PERMITS (zero rejections).
-- =============================================================================

OPTIONS (SKIP=1, ROWS=5000, BINDSIZE=10485760, READSIZE=10485760, ERRORS=500)
LOAD DATA
CHARACTERSET UTF8
INFILE 'data\raw\Building_Permits.csv'
BADFILE 'database\dml\stg_building_permits.bad'
DISCARDFILE 'database\dml\stg_building_permits.dsc'
TRUNCATE
INTO TABLE stg_building_permits
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
    permit_number                  CHAR(100),
    permit_type                    CHAR(50),
    permit_type_definition         CHAR(200),
    permit_creation_date           CHAR(50),
    block                          CHAR(50),
    lot                            CHAR(50),
    street_number                  CHAR(50),
    street_number_suffix           CHAR(50),
    street_name                    CHAR(200),
    street_suffix                  CHAR(50),
    unit                           CHAR(50),
    unit_suffix                    CHAR(50),
    description                    CHAR(4000),
    current_status                 CHAR(80),
    current_status_date            CHAR(50),
    filed_date                     CHAR(50),
    issued_date                    CHAR(50),
    completed_date                 CHAR(50),
    first_constr_doc_date          CHAR(50),
    structural_notification        CHAR(50),
    existing_stories               CHAR(50),
    proposed_stories               CHAR(50),
    voluntary_soft_story_retrofit  CHAR(50),
    fire_only_permit               CHAR(50),
    permit_expiration_date         CHAR(50),
    estimated_cost                 CHAR(80),
    revised_cost                   CHAR(80),
    existing_use                   CHAR(150),
    existing_units                 CHAR(50),
    proposed_use                   CHAR(150),
    proposed_units                 CHAR(50),
    plansets                       CHAR(50),
    tidf_compliance                CHAR(50),
    existing_constr_type           CHAR(50),
    existing_constr_type_desc      CHAR(150),
    proposed_constr_type           CHAR(50),
    proposed_constr_type_desc      CHAR(150),
    site_permit                    CHAR(50),
    supervisor_district            CHAR(50),
    neighborhood_boundary          CHAR(150),
    zipcode                        CHAR(50),
    location_raw                   CHAR(120),
    record_id                      CHAR(60)
)
