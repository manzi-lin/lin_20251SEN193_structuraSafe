-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : database/ddl/03_indexes.sql
-- Purpose      : Task 5 - Create FK indexes, composite indexes, and a
--                function-based index inside TABLESPACE structurasafe_idx, with
--                one-line justifications and execution plan verification.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

SET LINESIZE 180
SET PAGESIZE 100

-- -----------------------------------------------------------------------------
-- 1. FOREIGN KEY INDEXES (Avoid child table scans/locks on parent DELETE/JOIN)
-- -----------------------------------------------------------------------------
-- Accelerates joins by permit type and prevents child table scans when validating PERMIT_TYPES.
CREATE INDEX idx_papp_permit_type_id
    ON permit_applications (permit_type_id) TABLESPACE structurasafe_idx;

-- Accelerates contractor permit lookups and ON DELETE SET NULL scans when a contractor leaves.
CREATE INDEX idx_papp_contractor_id
    ON permit_applications (contractor_id) TABLESPACE structurasafe_idx;

-- Accelerates filtering/joins by existing structural classification and SET NULL maintenance.
CREATE INDEX idx_bprop_ex_constr_id
    ON building_properties (existing_constr_type_id) TABLESPACE structurasafe_idx;

-- Accelerates filtering/joins by proposed structural classification and SET NULL maintenance.
CREATE INDEX idx_bprop_pr_constr_id
    ON building_properties (proposed_constr_type_id) TABLESPACE structurasafe_idx;

-- Accelerates neighborhood parcel filtering and SET NULL updates if a planning zone is retired.
CREATE INDEX idx_bprop_zone_id
    ON building_properties (zone_id) TABLESPACE structurasafe_idx;

-- Accelerates permit-to-parcel joins and prevents full child table locking during ON DELETE CASCADE.
CREATE INDEX idx_pplink_permit_no
    ON permit_property_links (permit_number) TABLESPACE structurasafe_idx;

-- Accelerates reverse property history queries and prevents child scans on BUILDING_PROPERTIES deletes.
CREATE INDEX idx_pplink_property_id
    ON permit_property_links (property_id) TABLESPACE structurasafe_idx;

-- Accelerates retrieving inspection timelines per permit and ON DELETE CASCADE child cleanup.
CREATE INDEX idx_irec_permit_no
    ON inspection_records (permit_number) TABLESPACE structurasafe_idx;

-- Accelerates milestone compliance reporting per inspection stage and prevents table locks.
CREATE INDEX idx_irec_itype_id
    ON inspection_records (inspection_type_id) TABLESPACE structurasafe_idx;

-- Accelerates defect lookups per inspection visit and prevents full scans during ON DELETE CASCADE.
CREATE INDEX idx_viol_inspection_id
    ON structural_violations (inspection_id) TABLESPACE structurasafe_idx;

-- Note: OCCUPANCY_CERTIFICATES.permit_number FK is already indexed via UNIQUE index UQ_OCCUPANCY_CERT_PERMIT.

-- -----------------------------------------------------------------------------
-- 2. COMPOSITE & FREQUENTLY QUERIED INDEXES
-- -----------------------------------------------------------------------------
-- Composite index: optimizes dashboard WHERE/ORDER BY filters by permit lifecycle state and filing date.
CREATE INDEX idx_papp_status_filed_dt
    ON permit_applications (current_status, filed_date) TABLESPACE structurasafe_idx;

-- Composite index: speeds up trigger/query checks confirming whether a permit holds PASSED milestones.
CREATE INDEX idx_irec_permit_result
    ON inspection_records (permit_number, result_status) TABLESPACE structurasafe_idx;

-- Composite index: optimizes compliance officer queries filtering open CRITICAL_STOP_WORK citations.
CREATE INDEX idx_viol_severity_status
    ON structural_violations (severity_level, fine_status) TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 3. FUNCTION-BASED INDEX
-- -----------------------------------------------------------------------------
-- Function-based index: accelerates case-insensitive street name searches without full table scans.
CREATE INDEX idx_bprop_upper_street
    ON building_properties (UPPER(street_name)) TABLESPACE structurasafe_idx;

-- -----------------------------------------------------------------------------
-- 4. VERIFY ALL INDEXES & TABLESPACE PLACEMENT
-- -----------------------------------------------------------------------------
COLUMN index_name      FORMAT A28
COLUMN table_name      FORMAT A26
COLUMN uniqueness      FORMAT A10
COLUMN tablespace_name FORMAT A22

SELECT index_name,
       table_name,
       uniqueness,
       index_type,
       tablespace_name,
       status
FROM   user_indexes
ORDER BY table_name, index_name;

-- -----------------------------------------------------------------------------
-- 5. EXECUTION PLAN COMPARISON (BEFORE vs. AFTER INDEX USAGE)
-- -----------------------------------------------------------------------------
-- Plan A: Simulated WITHOUT index (Full Table Scan baseline)
EXPLAIN PLAN FOR
SELECT /*+ NO_INDEX(p idx_papp_status_filed_dt) */
       permit_number, current_status, filed_date, estimated_cost
FROM   permit_applications p
WHERE  current_status = 'ISSUED'
AND    filed_date >= DATE '2017-06-01'
ORDER BY filed_date DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Plan B: WITH composite index IDX_PAPP_STATUS_FILED_DT (Index Range Scan)
EXPLAIN PLAN FOR
SELECT permit_number, current_status, filed_date, estimated_cost
FROM   permit_applications p
WHERE  current_status = 'ISSUED'
AND    filed_date >= DATE '2017-06-01'
ORDER BY filed_date DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);
