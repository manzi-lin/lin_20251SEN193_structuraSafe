-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : 03_tablespaces.sql
-- Purpose      : Task 3 - Create data, index, and temporary tablespaces inside
--                the PDB and assign defaults + unlimited quotas to lin_admin.
-- Run As       : SYS AS SYSDBA (or lin_admin with DBA role)
-- =============================================================================

SET SERVEROUTPUT ON
SET DEFINE ON
SET VERIFY OFF

-- Switch context into the StructuraSafe PDB
ALTER SESSION SET CONTAINER = grpd_20251sen193_lin_ssafe_db;

-- Dynamically detect the PDB's datafile folder from its SYSTEM tablespace
COLUMN pdb_data_dir NEW_VALUE v_pdb_dir NOPRINT
SELECT REGEXP_REPLACE(file_name, '[^/\\]+$', '') AS pdb_data_dir
FROM   dba_data_files
WHERE  tablespace_name = 'SYSTEM'
AND    ROWNUM = 1;

-- 1. Data tablespace: 100M, AUTOEXTEND ON NEXT 10M MAXSIZE 1G
CREATE TABLESPACE structurasafe_data
    DATAFILE '&v_pdb_dir.structurasafe_data01.dbf'
    SIZE 100M
    AUTOEXTEND ON NEXT 10M MAXSIZE 1G
    EXTENT MANAGEMENT LOCAL
    SEGMENT SPACE MANAGEMENT AUTO;

-- 2. Index tablespace: 50M, AUTOEXTEND ON NEXT 10M MAXSIZE 500M
CREATE TABLESPACE structurasafe_idx
    DATAFILE '&v_pdb_dir.structurasafe_idx01.dbf'
    SIZE 50M
    AUTOEXTEND ON NEXT 10M MAXSIZE 500M
    EXTENT MANAGEMENT LOCAL
    SEGMENT SPACE MANAGEMENT AUTO;

-- 3. Temporary tablespace: 50M, AUTOEXTEND ON NEXT 10M MAXSIZE 500M
CREATE TEMPORARY TABLESPACE structurasafe_temp
    TEMPFILE '&v_pdb_dir.structurasafe_temp01.dbf'
    SIZE 50M
    AUTOEXTEND ON NEXT 10M MAXSIZE 500M
    EXTENT MANAGEMENT LOCAL;

-- Assign default tablespace, temporary tablespace, and unlimited quotas to lin_admin
ALTER USER lin_admin
    DEFAULT TABLESPACE structurasafe_data
    TEMPORARY TABLESPACE structurasafe_temp
    QUOTA UNLIMITED ON structurasafe_data
    QUOTA UNLIMITED ON structurasafe_idx;

-- Confirm tablespace defaults for lin_admin
SELECT username, default_tablespace, temporary_tablespace
FROM   dba_users
WHERE  username = 'LIN_ADMIN';
