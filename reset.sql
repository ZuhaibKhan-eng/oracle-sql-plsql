--------------------------------------------------------------------------------
-- WARNING: deletes everything this repository creates: the shop tables, all their
-- data, and the modules' and exercises' code, including your own answers in the
-- database. Your answer file is not touched. Run install.sql afterwards.
--------------------------------------------------------------------------------
SET SERVEROUTPUT ON

DECLARE
    PROCEDURE drop_object (p_sql VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
    EXCEPTION
        WHEN OTHERS THEN
            -- -942: no such table, -2289: no such sequence, -4043: no such code
            IF SQLCODE NOT IN (-942, -2289, -4043) THEN
                RAISE;
            END IF;
    END drop_object;
BEGIN
    FOR c IN (
        SELECT column_value AS name
        FROM   TABLE(sys.odcivarchar2list(
                   'PACKAGE order_pkg', 'PROCEDURE log_error', 'FUNCTION order_total',
                   'FUNCTION ex01_price_band', 'FUNCTION ex02_stock_value',
                   'FUNCTION ex03_order_list', 'PROCEDURE ex04_restock',
                   'FUNCTION ex05_customer_city', 'PROCEDURE ex06_change_price',
                   'PACKAGE ex07_cart_pkg', 'PACKAGE ex08_discount_pkg',
                   'PROCEDURE ex12_apply_discount'))
    ) LOOP
        drop_object('DROP ' || c.name);
    END LOOP;

    -- Child tables first. Triggers and indexes go with their table
    FOR t IN (
        SELECT column_value AS name
        FROM   TABLE(sys.odcivarchar2list(
                   'PERF_ORDERS', 'ORDER_STATUS_LOG', 'PRICE_HISTORY', 'ERROR_LOG',
                   'ORDER_ITEMS', 'ORDERS', 'PRODUCTS', 'CUSTOMERS'))
    ) LOOP
        drop_object('DROP TABLE ' || t.name || ' CASCADE CONSTRAINTS PURGE');
    END LOOP;

    drop_object('DROP SEQUENCE order_no_seq');
    DBMS_OUTPUT.PUT_LINE('All practice objects removed.');
END;
/
