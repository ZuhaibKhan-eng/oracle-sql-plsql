--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- MODULE       : 04 - Packages
-- DESCRIPTION  : One package that places and cancels orders.
-- RUN AFTER    : install.sql
--------------------------------------------------------------------------------
/*
Specification : what other code can use (types, constants, exceptions, procedures)
Body          : how it works. Anything declared only here is private

Changing the body does not affect the code that uses the package, as long as the
specification stays the same.

The procedures do not COMMIT. The caller decides whether to keep the changes.

Errors raised by this package:
  -20021 customer not found       -20024 quantity is not a whole number above 0
  -20022 product not found        -20025 order not found
  -20023 not enough stock         -20026 order can no longer be cancelled
                                  -20027 order has no lines
*/
set serveroutput on
--------------------------------------------------------------------------------
--Batch 1: The package
--------------------------------------------------------------------------------
--Task 01:
--The specification. PLACE_ORDER exists twice with different parameters. This is
--called overloading, and Oracle picks the one that fits the call.
create or replace package order_pkg as

    type t_line is record (
        product_code products.product_code%type,
        quantity     order_items.quantity%type
    );
    type t_lines is table of t_line index by pls_integer;

    -- Callers can catch this by name: WHEN order_pkg.e_not_enough_stock
    e_not_enough_stock exception;
    pragma exception_init(e_not_enough_stock, -20023);

    -- An order with several products
    procedure place_order (
        p_email    in  customers.email%type,
        p_lines    in  t_lines,
        p_order_no out orders.order_no%type
    );

    -- An order with one product
    procedure place_order (
        p_email        in  customers.email%type,
        p_product_code in  products.product_code%type,
        p_quantity     in  number,
        p_order_no     out orders.order_no%type
    );

    procedure cancel_order (p_order_no in orders.order_no%type);

    -- Orders placed by this session since it connected
    function orders_this_session return pls_integer;

end order_pkg;
/
show errors
--------------------------------------------------------------------------------
--Task 02 (the important one):
--The body.
create or replace package body order_pkg as

    -- Private variable. Each session has its own copy, and ROLLBACK does not undo it
    g_order_count pls_integer;

    -- Private function: not in the specification, so only this package can call it
    function find_customer (p_email in customers.email%type)
    return customers.customer_id%type
    is
        v_id customers.customer_id%type;
    begin
        select customer_id into v_id from customers where email = p_email;
        return v_id;
    exception
        when no_data_found then
            raise_application_error(-20021, 'Customer not found: ' || p_email);
    end find_customer;

    -- Private: takes one product out of stock and adds it to the order
    procedure add_line (
        p_order_id     in orders.order_id%type,
        p_product_code in products.product_code%type,
        p_quantity     in number
    ) is
        v_product products%rowtype;
    begin
        begin
            -- The lock stops two customers from buying the last item at the same time
            select * into v_product from products
            where  product_code = p_product_code
            for update;
        exception
            when no_data_found then
                raise_application_error(-20022, 'Product not found: ' || p_product_code);
        end;

        if v_product.stock_qty < p_quantity then
            raise_application_error(-20023, 'Not enough stock for ' || p_product_code
                || ': ' || v_product.stock_qty || ' left, ' || p_quantity || ' ordered');
        end if;

        update products
        set    stock_qty = stock_qty - p_quantity
        where  product_id = v_product.product_id;

        insert into order_items (order_id, product_id, quantity, unit_price)
        values (p_order_id, v_product.product_id, p_quantity, v_product.unit_price);
    end add_line;

    procedure place_order (
        p_email    in  customers.email%type,
        p_lines    in  t_lines,
        p_order_no out orders.order_no%type
    ) is
        v_customer_id customers.customer_id%type := find_customer(p_email);
        v_order_id    orders.order_id%type;
        i             pls_integer := p_lines.first;
    begin
        if p_lines.count = 0 then
            raise_application_error(-20027, 'The order has no lines');
        end if;

        while i is not null loop
            if p_lines(i).quantity is null or p_lines(i).quantity <= 0 then
                raise_application_error(-20024, 'Quantity must be a whole number above 0');
            end if;
            i := p_lines.next(i);
        end loop;

        savepoint before_order;

        insert into orders (order_no, customer_id, order_date, status)
        values ('ORD-' || order_no_seq.nextval, v_customer_id, trunc(sysdate), 'New')
        returning order_id, order_no into v_order_id, p_order_no;

        -- The query adds up repeated products, and its fixed order means that two
        -- orders placed together lock products in the same sequence (no deadlock)
        for r in (
            select product_code, sum(quantity) as quantity
            from   table(p_lines)
            group by product_code
            order by product_code
        ) loop
            add_line(v_order_id, r.product_code, r.quantity);
        end loop;

        g_order_count := g_order_count + 1;
    exception
        when others then
            -- All or nothing: a failed line must not leave half an order behind.
            -- Errors before the savepoint have changed nothing yet
            if v_order_id is not null then
                rollback to before_order;
            end if;
            raise;
    end place_order;

    procedure place_order (
        p_email        in  customers.email%type,
        p_product_code in  products.product_code%type,
        p_quantity     in  number,
        p_order_no     out orders.order_no%type
    ) is
        v_lines t_lines;
    begin
        -- Checked here, because storing 1.5 in the record would round it to 2
        if p_quantity <> trunc(p_quantity) then
            raise_application_error(-20024, 'Quantity must be a whole number above 0');
        end if;

        v_lines(1).product_code := p_product_code;
        v_lines(1).quantity     := p_quantity;
        place_order(p_email, v_lines, p_order_no);
    end place_order;

    procedure cancel_order (p_order_no in orders.order_no%type) is
        v_order orders%rowtype;
    begin
        begin
            select * into v_order from orders where order_no = p_order_no for update;
        exception
            when no_data_found then
                raise_application_error(-20025, 'Order not found: ' || p_order_no);
        end;

        if v_order.status not in ('New', 'Paid') then
            raise_application_error(-20026, p_order_no || ' is already ' || v_order.status);
        end if;

        for r in (select product_id, quantity from order_items
                  where order_id = v_order.order_id order by product_id) loop
            update products
            set    stock_qty = stock_qty + r.quantity
            where  product_id = r.product_id;
        end loop;

        update orders set status = 'Cancelled' where order_id = v_order.order_id;
    end cancel_order;

    function orders_this_session return pls_integer is
    begin
        return g_order_count;
    end orders_this_session;

begin
    -- Runs once per session, the first time the package is used
    g_order_count := 0;
end order_pkg;
/
show errors
--------------------------------------------------------------------------------
--Batch 2: Testing the package
--------------------------------------------------------------------------------
--Task 01:
--Place an order with two products, then cancel it. The stock must come back.
declare
    v_lines    order_pkg.t_lines;
    v_order_no orders.order_no%type;
    v_total    number;

    procedure show_stock (p_label in varchar2) is
        v_stock varchar2(100);
    begin
        select listagg(product_code || '=' || stock_qty, ', ') within group (order by product_code)
        into   v_stock
        from   products
        where  product_code in ('LMP-01', 'MS-01');
        dbms_output.put_line(rpad(p_label, 14) || v_stock);
    end show_stock;
begin
    v_lines(1).product_code := 'MS-01';
    v_lines(1).quantity     := 2;
    v_lines(2).product_code := 'LMP-01';
    v_lines(2).quantity     := 1;

    show_stock('Before');
    order_pkg.place_order('omar.farooq@example.com', v_lines, v_order_no);
    show_stock('After order');

    select sum(i.quantity * i.unit_price)
    into   v_total
    from   order_items i
    join   orders o on o.order_id = i.order_id
    where  o.order_no = v_order_no;
    dbms_output.put_line('Order total   ' || v_total);

    order_pkg.cancel_order(v_order_no);
    show_stock('After cancel');

    rollback;
end;
/
--------------------------------------------------------------------------------
--Task 02:
--If one product fails, the whole order is undone. The mouse is in stock but the
--hub is not, so the mouse stock must not change.
declare
    v_lines    order_pkg.t_lines;
    v_order_no orders.order_no%type;
    v_orders   pls_integer;
    v_mouse    products.stock_qty%type;
begin
    v_lines(1).product_code := 'MS-01';
    v_lines(1).quantity     := 1;
    v_lines(2).product_code := 'HUB-01';
    v_lines(2).quantity     := 1;

    begin
        order_pkg.place_order('omar.farooq@example.com', v_lines, v_order_no);
    exception
        when order_pkg.e_not_enough_stock then
            dbms_output.put_line(sqlerrm);
    end;

    select count(*) into v_orders
    from   orders o join customers c on c.customer_id = o.customer_id
    where  c.email = 'omar.farooq@example.com';
    select stock_qty into v_mouse from products where product_code = 'MS-01';
    dbms_output.put_line('Orders for Omar: ' || v_orders || ', mouse stock: ' || v_mouse);

    rollback;
end;
/
--------------------------------------------------------------------------------
--Task 03:
--Check that the rules are enforced. Each line should show an ORA-200xx message.
declare
    v_order_no orders.order_no%type;
    v_empty    order_pkg.t_lines;

    procedure try_order (p_email varchar2, p_code varchar2, p_quantity number) is
    begin
        order_pkg.place_order(p_email, p_code, p_quantity, v_order_no);
        dbms_output.put_line('NOT BLOCKED: ' || p_code || ' x ' || p_quantity);
    exception
        when others then dbms_output.put_line(sqlerrm);
    end try_order;

    procedure try_cancel (p_order_no varchar2) is
    begin
        order_pkg.cancel_order(p_order_no);
        dbms_output.put_line('NOT BLOCKED: cancel ' || p_order_no);
    exception
        when others then dbms_output.put_line(sqlerrm);
    end try_cancel;
begin
    try_order('nobody@example.com', 'MS-01', 1);
    try_order('omar.farooq@example.com', 'XX-99', 1);
    try_order('omar.farooq@example.com', 'DSK-01', 3);
    try_order('omar.farooq@example.com', 'MS-01', 0);
    try_order('omar.farooq@example.com', 'MS-01', 1.5);
    try_cancel('ORD-9999');
    try_cancel('ORD-1001');

    begin
        order_pkg.place_order('omar.farooq@example.com', v_empty, v_order_no);
        dbms_output.put_line('NOT BLOCKED: empty order');
    exception
        when others then dbms_output.put_line(sqlerrm);
    end;

    rollback;
end;
/
--------------------------------------------------------------------------------
--Task 04:
--Package variables live for the whole session. The order below is rolled back,
--but the counter still goes up.
declare
    v_order_no orders.order_no%type;
    v_before   pls_integer := order_pkg.orders_this_session;
begin
    order_pkg.place_order('omar.farooq@example.com', 'LMP-01', 1, v_order_no);
    rollback;
    dbms_output.put_line('Counter went up by ' || (order_pkg.orders_this_session - v_before));
end;
/
--------------------------------------------------------------------------------
-- END OF MODULE 04
--------------------------------------------------------------------------------
