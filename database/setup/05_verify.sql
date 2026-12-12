-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : 05_verify.sql
-- Purpose      : Task 6 - Verify PDB existence/open state, admin user defaults,
--                tablespace sizes/autoextend/max sizes, and CDB archive log mode.
-- Run As       : SYS AS SYSDBA
-- =============================================================================

SET LINESIZE 180
SET PAGESIZE 100
COLUMN name                 FORMAT A32
COLUMN con_name             FORMAT A32
COLUMN username             FORMAT A15
COLUMN granted_role         FORMAT A15
COLUMN tablespace_name      FORMAT A22
COLUMN default_tablespace   FORMAT A22
COLUMN temporary_tablespace FORMAT A22
COLUMN file_name            FORMAT A58
COLUMN cdb_name             FORMAT A15
COLUMN verified_at          FORMAT A22
COLUMN current_container    FORMAT A32
COLUMN instance_name        FORMAT A18
COLUMN quota                FORMAT A15

-- Timestamp & current session container check
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS verified_at,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS current_container
FROM   dual;

-- 1. Confirm PDB exists, is OPEN (READ WRITE), and state is SAVED
ALTER SESSION SET CONTAINER = CDB$ROOT;

SELECT con_id, name, open_mode, restricted, open_time
FROM   v$pdbs
WHERE  LOWER(name) = 'grpd_20251sen193_lin_ssafe_db';

SELECT con_name, instance_name, state, restricted
FROM   dba_pdb_saved_states
WHERE  LOWER(con_name) = 'grpd_20251sen193_lin_ssafe_db';

-- 2. Confirm admin user's default & temporary tablespaces, role, and quotas
ALTER SESSION SET CONTAINER = grpd_20251sen193_lin_ssafe_db;

SELECT username, account_status, default_tablespace, temporary_tablespace, created
FROM   dba_users
WHERE  username = 'LIN_ADMIN';

SELECT grantee, granted_role, admin_option
FROM   dba_role_privs
WHERE  grantee = 'LIN_ADMIN';

SELECT tablespace_name,
       CASE WHEN max_bytes = -1 THEN 'UNLIMITED' ELSE TO_CHAR(ROUND(max_bytes / 1024 / 1024, 2)) || ' MB' END AS quota
FROM   dba_ts_quotas
WHERE  username = 'LIN_ADMIN'
ORDER BY tablespace_name;

-- 3. Confirm each tablespace's size, autoextend setting, and maximum size
SELECT df.tablespace_name,
       df.file_name,
       ROUND(df.bytes / 1024 / 1024, 2)    AS size_mb,
       df.autoextensible,
       ROUND((df.increment_by * dt.block_size) / 1024 / 1024, 2) AS next_mb,
       ROUND(df.maxbytes / 1024 / 1024, 2) AS max_mb
FROM   dba_data_files df
JOIN   dba_tablespaces dt ON dt.tablespace_name = df.tablespace_name
WHERE  df.tablespace_name IN ('STRUCTURASAFE_DATA', 'STRUCTURASAFE_IDX')
UNION ALL
SELECT tf.tablespace_name,
       tf.file_name,
       ROUND(tf.bytes / 1024 / 1024, 2)    AS size_mb,
       tf.autoextensible,
       ROUND((tf.increment_by * dt.block_size) / 1024 / 1024, 2) AS next_mb,
       ROUND(tf.maxbytes / 1024 / 1024, 2) AS max_mb
FROM   dba_temp_files tf
JOIN   dba_tablespaces dt ON dt.tablespace_name = tf.tablespace_name
WHERE  tf.tablespace_name = 'STRUCTURASAFE_TEMP'
ORDER BY tablespace_name;

-- 4. Confirm the archive log mode of the container database (CDB)
ALTER SESSION SET CONTAINER = CDB$ROOT;

SELECT name AS cdb_name, log_mode, open_mode
FROM   v$database;
