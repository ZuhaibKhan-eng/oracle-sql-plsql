--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 01 - PL/SQL Basics
-- DESCRIPTION  : Blocks, variables, decisions, loops and collections.
-- RUN AFTER    : install.sql
--------------------------------------------------------------------------------
/*
A PL/SQL block has up to three parts:
  DECLARE    variables (optional)
  BEGIN      the work
  EXCEPTION  what to do when something fails (optional, see module 03)
  END;
The slash on its own line runs the block.
*/
set serveroutput on
--------------------------------------------------------------------------------
--Batch 1: Variables
--------------------------------------------------------------------------------
--Task 01:
--Read one product. %TYPE copies the data type of a column, so the block still
--works if the column is made longer later.
declare
    v_name   products.product_name%type;
    v_price  products.unit_price%type;
    c_tax    constant number := 0.18;
begin
    select product_name, unit_price
    into   v_name, v_price
    from   products
    where  product_code = 'KB-01';

    dbms_output.put_line(v_name || ': ' || v_price || ', with tax ' || v_price * (1 + c_tax));
end;
/
--------------------------------------------------------------------------------
--Task 02:
--%ROWTYPE holds a whole row.
declare
    v_customer customers%rowtype;
begin
    select * into v_customer from customers where email = 'sana.tariq@example.com';
    dbms_output.put_line(v_customer.full_name || ' lives in ' || v_customer.city);
end;
/
--------------------------------------------------------------------------------
--Task 03:
--NULL is not equal to anything, not even another NULL. An IF that compares with
--NULL is never true, so it goes to ELSE.
declare
    v_discount number;
begin
    if v_discount = 0 then
        dbms_output.put_line('Discount is zero');
    elsif v_discount <> 0 then
        dbms_output.put_line('Discount is not zero');
    else
        dbms_output.put_line('Discount is unknown (NULL)');
    end if;

    dbms_output.put_line('With NVL: ' || nvl(v_discount, 0));
end;
/
--------------------------------------------------------------------------------
--Batch 2: Decisions and loops
--------------------------------------------------------------------------------
--Task 01:
--CASE picks one value. The first true condition wins, so the order matters.
begin
    for r in (select product_name, stock_qty from products order by stock_qty, product_name) loop
        dbms_output.put_line(rpad(r.product_name, 22) || lpad(r.stock_qty, 4) || '  '
            || case
                   when r.stock_qty = 0  then 'Out of stock'
                   when r.stock_qty <= 5 then 'Low'
                   else 'OK'
               end);
    end loop;
end;
/
--------------------------------------------------------------------------------
--Task 02:
--The three loops. Use FOR when the number of rounds is known, WHILE when a
--condition decides, and a basic LOOP when the exit is in the middle.
declare
    v_balance number := 100000;
    v_months  pls_integer := 0;
    v_number  pls_integer := 0;
begin
    for i in reverse 1 .. 3 loop
        dbms_output.put_line('FOR   : ' || i);
    end loop;

    while v_balance > 0 loop
        v_balance := v_balance - 30000;
        v_months  := v_months + 1;
    end loop;
    dbms_output.put_line('WHILE : paid off in ' || v_months || ' months');

    loop
        v_number := v_number + 1;
        continue when mod(v_number, 2) = 0;   -- skip even numbers
        exit when v_number > 5;
        dbms_output.put_line('LOOP  : ' || v_number);
    end loop;
end;
/
--------------------------------------------------------------------------------
--Batch 3: Collections
--------------------------------------------------------------------------------
--Task 01:
--An associative array is a list in memory with a key. Here the key is the city.
--FIRST and NEXT walk through the keys in order.
declare
    type t_counts is table of pls_integer index by varchar2(30);
    v_counts t_counts;
    v_city   varchar2(30);
begin
    for r in (select city from customers) loop
        if v_counts.exists(r.city) then
            v_counts(r.city) := v_counts(r.city) + 1;
        else
            v_counts(r.city) := 1;
        end if;
    end loop;

    v_city := v_counts.first;
    while v_city is not null loop
        dbms_output.put_line(rpad(v_city, 12) || v_counts(v_city));
        v_city := v_counts.next(v_city);
    end loop;
end;
/
--The same answer in SQL. When SQL can do the work alone, prefer it.
select city, count(*) as customers
from customers
group by city
order by city;
--------------------------------------------------------------------------------
--Task 02 (the important one):
--Put the logic in a function, so other code can use it.
create or replace function order_total (p_order_no in orders.order_no%type)
return number
is
    v_total number;
begin
    select sum(i.quantity * i.unit_price)
    into   v_total
    from   orders o
    join   order_items i on i.order_id = o.order_id
    where  o.order_no = p_order_no;

    return v_total;   -- NULL when the order does not exist, because SUM found no rows
end order_total;
/
show errors

select order_no, status, order_total(order_no) as total
from orders
where order_date >= date '2026-06-01'
order by order_no;
--------------------------------------------------------------------------------
-- END OF MODULE 01
--------------------------------------------------------------------------------
