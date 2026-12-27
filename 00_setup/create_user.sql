--------------------------------------------------------------------------------
-- Creates the practice user. Run once as SYSTEM or another administrator, in XEPDB1:
--   sqlplus system@//localhost/XEPDB1 @00_setup/create_user.sql
-- It asks for the password of the new user.
--------------------------------------------------------------------------------
ACCEPT practice_password CHAR PROMPT 'Password for the new user PRACTICE: ' HIDE
SET VERIFY OFF

CREATE USER practice IDENTIFIED BY "&practice_password" QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE VIEW,
      CREATE PROCEDURE, CREATE TRIGGER TO practice;
@@grant_plan_access.sql practice
