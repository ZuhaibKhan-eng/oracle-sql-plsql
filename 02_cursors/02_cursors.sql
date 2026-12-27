--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 02 - Cursors
-- DESCRIPTION  : Reading query results row by row, in bulk, and as a result set.
-- RUN AFTER    : install.sql
--------------------------------------------------------------------------------
/*
A cursor is a pointer to the result of a query.
  Implicit  : Oracle opens it for you (SELECT INTO, INSERT, UPDATE, DELETE)
  Explicit  : you name it, OPEN it, FETCH from it and CLOSE it
  FOR loop  : opens, fetches and closes by itself. Use this one by default
  REF CURSOR: a cursor in a variable, so it can be passed to other code
*/
set serveroutput on
--------------------------------------------------------------------------------
--Batch 1: Implicit cursors
--------------------------------------------------------------------------------
--Task 01:
--SQL%ROWCOUNT tells how many rows the last statement changed. An UPDATE that
--matches nothing is not an error, so check the count yourself.
begin
    update products set stock_qty = stock_qty + 10 where category = 'Audio';
    dbms_output.put_line('Audio products updated : ' || sql%rowcount);

    update products set stock_qty = stock_qty + 10 where category = 'Toys';
    dbms_output.put_line('Toy products updated   : ' || sql%rowcount);

    rollback;
end;
/
--------------------------------------------------------------------------------
--Batch 2: Explicit cursors
--------------------------------------------------------------------------------
--Task 01:
--The long form, to see every step. EXIT comes straight after FETCH, otherwise the
--last row is processed twice.
declare
    cursor c_open_orders is
        select o.order_no, c.full_name
        from   orders o
        join   customers c on c.customer_id = o.customer_id
        where  o.status = 'New'
        order by o.order_no;
    v_order c_open_orders%rowtype;
begin
    open c_open_orders;
    loop
        fetch c_open_orders into v_order;
        exit when c_open_orders%notfound;
        dbms_output.put_line(c_open_orders%rowcount || '. ' || v_order.order_no
                             || ' - ' || v_order.full_name);
    end loop;
    close c_open_orders;
end;
/
--------------------------------------------------------------------------------
--Task 02:
--A cursor with a parameter, used by two nested FOR loops: each customer and
--that customer's orders.
declare
    cursor c_orders (cp_customer_id number) is
        select order_no, order_date, status
        from   orders
        where  customer_id = cp_customer_id
        order by order_date;
    v_found boolean;
begin
    for cust in (select customer_id, full_name from customers
                 where city in ('Lahore', 'Quetta') order by full_name) loop
        dbms_output.put_line(cust.full_name);
        v_found := false;

        for ord in c_orders(cust.customer_id) loop
            v_found := true;
            dbms_output.put_line('- ' || ord.order_no || '  '
                || to_char(ord.order_date, 'YYYY-MM-DD') || '  ' || ord.status);
        end loop;

        if not v_found then
            dbms_output.put_line('- no orders');
        end if;
    end loop;
end;
/
--------------------------------------------------------------------------------
--Task 03:
--FOR UPDATE locks the rows, so nobody can change them between reading and
--updating. WHERE CURRENT OF updates the row that was just fetched.
declare
    cursor c_low_stock is
        select product_name, stock_qty
        from   products
        where  stock_qty <= 5
        order by product_code
        for update of stock_qty;
    v_new_qty products.stock_qty%type;
begin
    for r in c_low_stock loop
        v_new_qty := case when r.stock_qty = 0 then 20 else r.stock_qty + 5 end;

        update products
        set    stock_qty = v_new_qty
        where  current of c_low_stock;

        dbms_output.put_line(rpad(r.product_name, 20) || r.stock_qty || ' -> ' || v_new_qty);
    end loop;

    rollback;   -- this also releases the locks
end;
/
--------------------------------------------------------------------------------
--Batch 3: Bulk fetching and result sets
--------------------------------------------------------------------------------
--Task 01 (the important one):
--BULK COLLECT fetches many rows at once, which is faster than one at a time.
--LIMIT keeps memory use small. Test COUNT and not %NOTFOUND: the last batch is
--usually not full, %NOTFOUND is already true for it, and its rows would be lost.
declare
    cursor c_items is
        select order_id, quantity * unit_price as amount
        from   order_items;
    type t_items is table of c_items%rowtype;
    v_items  t_items;
    v_batch  pls_integer := 0;
    v_total  number := 0;
begin
    open c_items;
    loop
        fetch c_items bulk collect into v_items limit 10;
        exit when v_items.count = 0;
        v_batch := v_batch + 1;

        for i in 1 .. v_items.count loop
            v_total := v_total + v_items(i).amount;
        end loop;
        dbms_output.put_line('Batch ' || v_batch || ': ' || v_items.count || ' rows');
    end loop;
    close c_items;

    dbms_output.put_line('Total of all orders: ' || to_char(v_total, 'FM999,999,999'));
end;
/
--------------------------------------------------------------------------------
--Task 02:
--A REF CURSOR lets one piece of code open a query and another read it. This is
--how a procedure gives rows to an application. The value is passed with USING
--and never joined into the text, which prevents SQL injection.
declare
    v_result sys_refcursor;
    v_name   products.product_name%type;
    v_price  products.unit_price%type;

    function products_by (p_column in varchar2, p_value in varchar2)
    return sys_refcursor
    is
        v_cursor sys_refcursor;
    begin
        -- A column name cannot be a bind variable, so allow only known names
        if p_column not in ('category', 'product_code') then
            raise_application_error(-20011, 'Cannot search by ' || p_column);
        end if;

        open v_cursor for
            'select product_name, unit_price from products where ' || p_column
            || ' = :value order by unit_price' using p_value;
        return v_cursor;
    end products_by;
begin
    v_result := products_by('category', 'Audio');
    loop
        fetch v_result into v_name, v_price;
        exit when v_result%notfound;
        dbms_output.put_line(rpad(v_name, 20) || v_price);
    end loop;
    close v_result;
end;
/
--------------------------------------------------------------------------------
-- END OF MODULE 02
--------------------------------------------------------------------------------
