--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 05 - Compound Triggers
-- DESCRIPTION  : The mutating table error, and two problems that a compound
--                trigger solves.
-- RUN AFTER    : install.sql
--------------------------------------------------------------------------------
/*
A compound trigger has up to four timing points that share variables:
  BEFORE STATEMENT, BEFORE EACH ROW, AFTER EACH ROW, AFTER STATEMENT
The variables start fresh for every statement.

Error raised by this module:
  -20031 unpaid orders are above the customer's credit limit
*/
set serveroutput on
--------------------------------------------------------------------------------
--Batch 1: The problem
--------------------------------------------------------------------------------
--Task 01:
--A row trigger cannot read the table that is changing, because the table is
--halfway through the change. Oracle stops with ORA-04091.
create or replace trigger trg_items_wrong
after update on order_items
for each row
declare
    v_total number;
begin
    select sum(quantity * unit_price) into v_total
    from   order_items
    where  order_id = :new.order_id;
end trg_items_wrong;
/
show errors

begin
    update order_items set quantity = quantity + 1;
    dbms_output.put_line('NOT BLOCKED');
    rollback;
exception
    when others then
        dbms_output.put_line(substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
end;
/

drop trigger trg_items_wrong;
--------------------------------------------------------------------------------
--Batch 2: Checking a rule across rows
--------------------------------------------------------------------------------
--Task 01 (the important one):
--A customer's unpaid orders may not go above the credit limit. Remember the
--orders row by row, then check each one once, when the table is stable again.
--It checks changes to order lines only, not a lower limit or a reopened order.
create or replace trigger trg_items_credit_limit
for insert or update on order_items
compound trigger

    type t_orders is table of boolean index by pls_integer;
    g_orders t_orders;

    after each row is
    begin
        g_orders(:new.order_id) := true;
    end after each row;

    after statement is
        v_order_id pls_integer := g_orders.first;
        v_customer customers%rowtype;
        v_unpaid   number;
    begin
        while v_order_id is not null loop
            -- The lock makes a second session wait, so two orders placed at the
            -- same time cannot both use the same credit
            select c.* into v_customer
            from   customers c
            where  c.customer_id = (select o.customer_id from orders o
                                    where o.order_id = v_order_id)
            for update;

            select nvl(sum(i.quantity * i.unit_price), 0)
            into   v_unpaid
            from   orders o
            join   order_items i on i.order_id = o.order_id
            where  o.customer_id = v_customer.customer_id
            and    o.status = 'New';

            if v_unpaid > v_customer.credit_limit then
                raise_application_error(-20031, v_customer.full_name || ' would owe '
                    || v_unpaid || '. The credit limit is ' || v_customer.credit_limit);
            end if;

            v_order_id := g_orders.next(v_order_id);
        end loop;
    end after statement;

end trg_items_credit_limit;
/
show errors
--------------------------------------------------------------------------------
--Task 02:
--Usman already owes 40,500 with a limit of 50,000. A mouse (3,200) fits, but a
--speaker (9,800) does not.
declare
    procedure try_add (p_code in varchar2) is
    begin
        insert into order_items (order_id, product_id, quantity, unit_price)
        select o.order_id, p.product_id, 1, p.unit_price
        from   orders o cross join products p
        where  o.order_no = 'ORD-1019'
        and    p.product_code = p_code;
        dbms_output.put_line('Added ' || p_code);
    exception
        when others then
            dbms_output.put_line(substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
    end try_add;
begin
    try_add('MS-01');
    rollback;
    try_add('SP-01');
    rollback;
end;
/
--------------------------------------------------------------------------------
--Batch 3: Saving history in bulk
--------------------------------------------------------------------------------
--Task 01:
--Record every price change. A row trigger would run one INSERT per row. This one
--collects the rows and writes them with a single FORALL.
create or replace trigger trg_products_price_history
for update of unit_price on products
compound trigger

    type t_history is table of price_history%rowtype index by pls_integer;
    g_history t_history;

    after each row is
        n constant pls_integer := g_history.count + 1;
    begin
        if :new.unit_price <> :old.unit_price then
            g_history(n).product_id := :old.product_id;
            g_history(n).old_price  := :old.unit_price;
            g_history(n).new_price  := :new.unit_price;
            g_history(n).changed_at := systimestamp;
        end if;
    end after each row;

    after statement is
    begin
        forall i in 1 .. g_history.count
            insert into price_history values g_history(i);
    end after statement;

end trg_products_price_history;
/
show errors
--------------------------------------------------------------------------------
--Task 02:
--Raise all audio prices by 10 percent and look at the history. Setting a price
--to the value it already has is not a change, so it is not recorded.
update products set unit_price = unit_price * 1.10 where category = 'Audio';
update products set unit_price = unit_price where category = 'Furniture';

select p.product_name, h.old_price, h.new_price
from price_history h
join products p on p.product_id = h.product_id
order by p.product_name;

rollback;
--------------------------------------------------------------------------------
-- END OF MODULE 05
--------------------------------------------------------------------------------
