--------------------------------------------------------------------------------
-- Runs modules 01 to 06 in order. Run install.sql first. Safe to run again.
--------------------------------------------------------------------------------
SET DEFINE OFF
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 150
SET PAGESIZE 100
SET TAB OFF

PROMPT ===== Module 01: PL/SQL basics =====
@@01_plsql_basics/01_plsql_basics.sql
PROMPT ===== Module 02: Cursors =====
@@02_cursors/02_cursors.sql
PROMPT ===== Module 03: Exception handling =====
@@03_exception_handling/03_exception_handling.sql
PROMPT ===== Module 04: Packages =====
@@04_packages/04_packages.sql
PROMPT ===== Module 05: Compound triggers =====
@@05_compound_triggers/05_compound_triggers.sql
PROMPT ===== Module 06: Performance tuning =====
@@06_performance_tuning/06_performance_tuning.sql
