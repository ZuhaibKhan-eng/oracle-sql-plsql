--------------------------------------------------------------------------------
-- Checks your answers to the exercises. Run it as often as you like.
-- It undoes its own test changes. Commit or roll back your own work first.
-- Your code is called with EXECUTE IMMEDIATE, so this script also runs when some
-- exercises do not exist yet.
--------------------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF

-- A COMMIT inside an answer would make the test changes permanent, so block it
ALTER SESSION DISABLE COMMIT IN PROCEDURE;

DECLARE
    e_failed exception;
    v_reason varchar2(400);
    v_passed pls_integer := 0;

    -- Stops the current exercise with a reason when the condition is not true
    PROCEDURE expect (p_ok IN BOOLEAN, p_reason IN VARCHAR2) IS
    BEGIN
        IF p_ok IS NULL OR NOT p_ok THEN
            v_reason := p_reason;
            RAISE e_failed;
        END IF;
    END expect;

    -- Runs a statement that must fail with this error number
    PROCEDURE expect_error (p_sql IN VARCHAR2, p_code IN NUMBER, p_reason IN VARCHAR2) IS
        v_code NUMBER := 0;
    BEGIN
        BEGIN
            EXECUTE IMMEDIATE p_sql;
        EXCEPTION
            WHEN OTHERS THEN v_code := SQLCODE;
        END;
        expect(v_code = p_code, p_reason || ': expected ORA' || p_code || ', got '
            || CASE WHEN v_code = 0 THEN 'no error' ELSE 'ORA' || v_code END);
    END expect_error;

    FUNCTION get_text (p_sql IN VARCHAR2) RETURN VARCHAR2 IS
        v_value VARCHAR2(4000);
    BEGIN
        EXECUTE IMMEDIATE p_sql INTO v_value;
        RETURN v_value;
    END get_text;

    FUNCTION get_number (p_sql IN VARCHAR2) RETURN NUMBER IS
        v_value NUMBER;
    BEGIN
        EXECUTE IMMEDIATE p_sql INTO v_value;
        RETURN v_value;
    END get_number;

    FUNCTION executions RETURN NUMBER IS
    BEGIN
        RETURN get_number('select s.value from v$mystat s join v$statname n '
            || 'on n.statistic# = s.statistic# where n.name = ''execute count''');
    END executions;

    PROCEDURE check_01 IS
    BEGIN
        expect(get_text('select ex01_price_band(4999.99) from dual') = 'Budget', '4,999.99 should be Budget');
        expect(get_text('select ex01_price_band(5000) from dual') = 'Standard', '5,000 should be Standard');
        expect(get_text('select ex01_price_band(50000) from dual') = 'Premium', '50,000 should be Premium');
        expect(get_text('select ex01_price_band(null) from dual') IS NULL, 'a NULL price should return NULL');
    END check_01;

    PROCEDURE check_02 IS
    BEGIN
        FOR r IN (SELECT category, SUM(unit_price * stock_qty) AS total FROM products GROUP BY category) LOOP
            expect(get_number('select ex02_stock_value(''' || r.category || ''') from dual') = r.total,
                   r.category || ' should be ' || r.total);
        END LOOP;
        expect(get_number('select ex02_stock_value(''Toys'') from dual') = 0, 'an unknown category should return 0');
    END check_02;

    PROCEDURE check_03 IS
    BEGIN
        expect(get_text('select ex03_order_list(''omar.farooq@example.com'') from dual') IS NULL,
               'a customer with no orders should return NULL');
        -- An old order with a high number shows whether the list is sorted by date
        INSERT INTO orders (order_no, customer_id, order_date, status)
        SELECT 'ORD-9001', customer_id, DATE '2020-01-01', 'Shipped'
        FROM   customers WHERE email = 'nida.iqbal@example.com';
        FOR r IN (SELECT c.email,
                         LISTAGG(o.order_no, ', ') WITHIN GROUP (ORDER BY o.order_date, o.order_no) AS list
                  FROM orders o JOIN customers c ON c.customer_id = o.customer_id GROUP BY c.email) LOOP
            expect(get_text('select ex03_order_list(''' || r.email || ''') from dual') = r.list,
                   r.email || ' should be ' || r.list);
        END LOOP;
    END check_03;

    PROCEDURE check_04 IS
        v_updated NUMBER;
        v_before  NUMBER;
        v_after   NUMBER;
        v_low     NUMBER;
    BEGIN
        SELECT SUM(stock_qty), COUNT(CASE WHEN stock_qty < 5 THEN 1 END) INTO v_before, v_low FROM products;
        EXECUTE IMMEDIATE 'begin ex04_restock(5, 4, :n); end;' USING OUT v_updated;
        SELECT SUM(stock_qty) INTO v_after FROM products;
        expect(v_updated = v_low, 'p_updated should be ' || v_low || ', got ' || NVL(TO_CHAR(v_updated), 'NULL'));
        expect(v_after = v_before + v_low * 4, 'the wrong amount of stock was added');
        EXECUTE IMMEDIATE 'begin ex04_restock(0, 4, :n); end;' USING OUT v_updated;
        expect(v_updated = 0, 'p_updated should be 0 when no product is low');
    END check_04;

    PROCEDURE check_05 IS
    BEGIN
        expect(get_text('select ex05_customer_city(''hira.shah@example.com'') from dual') = 'Peshawar',
               'Hira Shah lives in Peshawar');
        expect(get_text('select ex05_customer_city(''nobody@example.com'') from dual') = 'Unknown',
               'an unknown customer should return Unknown');
    END check_05;

    PROCEDURE check_06 IS
    BEGIN
        EXECUTE IMMEDIATE 'begin ex06_change_price(''KB-01'', 8800); end;';
        expect(get_number('select unit_price from products where product_code = ''KB-01''') = 8800,
               'the price was not changed');
        expect_error('begin ex06_change_price(''XX-99'', 100); end;', -20301, 'unknown product');
        expect_error('begin ex06_change_price(''KB-01'', 0); end;', -20302, 'price 0');
        expect_error('begin ex06_change_price(''KB-01'', null); end;', -20302, 'price NULL');
    END check_06;

    PROCEDURE check_07 IS
    BEGIN
        EXECUTE IMMEDIATE 'begin ex07_cart_pkg.clear_cart; ex07_cart_pkg.add_item(''KB-01'', 1);
            ex07_cart_pkg.add_item(''MS-01'', 2); ex07_cart_pkg.add_item(''KB-01'', 3); end;';
        expect(get_number('select ex07_cart_pkg.quantity_of(''KB-01'') from dual') = 4, 'KB-01 added as 1 and 3 should be 4');
        expect(get_number('select ex07_cart_pkg.quantity_of(''HD-01'') from dual') = 0, 'a product not in the cart should be 0');
        expect(get_number('select ex07_cart_pkg.item_count from dual') = 2, 'item_count should be 2');
        EXECUTE IMMEDIATE 'begin ex07_cart_pkg.clear_cart; end;';
        expect(get_number('select ex07_cart_pkg.item_count from dual') = 0, 'the cart should be empty after clear_cart');
    END check_07;

    PROCEDURE check_08 IS
    BEGIN
        expect(get_number('select ex08_discount_pkg.net_price(999.99, 15) from dual') = 849.99, '999.99 less 15% should be 849.99');
        expect(get_number('select ex08_discount_pkg.net_price(''KB-01'', 10) from dual') = 7650, 'KB-01 less 10% should be 7650');
    END check_08;

    PROCEDURE check_09 IS
    BEGIN
        UPDATE products SET stock_qty = 60 WHERE product_code = 'KB-01';   -- 60 + 40 + 0 = 100
        expect_error('update products set stock_qty = 61 where product_code = ''KB-01''', -20303, 'Accessories at 101');
        expect_error('update products set stock_qty = stock_qty + 30 where category = ''Audio''', -20303,
                     'Audio above 100 with several rows');
        expect_error('insert into products (product_code, product_name, category, unit_price, stock_qty)
                      values (''T-1'', ''Test'', ''Test'', 1, 101)', -20303, 'new product with 101');
    END check_09;

    PROCEDURE check_10 IS
        v_type VARCHAR2(30);
        v_paid NUMBER;
    BEGIN
        SELECT trigger_type INTO v_type FROM user_triggers WHERE trigger_name = 'EX10_STATUS_LOG';
        expect(v_type = 'COMPOUND', 'the trigger is not a compound trigger');
        SELECT COUNT(*) INTO v_paid FROM orders WHERE status = 'Paid';
        DELETE FROM order_status_log;
        UPDATE orders SET status = 'Shipped' WHERE status IN ('Paid', 'Shipped');
        expect(get_number('select count(*) from order_status_log where old_status = ''Paid'' and new_status = ''Shipped''')
               = v_paid, v_paid || ' changes from Paid to Shipped should be logged');
        expect(get_number('select count(*) from order_status_log') = v_paid,
               'orders that were already Shipped should not be logged');
    END check_10;

    PROCEDURE check_11 IS
        v_index NUMBER;
        v_table NUMBER;
    BEGIN
        DELETE FROM plan_table;
        EXECUTE IMMEDIATE 'explain plan for select order_date, amount from perf_orders
            where status = ''New'' and order_date >= date ''2026-01-01''';
        SELECT COUNT(CASE WHEN object_name = 'EX11_NEW_ORDERS_IX' AND options = 'RANGE SCAN' THEN 1 END),
               COUNT(CASE WHEN operation = 'TABLE ACCESS' THEN 1 END)
        INTO   v_index, v_table
        FROM   plan_table;
        expect(v_index > 0, 'the query does not use a range scan on your index');
        expect(v_table = 0, 'the query still reads the table');
    END check_11;

    PROCEDURE check_12 IS
        v_expected NUMBER;
        v_other    NUMBER;
        v_before   NUMBER;
        v_used     NUMBER;
        c_in       CONSTANT VARCHAR2(100) := 'select sum(amount) from perf_orders where customer_id between 1 and 50';
        c_out      CONSTANT VARCHAR2(100) := 'select sum(amount) from perf_orders where customer_id > 50';
    BEGIN
        v_expected := get_number('select sum(round(amount * 0.9, 2)) from perf_orders where customer_id between 1 and 50');
        v_other    := get_number(c_out);
        v_before   := executions;
        EXECUTE IMMEDIATE 'begin ex12_apply_discount(1, 50, 10); end;';
        v_used     := executions - v_before;
        expect(get_number(c_in) = v_expected, 'the new amounts are wrong');
        expect(get_number(c_out) = v_other, 'other customers were changed too');
        expect(v_used < 200, 'about ' || v_used || ' statements ran for 2,000 orders');
    END check_12;

    PROCEDURE run_check (p_no IN PLS_INTEGER, p_object IN VARCHAR2) IS
        v_found   PLS_INTEGER;
        v_invalid PLS_INTEGER;
        v_type    VARCHAR2(30);
        v_result  VARCHAR2(500);
    BEGIN
        SELECT COUNT(*), COUNT(CASE WHEN status <> 'VALID' THEN 1 END),
               MIN(CASE WHEN status <> 'VALID' THEN object_type END)
        INTO   v_found, v_invalid, v_type
        FROM   user_objects
        WHERE  object_name = p_object;

        IF v_found = 0 THEN
            v_result := 'NOT DONE';
        ELSIF v_invalid > 0 THEN
            v_result := 'FAIL: it has errors. Run: show errors ' || LOWER(v_type || ' ' || p_object);
        ELSE
            SAVEPOINT before_check;
            BEGIN
                CASE p_no
                    WHEN 1  THEN check_01;  WHEN 2  THEN check_02;  WHEN 3  THEN check_03;
                    WHEN 4  THEN check_04;  WHEN 5  THEN check_05;  WHEN 6  THEN check_06;
                    WHEN 7  THEN check_07;  WHEN 8  THEN check_08;  WHEN 9  THEN check_09;
                    WHEN 10 THEN check_10;  WHEN 11 THEN check_11;  WHEN 12 THEN check_12;
                END CASE;
                v_result := 'PASS';
                v_passed := v_passed + 1;
            EXCEPTION
                WHEN e_failed THEN v_result := 'FAIL: ' || v_reason;
                WHEN OTHERS   THEN
                    -- A broken trigger from exercise 9 also stops 4 and 6
                    IF p_no <> 9 AND INSTR(SQLERRM, 'EX09_STOCK_LIMIT') > 0 THEN
                        v_result := 'FAIL: your trigger from exercise 9 stopped it, so fix that first';
                    ELSE
                        v_result := 'FAIL: ' || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1);
                    END IF;
            END;
            ROLLBACK TO before_check;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Exercise ' || LPAD(p_no, 2, '0') || '  ' || v_result);
    END run_check;
BEGIN
    run_check(1,  'EX01_PRICE_BAND');
    run_check(2,  'EX02_STOCK_VALUE');
    run_check(3,  'EX03_ORDER_LIST');
    run_check(4,  'EX04_RESTOCK');
    run_check(5,  'EX05_CUSTOMER_CITY');
    run_check(6,  'EX06_CHANGE_PRICE');
    run_check(7,  'EX07_CART_PKG');
    run_check(8,  'EX08_DISCOUNT_PKG');
    run_check(9,  'EX09_STOCK_LIMIT');
    run_check(10, 'EX10_STATUS_LOG');
    run_check(11, 'EX11_NEW_ORDERS_IX');
    run_check(12, 'EX12_APPLY_DISCOUNT');
    DBMS_OUTPUT.PUT_LINE(v_passed || ' of 12 passed');
END;
/
ROLLBACK;
ALTER SESSION ENABLE COMMIT IN PROCEDURE;
SET FEEDBACK ON
