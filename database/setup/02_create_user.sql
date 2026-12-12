-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : 02_create_user.sql
-- Purpose      : Task 2 - Create PDB admin user (lin_admin) and grant DBA role.
--                Note: Password equals first name per lab-only convention.
-- Run As       : SYS AS SYSDBA
-- =============================================================================

SET SERVEROUTPUT ON

-- Switch context into the StructuraSafe PDB
ALTER SESSION SET CONTAINER = grpd_20251sen193_lin_ssafe_db;

-- Create the PDB admin user (lab-only password convention)
CREATE USER lin_admin IDENTIFIED BY lin;

-- Grant DBA role inside this PDB
GRANT DBA TO lin_admin;
GRANT CONNECT, RESOURCE TO lin_admin;

-- Confirm user creation and DBA privilege
SELECT username, account_status, created
FROM   dba_users
WHERE  username = 'LIN_ADMIN';

SELECT grantee, granted_role, admin_option
FROM   dba_role_privs
WHERE  grantee = 'LIN_ADMIN';
