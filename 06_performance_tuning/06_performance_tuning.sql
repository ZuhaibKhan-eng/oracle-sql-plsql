--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 06 - Performance Tuning
-- DESCRIPTION  : Measure first, then change one thing and measure again.
-- RUN AFTER    : install.sql. The user needs 00_setup/grant_plan_access.sql
--------------------------------------------------------------------------------
/*
How to read the plans below:
  A-Rows  : rows the step really returned (E-Rows is Oracle's guess)
  Buffers : blocks read. This is the number to bring down. Unlike the time, it
            hardly changes when you run the query again
  TABLE ACCESS FULL : reads the whole table
  INDEX RANGE SCAN  : reads only the matching part of an index

SERVEROUTPUT is off while plans are shown. If it is on, SQL*Plus runs a hidden
statement after yours, and DISPLAY_CURSOR shows that one instead.
STATEMENTCACHE keeps your last statements open, so Oracle does not remove a plan
from memory before it is shown.
*/
--------------------------------------------------------------------------------
--Batch 1: Setup
--------------------------------------------------------------------------------
--Task 01:
--Create a table with 200,000 orders. The shop tables are too small to measure.
--The rows are stored in date order, like real orders that arrive one after another.
begin
    execute immediate 'drop table perf_orders purge';
exception
    when others then
        if sqlcode <> -942 then raise; end if;   -- -942: it did not exist yet
end;
/

create table perf_orders as
select level as order_id,
       mod(level * 7919, 5000) + 1 as customer_id,
       date '2024-01-01' + (level - 1) * 900 / 200000 as order_date,
       case when mod(level, 100) = 0 then 'New' else 'Shipped' end as status,
       500 + mod(level * 31, 20000) as amount
from dual
connect by level <= 200000;

alter table perf_orders add constraint pk_perf_orders primary key (order_id);
exec dbms_stats.gather_table_stats(user, 'PERF_ORDERS')
--------------------------------------------------------------------------------
--Batch 2: Indexes
--------------------------------------------------------------------------------
set serveroutput off
set statementcache 20
--------------------------------------------------------------------------------
--Task 01 (the important one):
--Find the 40 orders of one customer, before and after adding an index.
select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders where customer_id = 1234;
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

create index ix_perf_customer on perf_orders (customer_id);

select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders where customer_id = 1234;
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));
--------------------------------------------------------------------------------
--Task 02:
--An index is not always better. This query needs almost every row, so Oracle
--ignores the index and is right to do so.
select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders where customer_id > 100;
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));
--------------------------------------------------------------------------------
--Task 03:
--A function around the column hides it from a normal index. Compare the column
--itself with a range, and the index can be used. Both queries return the same.
create index ix_perf_date on perf_orders (order_date);

select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders where trunc(order_date) = date '2025-03-15';
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders
where order_date >= date '2025-03-15' and order_date < date '2025-03-16';
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));
--------------------------------------------------------------------------------
--Task 04:
--In a composite index, put the column compared with = first and the range second.
--With AMOUNT at the end, the index holds everything the query needs, so Oracle
--does not read the table at all.
create index ix_perf_cust_date on perf_orders (customer_id, order_date, amount);

select /*+ gather_plan_statistics */ count(*) as orders, sum(amount) as total
from perf_orders
where customer_id = 1234 and order_date >= date '2025-01-01';
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

--The new index starts with CUSTOMER_ID, so it also does the work of the first one.
--Every index slows down INSERT, so remove the one that is not needed.
drop index ix_perf_customer;
--------------------------------------------------------------------------------
--Batch 3: PL/SQL
--------------------------------------------------------------------------------
set serveroutput on
--------------------------------------------------------------------------------
--Task 01:
--Three ways to update the same 20,000 rows. A loop goes from PL/SQL to SQL and
--back for every row, and each trip costs CPU. This shows CPU time and not the
--time on the clock, because writing to disk can take longer than the work itself.
--AMOUNT is in the last index, and updating the index would hide the difference.
drop index ix_perf_cust_date;

declare
    type t_ids is table of perf_orders.order_id%type;
    v_ids        t_ids;
    v_start      number;
    v_statements number;

    function statements_run return number is
        v_value number;
    begin
        select s.value into v_value
        from   v$mystat s
        join   v$statname n on n.statistic# = s.statistic#
        where  n.name = 'execute count';
        return v_value;
    end statements_run;

    procedure start_measuring is
    begin
        v_statements := statements_run;
        v_start      := dbms_utility.get_cpu_time;
    end start_measuring;

    procedure report (p_label in varchar2) is
        v_cpu number := (dbms_utility.get_cpu_time - v_start) / 100;
    begin
        dbms_output.put_line(rpad(p_label, 26) || to_char(v_cpu, 'FM990.00') || ' CPU seconds, about '
            || (statements_run - v_statements) || ' statements');
        rollback;
    end report;
begin
    start_measuring;
    for r in (select order_id from perf_orders where order_id <= 20000) loop
        update perf_orders set amount = amount + 1 where order_id = r.order_id;
    end loop;
    report('Row by row');

    start_measuring;
    select order_id bulk collect into v_ids from perf_orders where order_id <= 20000;
    forall i in 1 .. v_ids.count
        update perf_orders set amount = amount + 1 where order_id = v_ids(i);
    report('BULK COLLECT and FORALL');

    start_measuring;
    update perf_orders set amount = amount + 1 where order_id <= 20000;
    report('One UPDATE statement');
end;
/
--------------------------------------------------------------------------------
--Task 02:
--Bind variables. When the value is part of the text, every statement is new and
--Oracle must build a plan for each one (a hard parse). With a bind variable, one
--plan is used again and again. It is also safe from SQL injection.
declare
    v_amount perf_orders.amount%type;
    v_start  number;
    v_parses number;

    function hard_parses return number is
        v_value number;
    begin
        select s.value into v_value
        from   v$mystat s
        join   v$statname n on n.statistic# = s.statistic#
        where  n.name = 'parse count (hard)';
        return v_value;
    end hard_parses;

    procedure report (p_label in varchar2) is
    begin
        dbms_output.put_line(rpad(p_label, 16) || lpad(hard_parses - v_parses, 6) || ' hard parses, '
            || to_char((dbms_utility.get_time - v_start) / 100, 'FM990.00') || ' seconds');
    end report;
begin
    v_parses := hard_parses;
    v_start  := dbms_utility.get_time;
    for i in 1 .. 500 loop
        -- The comment makes the text new on every run, so an old plan is not reused
        execute immediate 'select /* ' || v_start || ' */ amount from perf_orders where order_id = ' || i
            into v_amount;
    end loop;
    report('Value in text');

    v_parses := hard_parses;
    v_start  := dbms_utility.get_time;
    for i in 1 .. 500 loop
        execute immediate 'select amount from perf_orders where order_id = :id'
            into v_amount using i;
    end loop;
    report('Bind variable');
end;
/
--------------------------------------------------------------------------------
-- END OF MODULE 06
--------------------------------------------------------------------------------
