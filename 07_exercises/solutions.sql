--------------------------------------------------------------------------------
-- One possible solution for each exercise. Try them yourself first.
-- Yours can look different: if check.sql says PASS, it works.
-- Running this file replaces your own answers in the database, not in your file.
--------------------------------------------------------------------------------
set sqlblanklines on
set define off
--------------------------------------------------------------------------------
--Exercise 01: Price band
--NULL must be tested first. NULL < 5000 is not true, so it would reach ELSE.
--------------------------------------------------------------------------------
create or replace function ex01_price_band (p_price in number)
return varchar2
is
begin
    return case
        when p_price is null then null
        when p_price < 5000  then 'Budget'
        when p_price < 50000 then 'Standard'
        else 'Premium'
    end;
end ex01_price_band;
/
show errors
--------------------------------------------------------------------------------
--Exercise 02: Stock value of a category
--SUM over no rows returns one row with NULL, not NO_DATA_FOUND, so NVL is enough.
--------------------------------------------------------------------------------
create or replace function ex02_stock_value (p_category in varchar2)
return number
is
    v_value number;
begin
    select nvl(sum(unit_price * stock_qty), 0)
    into   v_value
    from   products
    where  category = p_category;

    return v_value;
end ex02_stock_value;
/
show errors
--------------------------------------------------------------------------------
--Exercise 03: Order list
--------------------------------------------------------------------------------
create or replace function ex03_order_list (p_email in varchar2)
return varchar2
is
    v_list varchar2(4000);
begin
    for r in (
        select o.order_no
        from   orders o
        join   customers c on c.customer_id = o.customer_id
        where  c.email = p_email
        order by o.order_date, o.order_no
    ) loop
        v_list := v_list || case when v_list is not null then ', ' end || r.order_no;
    end loop;

    return v_list;
end ex03_order_list;
/
show errors
--------------------------------------------------------------------------------
--Exercise 04: Restock low products
--------------------------------------------------------------------------------
create or replace procedure ex04_restock (
    p_min     in  number,
    p_add     in  number,
    p_updated out number
)
is
    cursor c_low is
        select stock_qty from products where stock_qty < p_min for update of stock_qty;
begin
    p_updated := 0;
    for r in c_low loop
        update products set stock_qty = stock_qty + p_add where current of c_low;
        p_updated := p_updated + 1;
    end loop;
end ex04_restock;
/
show errors
--------------------------------------------------------------------------------
--Exercise 05: Customer city
--WHEN OTHERS would also hide real problems, so only NO_DATA_FOUND is caught.
--------------------------------------------------------------------------------
create or replace function ex05_customer_city (p_email in varchar2)
return varchar2
is
    v_city customers.city%type;
begin
    select city into v_city from customers where email = p_email;
    return v_city;
exception
    when no_data_found then
        return 'Unknown';
end ex05_customer_city;
/
show errors
--------------------------------------------------------------------------------
--Exercise 06: Change a price
--An UPDATE that finds nothing raises no error, so SQL%ROWCOUNT does the check.
--------------------------------------------------------------------------------
create or replace procedure ex06_change_price (
    p_code  in varchar2,
    p_price in number
)
is
begin
    if p_price is null or p_price <= 0 then
        raise_application_error(-20302, 'The price must be above 0');
    end if;

    update products set unit_price = p_price where product_code = p_code;

    if sql%rowcount = 0 then
        raise_application_error(-20301, 'Product not found: ' || p_code);
    end if;
end ex06_change_price;
/
show errors
--------------------------------------------------------------------------------
--Exercise 07: Shopping cart package
--The product code is the key of the array, so each product is stored once.
--------------------------------------------------------------------------------
create or replace package ex07_cart_pkg as
    procedure add_item (p_code in varchar2, p_quantity in number);
    function quantity_of (p_code in varchar2) return number;
    function item_count return number;
    procedure clear_cart;
end ex07_cart_pkg;
/
show errors

create or replace package body ex07_cart_pkg as

    type t_cart is table of number index by varchar2(10);
    g_cart t_cart;

    procedure add_item (p_code in varchar2, p_quantity in number) is
    begin
        g_cart(p_code) := quantity_of(p_code) + p_quantity;
    end add_item;

    function quantity_of (p_code in varchar2) return number is
    begin
        return case when g_cart.exists(p_code) then g_cart(p_code) else 0 end;
    end quantity_of;

    function item_count return number is
    begin
        return g_cart.count;
    end item_count;

    procedure clear_cart is
    begin
        g_cart.delete;
    end clear_cart;

end ex07_cart_pkg;
/
show errors
--------------------------------------------------------------------------------
--Exercise 08: Overloaded net price
--The second version calls the first, so the formula exists only once.
--------------------------------------------------------------------------------
create or replace package ex08_discount_pkg as
    function net_price (p_price in number, p_percent in number) return number;
    function net_price (p_code in varchar2, p_percent in number) return number;
end ex08_discount_pkg;
/
show errors

create or replace package body ex08_discount_pkg as

    function net_price (p_price in number, p_percent in number) return number is
    begin
        return round(p_price * (1 - p_percent / 100), 2);
    end net_price;

    function net_price (p_code in varchar2, p_percent in number) return number is
        v_price products.unit_price%type;
    begin
        select unit_price into v_price from products where product_code = p_code;
        return net_price(v_price, p_percent);
    end net_price;

end ex08_discount_pkg;
/
show errors
--------------------------------------------------------------------------------
--Exercise 09: Stock limit per category
--Reading PRODUCTS in a row trigger gives ORA-04091. The check needs no row
--values, so an AFTER STATEMENT trigger that checks every category is enough here.
--------------------------------------------------------------------------------
create or replace trigger ex09_stock_limit
after insert or update of stock_qty, category on products
begin
    for r in (select category, sum(stock_qty) as total
              from products group by category having sum(stock_qty) > 100) loop
        raise_application_error(-20303, r.category || ' would have ' || r.total
            || ' units. The limit is 100');
    end loop;
end ex09_stock_limit;
/
show errors
--------------------------------------------------------------------------------
--Exercise 10: Log status changes
--------------------------------------------------------------------------------
create or replace trigger ex10_status_log
for update of status on orders
compound trigger

    type t_log is table of order_status_log%rowtype index by pls_integer;
    g_log t_log;

    after each row is
        n constant pls_integer := g_log.count + 1;
    begin
        if :new.status <> :old.status then
            g_log(n).order_id   := :old.order_id;
            g_log(n).old_status := :old.status;
            g_log(n).new_status := :new.status;
            g_log(n).changed_at := systimestamp;
        end if;
    end after each row;

    after statement is
    begin
        forall i in 1 .. g_log.count
            insert into order_status_log values g_log(i);
    end after statement;

end ex10_status_log;
/
show errors
--------------------------------------------------------------------------------
--Exercise 11: Index-only query
--STATUS is compared with = so it goes first, then the date range. AMOUNT is only
--there so that Oracle does not need the table.
--------------------------------------------------------------------------------
create index ex11_new_orders_ix on perf_orders (status, order_date, amount);
--------------------------------------------------------------------------------
--Exercise 12: Fast discount
--One UPDATE does it. When you need PL/SQL logic for each row, use FORALL.
--------------------------------------------------------------------------------
create or replace procedure ex12_apply_discount (
    p_first_customer in number,
    p_last_customer  in number,
    p_percent        in number
)
is
begin
    update perf_orders
    set    amount = round(amount * (1 - p_percent / 100), 2)
    where  customer_id between p_first_customer and p_last_customer;
end ex12_apply_discount;
/
show errors
