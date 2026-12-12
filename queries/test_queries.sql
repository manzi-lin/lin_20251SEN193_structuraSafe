-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : queries/test_queries.sql
-- Purpose      : Task 5, 6 & 10 - Test multi-table joins, GROUP BY aggregations,
--                subqueries, view queries (+ protected view DML checks), and
--                execution plan comparison on populated tables.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET DEFINE OFF
SET LINESIZE 180
SET PAGESIZE 80

SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_time,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS pdb_name,
       USER                                      AS db_user
FROM   dual;

-- -----------------------------------------------------------------------------
-- QUERY 1 (MULTI-TABLE JOIN): Multi-address Permits Resolved via 2NF Junction
-- Verifies raw multi-unit filing M893328 & recent permits across 4 tables.
-- -----------------------------------------------------------------------------
SELECT pa.permit_number,
       pt.permit_type_definition,
       pa.current_status,
       bp.block,
       bp.lot,
       bp.street_number || ' ' || bp.street_name AS site_address,
       nz.neighborhood_name,
       nz.zipcode
FROM   permit_applications pa
JOIN   permit_types pt            ON pt.permit_type_id = pa.permit_type_id
JOIN   permit_property_links ppl  ON ppl.permit_number = pa.permit_number
JOIN   building_properties bp     ON bp.property_id    = ppl.property_id
LEFT JOIN neighborhood_zones nz   ON nz.zone_id        = bp.zone_id
WHERE  pa.permit_number = 'M893328'
   OR  ROWNUM <= 12
ORDER BY pa.permit_number;

-- -----------------------------------------------------------------------------
-- QUERY 2 (GROUP BY + HAVING): Top 10 Permit Categories by Valuation & Fee Total
-- -----------------------------------------------------------------------------
SELECT pt.permit_type_definition,
       COUNT(pa.permit_number)             AS permit_count,
       ROUND(AVG(pa.estimated_cost), 2)    AS avg_est_cost,
       SUM(pa.assessed_permit_fee)         AS total_assessed_fees
FROM   permit_applications pa
JOIN   permit_types pt ON pt.permit_type_id = pa.permit_type_id
GROUP BY pt.permit_type_definition
HAVING COUNT(pa.permit_number) >= 5
ORDER BY permit_count DESC;

-- -----------------------------------------------------------------------------
-- QUERY 3 (SUBQUERY): Permits Holding Critical Unpaid Structural Violations
-- Uses IN / correlated EXISTS subquery across INSPECTION_RECORDS & VIOLATIONS.
-- -----------------------------------------------------------------------------
SELECT pa.permit_number,
       pa.current_status,
       pa.estimated_cost,
       pa.assessed_permit_fee,
       (SELECT COUNT(*)
        FROM   inspection_records ir
        WHERE  ir.permit_number = pa.permit_number
          AND  ir.result_status = 'FAILED') AS failed_visits
FROM   permit_applications pa
WHERE  EXISTS (
    SELECT 1
    FROM   inspection_records ir
    JOIN   structural_violations sv ON sv.inspection_id = ir.inspection_id
    WHERE  ir.permit_number = pa.permit_number
      AND  sv.severity_level = 'CRITICAL_STOP_WORK'
      AND  sv.fine_status = 'UNPAID'
)
AND    ROWNUM <= 15
ORDER BY pa.estimated_cost DESC NULLS LAST;

-- -----------------------------------------------------------------------------
-- QUERY 4 (VIEWS TEST): Query Reporting, Summary, and Protected Views
-- -----------------------------------------------------------------------------
SELECT permit_number, permit_type_definition, current_status, site_address, neighborhood_name, certificate_number
FROM   vw_permit_compliance_report
WHERE  ROWNUM <= 10;

SELECT supervisor_district, neighborhood_name, total_permits, stop_work_permits, failed_inspections, total_violation_fines
FROM   vw_neighborhood_safety_summary
WHERE  ROWNUM <= 12
ORDER BY total_permits DESC;

SELECT permit_number, failed_milestone, severity_level, fine_amount, fine_status
FROM   vw_active_stop_work_orders
WHERE  ROWNUM <= 10;

SELECT inspection_id, permit_number, inspector_code, scheduled_date, result_status
FROM   vw_scheduled_inspections
WHERE  ROWNUM <= 10;

-- Prove WITH READ ONLY blocks DML on VW_ACTIVE_STOP_WORK_ORDERS
SET SERVEROUTPUT ON
BEGIN
    DELETE FROM vw_active_stop_work_orders WHERE ROWNUM = 1;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - READ ONLY View Protected] ' || SQLERRM);
END;
/

-- Prove WITH CHECK OPTION blocks status updates outside 'SCHEDULED' on VW_SCHEDULED_INSPECTIONS
BEGIN
    UPDATE vw_scheduled_inspections
    SET    result_status = 'PASSED'
    WHERE  ROWNUM = 1;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[PASS - CHECK OPTION View Protected] ' || SQLERRM);
END;
/

-- -----------------------------------------------------------------------------
-- QUERY 5 (EXECUTION PLAN COMPARISON ON LOADED DATA - Task 5)
-- Compares Full Table Scan vs. Function-Based Index IDX_BPROP_UPPER_STREET
-- -----------------------------------------------------------------------------
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'LIN_ADMIN');

EXPLAIN PLAN FOR
SELECT /*+ NO_INDEX(bp idx_bprop_upper_street) */
       property_id, block, lot, street_number, street_name
FROM   building_properties bp
WHERE  UPPER(street_name) = 'PACIFIC';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

EXPLAIN PLAN FOR
SELECT property_id, block, lot, street_number, street_name
FROM   building_properties bp
WHERE  UPPER(street_name) = 'PACIFIC';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);
