# Exercises

Twelve exercises, two for each module. Write your answers in [my_answers.sql](my_answers.sql), then let [check.sql](check.sql) test them. Try each one yourself before you open [solutions.sql](solutions.sql).

## How to work

1. Run `@install.sql` and `@run_modules.sql` once. Exercises 11 and 12 need the big table from module 06.
2. Write an answer in `my_answers.sql` and run it: `@07_exercises/my_answers.sql`
3. Run `@07_exercises/check.sql`. Each exercise shows `PASS`, `FAIL` with a reason, or `NOT DONE`.

Use the exact names and parameters given here, because the checker calls your code. Do not `COMMIT` inside your code: the checker undoes its test changes with `ROLLBACK`.

## Module 01: PL/SQL basics

**Exercise 1.** Write a function `ex01_price_band (p_price number) return varchar2`. Below 5,000 returns `Budget`, below 50,000 returns `Standard`, and anything else returns `Premium`. A NULL price returns NULL.

**Exercise 2.** Write a function `ex02_stock_value (p_category varchar2) return number`. It returns price times stock for the whole category, or 0 if the category does not exist.

## Module 02: Cursors

**Exercise 3.** Write a function `ex03_order_list (p_email varchar2) return varchar2`. Use a cursor to return the customer's order numbers, oldest first, like `ORD-1001, ORD-1005`. A customer with no orders returns NULL.

**Exercise 4.** Write a procedure `ex04_restock (p_min number, p_add number, p_updated out number)`. Add `p_add` to every product with less than `p_min` in stock, using a cursor with `FOR UPDATE` and `WHERE CURRENT OF`. Return how many products you changed.

## Module 03: Exception handling

**Exercise 5.** Write a function `ex05_customer_city (p_email varchar2) return varchar2`. It returns the customer's city, or `Unknown` if there is no such customer. Catch only the error you expect.

**Exercise 6.** Write a procedure `ex06_change_price (p_code varchar2, p_price number)`. Raise error -20302 if the price is NULL, zero or negative, and -20301 if the product does not exist.

## Module 04: Packages

**Exercise 7.** Write a package `ex07_cart_pkg` that remembers a shopping cart for the session:

- `procedure add_item (p_code varchar2, p_quantity number)`: adding the same product again increases its quantity
- `function quantity_of (p_code varchar2) return number`: 0 if the product is not in the cart
- `function item_count return number`: how many different products are in the cart
- `procedure clear_cart`

**Exercise 8.** Write a package `ex08_discount_pkg` with an overloaded function `net_price`. One version takes `(p_price number, p_percent number)`, the other `(p_code varchar2, p_percent number)` and looks up the price. Both return the price after the discount, rounded to 2 decimals.

## Module 05: Compound triggers

**Exercise 9.** The warehouse can hold 100 units per category. Write a trigger `ex09_stock_limit` on `PRODUCTS` that raises -20303 when an insert or update takes a category's total stock above 100. An update of many rows at once must work too.

**Exercise 10.** Write a compound trigger `ex10_status_log` on `ORDERS` that saves every status change in `ORDER_STATUS_LOG`. An update that sets the same status again is not a change.

## Module 06: Performance tuning

**Exercise 11.** Create one index, `ex11_new_orders_ix`, so that this query reads only the index and never the table:

```sql
select order_date, amount
from perf_orders
where status = 'New' and order_date >= date '2026-01-01';
```

**Exercise 12.** This procedure gives the right result, but runs one `UPDATE` per order. Rewrite it so that it runs only a few statements, however many orders there are.

```sql
create or replace procedure ex12_apply_discount (
    p_first_customer number, p_last_customer number, p_percent number
) is
begin
    for r in (select order_id from perf_orders
              where customer_id between p_first_customer and p_last_customer) loop
        update perf_orders
        set    amount = round(amount * (1 - p_percent / 100), 2)
        where  order_id = r.order_id;
    end loop;
end ex12_apply_discount;
/
```
