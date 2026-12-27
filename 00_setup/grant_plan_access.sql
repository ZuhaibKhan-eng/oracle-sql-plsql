--------------------------------------------------------------------------------
-- Lets a user read execution plans and session statistics (module 06, exercise 12).
-- create_user.sql runs this. Run it yourself only for a user you already have:
--   as SYS:  @00_setup/grant_plan_access.sql your_user
--------------------------------------------------------------------------------
SET VERIFY OFF
GRANT SELECT_CATALOG_ROLE TO &1;
