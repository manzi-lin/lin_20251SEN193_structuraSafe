-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : 01_create_pdb.sql
-- Purpose      : Task 1 - Create PDB (<= 30 chars), open it, and save its state.
--                Pattern : GroupName_StudentID_FirstName_ProjectName_DB
--                PDB Name: grpd_20251sen193_lin_ssafe_db (29 characters)
-- Run As       : SYS AS SYSDBA (connected to CDB$ROOT)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE ON
SET VERIFY OFF

ALTER SESSION SET CONTAINER = CDB$ROOT;

-- Dynamically detect the base oradata directory from PDB$SEED (CON_ID = 2) using V$DATAFILE
COLUMN oradata_base NEW_VALUE v_oradata_base NOPRINT
SELECT CASE
           WHEN REGEXP_LIKE(name, '[/\\]pdbseed[/\\]', 'i')
           THEN REGEXP_REPLACE(name, '[/\\]pdbseed[/\\].*$', '', 1, 1, 'i')
           ELSE REGEXP_REPLACE(name, '[/\\][^/\\]+[/\\][^/\\]+$', '')
       END AS oradata_base
FROM   v$datafile
WHERE  con_id = 2
AND    ROWNUM = 1;

-- Create the Pluggable Database (bootstrap admin; project admin lin_admin is created in 02_create_user.sql)
CREATE PLUGGABLE DATABASE grpd_20251sen193_lin_ssafe_db
    ADMIN USER pdb_seed_admin IDENTIFIED BY lin
    ROLES = (DBA)
    CREATE_FILE_DEST = '&v_oradata_base';

-- Open the PDB in READ WRITE mode
ALTER PLUGGABLE DATABASE grpd_20251sen193_lin_ssafe_db OPEN;

-- Save state so the PDB opens automatically after CDB restarts
ALTER PLUGGABLE DATABASE grpd_20251sen193_lin_ssafe_db SAVE STATE;

-- Confirm PDB creation and open status
SELECT con_id, name, open_mode
FROM   v$pdbs
WHERE  LOWER(name) = 'grpd_20251sen193_lin_ssafe_db';
