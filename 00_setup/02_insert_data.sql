--------------------------------------------------------------------------------
-- PROJECT      : Oracle SQL and PL/SQL Practice
-- SCRIPT       : Load the sample data. Prices are in Pakistani rupees
-- NOTE         : People and emails are invented. IDs are never typed in: rows are
--                matched by email, product code and order number
--------------------------------------------------------------------------------

insert into customers (full_name, email, city, credit_limit) values ('Ayesha Malik', 'ayesha.malik@example.com', 'Lahore', 300000);
insert into customers (full_name, email, city, credit_limit) values ('Bilal Ahmed', 'bilal.ahmed@example.com', 'Karachi', 250000);
insert into customers (full_name, email, city, credit_limit) values ('Sana Tariq', 'sana.tariq@example.com', 'Islamabad', 150000);
insert into customers (full_name, email, city, credit_limit) values ('Usman Raza', 'usman.raza@example.com', 'Lahore', 50000);
insert into customers (full_name, email, city, credit_limit) values ('Hira Shah', 'hira.shah@example.com', 'Peshawar', 200000);
insert into customers (full_name, email, city, credit_limit) values ('Kamran Ali', 'kamran.ali@example.com', 'Karachi', 100000);
insert into customers (full_name, email, city, credit_limit) values ('Nida Iqbal', 'nida.iqbal@example.com', 'Multan', 80000);
insert into customers (full_name, email, city, credit_limit) values ('Omar Farooq', 'omar.farooq@example.com', 'Quetta', 60000);

insert into products (product_code, product_name, category, unit_price, stock_qty) values ('LAP-01', 'Laptop 14 inch', 'Computers', 145000, 6);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('LAP-02', 'Laptop 15 inch', 'Computers', 189000, 3);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('MON-01', 'Monitor 24 inch', 'Computers', 38000, 10);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('KB-01', 'Mechanical Keyboard', 'Accessories', 8500, 25);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('MS-01', 'Wireless Mouse', 'Accessories', 3200, 40);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('HUB-01', 'USB-C Hub', 'Accessories', 5400, 0);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('HD-01', 'Headphones', 'Audio', 12500, 15);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('SP-01', 'Bluetooth Speaker', 'Audio', 9800, 12);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('MIC-01', 'USB Microphone', 'Audio', 16500, 5);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('CHR-01', 'Office Chair', 'Furniture', 32000, 7);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('DSK-01', 'Standing Desk', 'Furniture', 64000, 2);
insert into products (product_code, product_name, category, unit_price, stock_qty) values ('LMP-01', 'Desk Lamp', 'Furniture', 2900, 30);

insert into orders (order_no, customer_id, order_date, status)
select x.order_no, c.customer_id, x.order_date, x.status
from (
    select 'ORD-1001' as order_no, 'ayesha.malik@example.com' as email, date '2026-01-05' as order_date, 'Shipped' as status from dual
    union all select 'ORD-1002', 'bilal.ahmed@example.com', date '2026-01-12', 'Shipped' from dual
    union all select 'ORD-1003', 'sana.tariq@example.com', date '2026-01-20', 'Shipped' from dual
    union all select 'ORD-1004', 'usman.raza@example.com', date '2026-02-02', 'Shipped' from dual
    union all select 'ORD-1005', 'ayesha.malik@example.com', date '2026-02-14', 'Shipped' from dual
    union all select 'ORD-1006', 'hira.shah@example.com', date '2026-02-18', 'Cancelled' from dual
    union all select 'ORD-1007', 'kamran.ali@example.com', date '2026-03-03', 'Shipped' from dual
    union all select 'ORD-1008', 'bilal.ahmed@example.com', date '2026-03-15', 'Shipped' from dual
    union all select 'ORD-1009', 'nida.iqbal@example.com', date '2026-03-22', 'Shipped' from dual
    union all select 'ORD-1010', 'sana.tariq@example.com', date '2026-04-04', 'Shipped' from dual
    union all select 'ORD-1011', 'hira.shah@example.com', date '2026-04-19', 'Shipped' from dual
    union all select 'ORD-1012', 'ayesha.malik@example.com', date '2026-05-01', 'Shipped' from dual
    union all select 'ORD-1013', 'kamran.ali@example.com', date '2026-05-13', 'Cancelled' from dual
    union all select 'ORD-1014', 'usman.raza@example.com', date '2026-05-27', 'Shipped' from dual
    union all select 'ORD-1015', 'bilal.ahmed@example.com', date '2026-06-08', 'Paid' from dual
    union all select 'ORD-1016', 'sana.tariq@example.com', date '2026-06-16', 'Paid' from dual
    union all select 'ORD-1017', 'nida.iqbal@example.com', date '2026-06-21', 'Paid' from dual
    union all select 'ORD-1018', 'hira.shah@example.com', date '2026-06-28', 'New' from dual
    union all select 'ORD-1019', 'usman.raza@example.com', date '2026-07-02', 'New' from dual
    union all select 'ORD-1020', 'ayesha.malik@example.com', date '2026-07-05', 'New' from dual
) x
join customers c on c.email = x.email
order by x.order_no;

insert into order_items (order_id, product_id, quantity, unit_price)
select o.order_id, p.product_id, x.quantity, p.unit_price
from (
    select 'ORD-1001' as order_no, 'LAP-01' as product_code, 1 as quantity from dual
    union all select 'ORD-1001', 'MS-01', 1 from dual
    union all select 'ORD-1002', 'MON-01', 2 from dual
    union all select 'ORD-1002', 'KB-01', 1 from dual
    union all select 'ORD-1003', 'HD-01', 1 from dual
    union all select 'ORD-1004', 'MS-01', 2 from dual
    union all select 'ORD-1004', 'KB-01', 1 from dual
    union all select 'ORD-1005', 'CHR-01', 1 from dual
    union all select 'ORD-1006', 'LAP-02', 1 from dual
    union all select 'ORD-1007', 'SP-01', 2 from dual
    union all select 'ORD-1008', 'LAP-02', 1 from dual
    union all select 'ORD-1008', 'HUB-01', 1 from dual
    union all select 'ORD-1009', 'KB-01', 1 from dual
    union all select 'ORD-1009', 'MS-01', 1 from dual
    union all select 'ORD-1009', 'HUB-01', 2 from dual
    union all select 'ORD-1010', 'MON-01', 1 from dual
    union all select 'ORD-1010', 'MIC-01', 1 from dual
    union all select 'ORD-1011', 'LAP-01', 1 from dual
    union all select 'ORD-1012', 'DSK-01', 1 from dual
    union all select 'ORD-1012', 'CHR-01', 1 from dual
    union all select 'ORD-1013', 'HD-01', 2 from dual
    union all select 'ORD-1014', 'HD-01', 1 from dual
    union all select 'ORD-1014', 'SP-01', 1 from dual
    union all select 'ORD-1015', 'DSK-01', 1 from dual
    union all select 'ORD-1016', 'LAP-01', 1 from dual
    union all select 'ORD-1017', 'SP-01', 1 from dual
    union all select 'ORD-1017', 'MIC-01', 1 from dual
    union all select 'ORD-1018', 'MON-01', 2 from dual
    union all select 'ORD-1018', 'KB-01', 2 from dual
    union all select 'ORD-1018', 'MS-01', 2 from dual
    union all select 'ORD-1019', 'CHR-01', 1 from dual
    union all select 'ORD-1019', 'KB-01', 1 from dual
    union all select 'ORD-1020', 'LAP-02', 1 from dual
    union all select 'ORD-1020', 'HD-01', 2 from dual
) x
join orders o on o.order_no = x.order_no
join products p on p.product_code = x.product_code;

commit;
