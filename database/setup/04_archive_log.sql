-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : 04_archive_log.sql
-- Purpose      : Task 4 - Check archive log mode, explain CDB vs PDB scope,
--                and enable ARCHIVELOG mode on local installation only.
-- Run As       : SYS AS SYSDBA (connected to CDB$ROOT)
-- WARNING      : Run the SHUTDOWN/STARTUP MOUNT/ARCHIVELOG steps ONLY on your
--                own local Oracle installation — NEVER on a shared lab server.
-- =============================================================================

/*
 * Why Archive Logging Cannot Be Enabled for a Single PDB (CDB vs. PDB Scope):
 * In Oracle Multitenant architecture, all pluggable databases (PDBs) share one
 * set of physical online redo log files and a single redo thread owned by the
 * root container (CDB). ARCHIVELOG mode instructs the ARCn background processes
 * to copy filled online redo log groups to archive storage before reuse. Since
 * redo logging operates across the entire CDB instance, archive log mode must
 * be configured at the CDB level with SYSDBA privileges and a full CDB restart.
 */

SET SERVEROUTPUT ON

ALTER SESSION SET CONTAINER = CDB$ROOT;

-- Step 1: Check current archive log mode
SELECT name AS cdb_name, log_mode
FROM   v$database;

ARCHIVE LOG LIST;

-- Step 2: Enable ARCHIVELOG mode (LOCAL INSTALLATION ONLY)
SHUTDOWN IMMEDIATE;
STARTUP MOUNT;
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;

-- Confirm PDB automatically reopened via its saved state (or open it if needed)
DECLARE
    v_mode VARCHAR2(30);
BEGIN
    SELECT open_mode INTO v_mode
    FROM   v$pdbs
    WHERE  LOWER(name) = 'grpd_20251sen193_lin_ssafe_db';

    IF v_mode <> 'READ WRITE' THEN
        EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE grpd_20251sen193_lin_ssafe_db OPEN';
    END IF;
END;
/

-- Step 3: Verify ARCHIVELOG mode is now active and PDB is open
SELECT name AS cdb_name, log_mode
FROM   v$database;

SELECT name AS pdb_name, open_mode
FROM   v$pdbs
WHERE  LOWER(name) = 'grpd_20251sen193_lin_ssafe_db';

ARCHIVE LOG LIST;
