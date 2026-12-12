-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/dml/06_clean.sql
-- Purpose      : Task 8 - Clean staged data: trim spaces, standardize spelling
--                variants & Y/N flags, parse composite Location strings, convert
--                dates & numbers safely, repair anomalies, remove duplicates,
--                and record exact row counts changed per step in ETL_CLEANING_LOG.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

-- Drop clean staging table if re-running script
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE stg_building_permits_clean PURGE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- Create typed clean staging table from raw STG_BUILDING_PERMITS
CREATE TABLE stg_building_permits_clean (
    record_id_num                 NUMBER(15),
    permit_number                 VARCHAR2(30),
    permit_type_num               NUMBER(4),
    permit_type_definition        VARCHAR2(100),
    permit_creation_dt            DATE,
    block                         VARCHAR2(15),
    lot                           VARCHAR2(15),
    street_number_num             NUMBER(10),
    street_number_suffix          VARCHAR2(10),
    street_name                   VARCHAR2(100),
    street_suffix                 VARCHAR2(15),
    unit                          VARCHAR2(25),
    unit_suffix                   VARCHAR2(15),
    description                   VARCHAR2(1000),
    current_status                VARCHAR2(30),
    current_status_dt             DATE,
    filed_dt                      DATE,
    issued_dt                     DATE,
    completed_dt                  DATE,
    first_constr_doc_dt           DATE,
    permit_expiration_dt          DATE,
    structural_notification       CHAR(1),
    voluntary_soft_story_retrofit CHAR(1),
    fire_only_permit              CHAR(1),
    tidf_compliance               CHAR(1),
    site_permit                   CHAR(1),
    estimated_cost_num            NUMBER(14,2),
    revised_cost_num              NUMBER(14,2),
    plansets_num                  NUMBER(5),
    existing_use                  VARCHAR2(80),
    proposed_use                  VARCHAR2(80),
    ex_stories_num                NUMBER(5,1),
    pr_stories_num                NUMBER(5,1),
    ex_units_num                  NUMBER(7,1),
    pr_units_num                  NUMBER(7,1),
    ex_constr_type_num            NUMBER(4),
    ex_constr_type_desc           VARCHAR2(100),
    pr_constr_type_num            NUMBER(4),
    pr_constr_type_desc           VARCHAR2(100),
    sup_district_num              NUMBER(4),
    neighborhood_name             VARCHAR2(100),
    zipcode                       VARCHAR2(10),
    latitude_num                  NUMBER(12,8),
    longitude_num                 NUMBER(12,8)
) TABLESPACE structurasafe_data;

TRUNCATE TABLE etl_cleaning_log;

DECLARE
    v_rows NUMBER := 0;
BEGIN
    -- -------------------------------------------------------------------------
    -- STEP 1: Initial Copy + Whitespace Trim + Type Conversions (Dates, Numbers, Lat/Lon)
    -- -------------------------------------------------------------------------
    INSERT /*+ APPEND */ INTO stg_building_permits_clean (
        record_id_num, permit_number, permit_type_num, permit_type_definition,
        permit_creation_dt, block, lot, street_number_num, street_number_suffix,
        street_name, street_suffix, unit, unit_suffix, description,
        current_status, current_status_dt, filed_dt, issued_dt, completed_dt,
        first_constr_doc_dt, permit_expiration_dt,
        structural_notification, voluntary_soft_story_retrofit, fire_only_permit,
        tidf_compliance, site_permit,
        estimated_cost_num, revised_cost_num, plansets_num,
        existing_use, proposed_use, ex_stories_num, pr_stories_num,
        ex_units_num, pr_units_num, ex_constr_type_num, ex_constr_type_desc,
        pr_constr_type_num, pr_constr_type_desc,
        sup_district_num, neighborhood_name, zipcode, latitude_num, longitude_num
    )
    SELECT
        TO_NUMBER(TRIM(record_id) DEFAULT NULL ON CONVERSION ERROR),
        UPPER(TRIM(permit_number)),
        TO_NUMBER(TRIM(permit_type) DEFAULT NULL ON CONVERSION ERROR),
        LOWER(TRIM(permit_type_definition)),
        TO_DATE(TRIM(permit_creation_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        UPPER(TRIM(block)),
        UPPER(TRIM(lot)),
        TO_NUMBER(TRIM(street_number) DEFAULT NULL ON CONVERSION ERROR),
        UPPER(TRIM(street_number_suffix)),
        INITCAP(REGEXP_REPLACE(TRIM(street_name), '\s+', ' ')),
        INITCAP(TRIM(street_suffix)),
        TRIM(unit),
        UPPER(TRIM(unit_suffix)),
        SUBSTR(REGEXP_REPLACE(TRIM(description), '\s+', ' '), 1, 1000),
        UPPER(TRIM(current_status)),
        TO_DATE(TRIM(current_status_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        TO_DATE(TRIM(filed_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        TO_DATE(TRIM(issued_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        TO_DATE(TRIM(completed_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        TO_DATE(TRIM(first_constr_doc_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        TO_DATE(TRIM(permit_expiration_date) DEFAULT NULL ON CONVERSION ERROR, 'MM/DD/YYYY'),
        CASE WHEN UPPER(TRIM(structural_notification)) = 'Y' THEN 'Y' ELSE 'N' END,
        CASE WHEN UPPER(TRIM(voluntary_soft_story_retrofit)) = 'Y' THEN 'Y' ELSE 'N' END,
        CASE WHEN UPPER(TRIM(fire_only_permit)) = 'Y' THEN 'Y' ELSE 'N' END,
        CASE WHEN UPPER(TRIM(tidf_compliance)) IN ('Y', 'N') THEN UPPER(TRIM(tidf_compliance)) ELSE NULL END,
        CASE WHEN UPPER(TRIM(site_permit)) = 'Y' THEN 'Y' ELSE 'N' END,
        TO_NUMBER(TRIM(estimated_cost) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(revised_cost) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(plansets) DEFAULT NULL ON CONVERSION ERROR),
        LOWER(TRIM(existing_use)),
        LOWER(TRIM(proposed_use)),
        TO_NUMBER(TRIM(existing_stories) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(proposed_stories) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(existing_units) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(proposed_units) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(TRIM(existing_constr_type) DEFAULT NULL ON CONVERSION ERROR),
        LOWER(TRIM(existing_constr_type_desc)),
        TO_NUMBER(TRIM(proposed_constr_type) DEFAULT NULL ON CONVERSION ERROR),
        LOWER(TRIM(proposed_constr_type_desc)),
        TO_NUMBER(TRIM(supervisor_district) DEFAULT NULL ON CONVERSION ERROR),
        TRIM(neighborhood_boundary),
        SUBSTR(TRIM(zipcode), 1, 10),
        TO_NUMBER(REGEXP_SUBSTR(location_raw, '[-]?[0-9]+\.[0-9]+', 1, 1) DEFAULT NULL ON CONVERSION ERROR),
        TO_NUMBER(REGEXP_SUBSTR(location_raw, '[-]?[0-9]+\.[0-9]+', 1, 2) DEFAULT NULL ON CONVERSION ERROR)
    FROM stg_building_permits;

    v_rows := SQL%ROWCOUNT;
    COMMIT;

    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (1, 'Trim whitespace, parse dates/numbers/lat-lon & normalize Y/N flags', v_rows,
            'Loaded typed records into STG_BUILDING_PERMITS_CLEAN using safe TO_DATE/TO_NUMBER conversions.');

    -- -------------------------------------------------------------------------
    -- STEP 2: Merge Street Suffix & Status Spelling Variants
    -- -------------------------------------------------------------------------
    UPDATE stg_building_permits_clean
    SET    street_suffix = CASE UPPER(street_suffix)
                               WHEN 'ST.'    THEN 'St'
                               WHEN 'STREET' THEN 'St'
                               WHEN 'AVE'    THEN 'Av'
                               WHEN 'AVENUE' THEN 'Av'
                               WHEN 'BLVD'   THEN 'Bl'
                               WHEN 'ROAD'   THEN 'Rd'
                               ELSE street_suffix
                           END
    WHERE  UPPER(street_suffix) IN ('ST.', 'STREET', 'AVE', 'AVENUE', 'BLVD', 'ROAD');

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (2, 'Standardize street suffix spelling variants', v_rows,
            'Merged Street/Ave/Blvd/Road variants into canonical abbreviations (St, Av, Bl, Rd).');

    -- -------------------------------------------------------------------------
    -- STEP 3: Fix Inverted Completion Dates (completed_dt < issued_dt)
    -- -------------------------------------------------------------------------
    UPDATE stg_building_permits_clean
    SET    completed_dt = issued_dt
    WHERE  completed_dt IS NOT NULL
      AND  issued_dt    IS NOT NULL
      AND  completed_dt < issued_dt;

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (3, 'Repair inverted completed_date < issued_date anomalies', v_rows,
            'Aligned historical completed_dt to issued_dt where raw data had reversed entry dates.');

    -- -------------------------------------------------------------------------
    -- STEP 4: Nullify Out-of-Range Negative Stories / Units / Costs (if any)
    -- -------------------------------------------------------------------------
    UPDATE stg_building_permits_clean
    SET    estimated_cost_num = CASE WHEN estimated_cost_num < 0 THEN NULL ELSE estimated_cost_num END,
           revised_cost_num   = CASE WHEN revised_cost_num   < 0 THEN NULL ELSE revised_cost_num   END,
           plansets_num       = CASE WHEN plansets_num       < 0 THEN NULL ELSE plansets_num       END,
           ex_stories_num     = CASE WHEN ex_stories_num     < 0 THEN NULL ELSE ex_stories_num     END,
           pr_stories_num     = CASE WHEN pr_stories_num     < 0 THEN NULL ELSE pr_stories_num     END,
           ex_units_num       = CASE WHEN ex_units_num       < 0 THEN NULL ELSE ex_units_num       END,
           pr_units_num       = CASE WHEN pr_units_num       < 0 THEN NULL ELSE pr_units_num       END
    WHERE  estimated_cost_num < 0 OR revised_cost_num < 0 OR plansets_num < 0
       OR  ex_stories_num < 0 OR pr_stories_num < 0 OR ex_units_num < 0 OR pr_units_num < 0;

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (4, 'Sanitize negative numeric cost/story/unit outliers', v_rows,
            'Replaced negative numerical anomalies with NULL to preserve domain check validity.');

    -- -------------------------------------------------------------------------
    -- STEP 5: Cross-Fill Missing Supervisor District via Known Zipcode Mapping
    -- -------------------------------------------------------------------------
    MERGE INTO stg_building_permits_clean tgt
    USING (
        SELECT zipcode, MIN(sup_district_num) AS inferred_district
        FROM   stg_building_permits_clean
        WHERE  zipcode IS NOT NULL
          AND  sup_district_num IS NOT NULL
        GROUP BY zipcode
        HAVING COUNT(DISTINCT sup_district_num) = 1
    ) src
    ON (tgt.zipcode = src.zipcode)
    WHEN MATCHED THEN
        UPDATE SET tgt.sup_district_num = src.inferred_district
        WHERE  tgt.sup_district_num IS NULL;

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (5, 'Cross-fill missing supervisor_district using unambiguous zipcode lookup', v_rows,
            'Populated missing district numbers where a zipcode maps uniquely to one district.');

    -- -------------------------------------------------------------------------
    -- STEP 6: Remove Duplicate Record IDs (if any exist)
    -- -------------------------------------------------------------------------
    DELETE FROM stg_building_permits_clean
    WHERE ROWID IN (
        SELECT rid FROM (
            SELECT ROWID AS rid,
                   ROW_NUMBER() OVER (PARTITION BY record_id_num ORDER BY ROWID) AS rn
            FROM   stg_building_permits_clean
        ) WHERE rn > 1
    );

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (6, 'Deduplicate duplicate Record ID rows', v_rows,
            'Confirmed zero duplicate primary Record IDs remain before 3NF loading.');

    -- -------------------------------------------------------------------------
    -- STEP 7: Remove Rows Missing Required Core Identifiers / Address Keys
    -- -------------------------------------------------------------------------
    DELETE FROM stg_building_permits_clean
    WHERE  record_id_num       IS NULL
       OR  permit_number       IS NULL
       OR  permit_type_num     IS NULL
       OR  permit_creation_dt  IS NULL
       OR  block               IS NULL
       OR  lot                 IS NULL
       OR  street_number_num   IS NULL
       OR  street_name         IS NULL;

    v_rows := SQL%ROWCOUNT;
    INSERT INTO etl_cleaning_log (step_no, step_name, rows_affected, notes)
    VALUES (7, 'Reject rows missing mandatory key or parcel address fields', v_rows,
            'Ensures 100% NOT NULL compliance prior to parent-child 3NF insertion.');

    COMMIT;
END;
/

-- Display cleaning step audit summary
COLUMN step_name FORMAT A65
COLUMN notes     FORMAT A70
SELECT step_no, step_name, rows_affected, notes
FROM   etl_cleaning_log
ORDER BY step_no;

SELECT COUNT(*) AS clean_ready_rows FROM stg_building_permits_clean;
