# Oracle SQL and PL/SQL Practice

A hands-on PL/SQL course in one small database: an online shop with customers, products and orders. Six modules explain one topic each with short, commented examples. Twelve exercises follow, and a script checks your answers.

It goes deeper into PL/SQL than my [Student Management System](https://github.com/ZuhaibKhan-eng/student-management-system-oracle), which is a full project with more focus on SQL and database design.

## Modules

| Module | Topic | Covers |
| --- | --- | --- |
| [01](01_plsql_basics/01_plsql_basics.sql) | PL/SQL basics | Blocks, `%TYPE`, NULL, `CASE`, loops, collections, functions |
| [02](02_cursors/02_cursors.sql) | Cursors | Explicit cursors, parameters, `FOR UPDATE`, `BULK COLLECT`, `REF CURSOR` |
| [03](03_exception_handling/03_exception_handling.sql) | Exception handling | Named and custom errors, an error log that survives a rollback, `SAVE EXCEPTIONS` |
| [04](04_packages/04_packages.sql) | Packages | An order package: overloading, private code, stock locking, all-or-nothing orders |
| [05](05_compound_triggers/05_compound_triggers.sql) | Compound triggers | The mutating table error, a credit limit rule, price history in bulk |
| [06](06_performance_tuning/06_performance_tuning.sql) | Performance tuning | Execution plans, index choice, bulk updates, bind variables |
| [07](07_exercises/README.md) | Exercises | 12 tasks with an automatic checker and solutions |

## Setup

You need Oracle Database 21c XE and SQL\*Plus. Run everything from the repository's root folder.

1. Create the practice user. This asks for the SYSTEM password, then for a password for the new user:

   ```
   sqlplus system@//localhost/XEPDB1 @00_setup/create_user.sql
   ```

2. Connect as that user, then install and run the modules:

   ```
   sqlplus practice@//localhost/XEPDB1
   SQL> @install.sql
   SQL> @run_modules.sql
   ```

| Script | What it does |
| --- | --- |
| `install.sql` | Creates the tables and loads the sample data |
| `run_modules.sql` | Runs modules 01 to 06 in order. Safe to run again |
| `07_exercises/check.sql` | Checks your exercise answers |
| `reset.sql` | **Deletes everything this repository created in the database,** so you can install again |

The practice user gets `SELECT_CATALOG_ROLE`, because module 06 reads execution plans and session statistics. Use it only in a practice database.

## Database design

```mermaid
erDiagram
    CUSTOMERS ||--o{ ORDERS : places
    ORDERS ||--o{ ORDER_ITEMS : contains
    PRODUCTS ||--o{ ORDER_ITEMS : "is sold in"
    CUSTOMERS {
        number customer_id PK
        varchar2 full_name
        varchar2 email UK
        varchar2 city
        number credit_limit
    }
    PRODUCTS {
        number product_id PK
        varchar2 product_code UK
        varchar2 product_name
        varchar2 category
        number unit_price
        number stock_qty
    }
    ORDERS {
        number order_id PK
        varchar2 order_no UK
        number customer_id FK
        date order_date
        varchar2 status
    }
    ORDER_ITEMS {
        number order_id PK, FK
        number product_id PK, FK
        number quantity
        number unit_price
    }
```

Three small log tables store errors, price changes and status changes. Module 06 adds `PERF_ORDERS`, a table with 200,000 rows for measuring.

## Sample output

The order package refuses bad orders (module 04):

```text
ORA-20021: Customer not found: nobody@example.com
ORA-20022: Product not found: XX-99
ORA-20023: Not enough stock for DSK-01: 2 left, 3 ordered
ORA-20024: Quantity must be a whole number above 0
```

Blocks read by the same query, before and after a change (module 06, measured on Oracle XE 21c):

| Query on 200,000 orders | Before | After |
| --- | ---: | ---: |
| One customer: add an index | 957 | 42 |
| One day: compare a date range instead of `TRUNC(order_date)` | 957 | 5 |

The exercise checker, partway through:

```text
Exercise 01  PASS
Exercise 02  FAIL: an unknown category should return 0
Exercise 03  NOT DONE
```

## Earlier work

The folder [architecture&datamodeling](architecture%26datamodeling) has my first two diagrams for the Student Management System. The finished design is in [that project](https://github.com/ZuhaibKhan-eng/student-management-system-oracle).

## Author

Zuhaib Khan
