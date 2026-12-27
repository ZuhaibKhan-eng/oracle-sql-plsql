--------------------------------------------------------------------------------
-- Creates the online shop tables and loads the sample data.
-- Run from the repository's root folder, in an empty schema.
-- To start again, run reset.sql first.
--------------------------------------------------------------------------------
SET DEFINE OFF
SET SQLBLANKLINES ON
SET FEEDBACK OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

PROMPT Creating tables...
@@00_setup/01_create_tables.sql
PROMPT Loading sample data...
@@00_setup/02_insert_data.sql

WHENEVER SQLERROR CONTINUE
SET FEEDBACK ON

SELECT 'CUSTOMERS' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'PRODUCTS',    COUNT(*) FROM products
UNION ALL SELECT 'ORDERS',      COUNT(*) FROM orders
UNION ALL SELECT 'ORDER_ITEMS', COUNT(*) FROM order_items;

PROMPT Install complete.
