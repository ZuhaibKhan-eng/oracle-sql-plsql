--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 03 - Exception Handling
-- DESCRIPTION  : Catching, naming, raising and logging errors.
-- RUN AFTER    : install.sql
--------------------------------------------------------------------------------
/*
When a statement fails, the block stops and jumps to EXCEPTION. If no handler
matches, the error goes to the block outside, and finally to the caller.

Three rules used here:
  1. Catch only the errors you know how to handle.
  2. Never hide an error. WHEN OTHERS must log it and raise it again.
  3. Keep the block small, so you know which statement failed.
*/
set serveroutput on
--------------------------------------------------------------------------------
--Batch 1: Catching errors
--------------------------------------------------------------------------------
--Task 01:
--SELECT INTO must find exactly one row. Oracle has a name for both problems.
declare
    procedure find_customer (p_city in varchar2) is
        v_name customers.full_name%type;
    begin
        select full_name into v_name from customers where city = p_city;
        dbms_output.put_line(p_city || ': ' || v_name);
    exception
        when no_data_found then
            dbms_output.put_line(p_city || ': no customer');
        when too_many_rows then
            dbms_output.put_line(p_city || ': more than one customer');
    end find_customer;
begin
    find_customer('Multan');
    find_customer('Gilgit');
    find_customer('Lahore');
end;
/
--------------------------------------------------------------------------------
--Task 02:
--Most Oracle errors have only a number. EXCEPTION_INIT gives a number a name.
--ORA-02292 means that other rows still point to this one.
declare
    e_child_exists exception;
    pragma exception_init(e_child_exists, -2292);
begin
    delete from customers where email = 'ayesha.malik@example.com';
exception
    when e_child_exists then
        dbms_output.put_line('Cannot delete this customer: orders exist');
end;
/
--------------------------------------------------------------------------------
--Task 03:
--An error in the DECLARE part is not caught by the same block, only by the one
--outside it.
begin
    declare
        v_code varchar2(3) := 'LAP-01';   -- too long
    begin
        dbms_output.put_line(v_code);
    exception
        when others then
            dbms_output.put_line('Inner handler: never reached');
    end;
exception
    when value_error then
        dbms_output.put_line('Outer handler caught it');
end;
/
--------------------------------------------------------------------------------
--Batch 2: Raising your own errors
--------------------------------------------------------------------------------
--Task 01:
--RAISE_APPLICATION_ERROR sends your own number (-20000 to -20999) and message.
declare
    procedure change_stock (p_code in varchar2, p_change in number) is
        v_stock products.stock_qty%type;
    begin
        select stock_qty into v_stock from products where product_code = p_code for update;

        if v_stock + p_change < 0 then
            raise_application_error(-20012, p_code || ' has only ' || v_stock || ' in stock');
        end if;

        update products set stock_qty = stock_qty + p_change where product_code = p_code;
        dbms_output.put_line(p_code || ' changed by ' || p_change);
    exception
        when no_data_found then
            raise_application_error(-20013, 'Product not found: ' || p_code);
    end change_stock;

    procedure try (p_code in varchar2, p_change in number) is
    begin
        change_stock(p_code, p_change);
    exception
        when others then dbms_output.put_line(sqlerrm);   -- only to show the message
    end try;
begin
    try('DSK-01', -1);
    try('DSK-01', -5);
    try('XX-99', -1);
    rollback;
end;
/
--------------------------------------------------------------------------------
--Batch 3: Logging
--------------------------------------------------------------------------------
--Task 01:
--Save errors in a table. AUTONOMOUS_TRANSACTION gives this procedure its own
--transaction, so its COMMIT keeps the log row but does not commit the caller's work.
create or replace procedure log_error (p_source in varchar2)
is
    pragma autonomous_transaction;
    v_code    number := sqlcode;
    v_message varchar2(4000) := substr(dbms_utility.format_error_stack
                                       || dbms_utility.format_error_backtrace, 1, 4000);
begin
    insert into error_log (source_name, error_code, error_message)
    values (p_source, v_code, v_message);
    commit;
end log_error;
/
show errors
--------------------------------------------------------------------------------
--Task 02 (the important one):
--Undo the failed work, log the error, and raise it again. The price change is
--gone, but the log row stays.
declare
    v_before products.unit_price%type;
    v_after  products.unit_price%type;
    v_logged pls_integer;

    procedure update_prices is
    begin
        savepoint before_update;
        update products set unit_price = 9000 where product_code = 'KB-01';
        update products set unit_price = -1   where product_code = 'MS-01';   -- not allowed
    exception
        when others then
            log_error('update_prices');
            rollback to before_update;
            raise;
    end update_prices;
begin
    select unit_price into v_before from products where product_code = 'KB-01';

    begin
        update_prices;
    exception
        when others then
            dbms_output.put_line('The caller still sees the error: ' || sqlerrm);
    end;

    select unit_price into v_after from products where product_code = 'KB-01';
    select count(*) into v_logged from error_log where source_name = 'update_prices';
    dbms_output.put_line('Keyboard price: ' || v_before || ' before, ' || v_after || ' after');
    dbms_output.put_line('Saved in the log: ' || case when v_logged > 0 then 'yes' else 'no' end);
end;
/
--------------------------------------------------------------------------------
--Task 03:
--FORALL stops at the first bad row. SAVE EXCEPTIONS carries on, then raises
--ORA-24381 with the list of rows that failed.
declare
    type t_codes  is table of products.product_code%type;
    type t_prices is table of products.unit_price%type;
    v_codes   t_codes  := t_codes('KB-01', 'MS-01', 'HD-01', 'SP-01');
    v_prices  t_prices := t_prices(8900, 0, 12900, -5);
    e_bulk_errors exception;
    pragma exception_init(e_bulk_errors, -24381);
begin
    forall i in 1 .. v_codes.count save exceptions
        update products set unit_price = v_prices(i) where product_code = v_codes(i);
exception
    when e_bulk_errors then
        dbms_output.put_line('Rows updated: ' || sql%rowcount);
        for i in 1 .. sql%bulk_exceptions.count loop
            dbms_output.put_line('Failed: ' || v_codes(sql%bulk_exceptions(i).error_index)
                || ' - ORA-' || lpad(sql%bulk_exceptions(i).error_code, 5, '0'));
        end loop;
        rollback;
end;
/
--------------------------------------------------------------------------------
-- END OF MODULE 03
--------------------------------------------------------------------------------
