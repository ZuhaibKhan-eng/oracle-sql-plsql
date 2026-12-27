--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- SCRIPT       : Create the online shop tables used by every module
--------------------------------------------------------------------------------
create table customers (
    customer_id   number         generated always as identity,
    full_name     varchar2(60)   not null,
    email         varchar2(80)   not null,
    city          varchar2(30)   not null,
    credit_limit  number(10,2)   not null,
    constraint pk_customers primary key (customer_id),
    constraint uq_customers_email unique (email),
    constraint chk_customers_limit check (credit_limit >= 0)
);

create table products (
    product_id    number         generated always as identity,
    product_code  varchar2(10)   not null,
    product_name  varchar2(60)   not null,
    category      varchar2(20)   not null,
    unit_price    number(10,2)   not null,
    stock_qty     number(6)      not null,
    constraint pk_products primary key (product_id),
    constraint uq_products_code unique (product_code),
    constraint chk_products_price check (unit_price > 0),
    constraint chk_products_stock check (stock_qty >= 0)
);

create table orders (
    order_id      number         generated always as identity,
    order_no      varchar2(12)   not null,
    customer_id   number         not null,
    order_date    date           not null,
    status        varchar2(10)   not null,
    constraint pk_orders primary key (order_id),
    constraint uq_orders_no unique (order_no),
    constraint fk_orders_customer foreign key (customer_id) references customers (customer_id),
    constraint chk_orders_status check (status in ('New', 'Paid', 'Shipped', 'Cancelled'))
);

-- unit_price is copied here, so a later price change does not alter old orders
create table order_items (
    order_id      number         not null,
    product_id    number         not null,
    quantity      number(6)      not null,
    unit_price    number(10,2)   not null,
    constraint pk_order_items primary key (order_id, product_id),
    constraint fk_items_order foreign key (order_id) references orders (order_id),
    constraint fk_items_product foreign key (product_id) references products (product_id),
    constraint chk_items_quantity check (quantity > 0)
);

create index ix_orders_customer on orders (customer_id);
create index ix_items_product on order_items (product_id);

-- The sample orders end at ORD-1020
create sequence order_no_seq start with 1021 nocache;

-- Filled by log_error in module 03
create table error_log (
    log_id        number         generated always as identity,
    logged_at     timestamp      default systimestamp not null,
    source_name   varchar2(60)   not null,
    error_code    number         not null,
    error_message varchar2(4000) not null,
    constraint pk_error_log primary key (log_id)
);

-- Filled by a trigger in module 05
create table price_history (
    product_id    number         not null,
    old_price     number(10,2)   not null,
    new_price     number(10,2)   not null,
    changed_at    timestamp      default systimestamp not null
);

-- Filled by the trigger you write in exercise 10
create table order_status_log (
    order_id      number         not null,
    old_status    varchar2(10)   not null,
    new_status    varchar2(10)   not null,
    changed_at    timestamp      default systimestamp not null
);
