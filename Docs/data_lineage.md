# Data Lineage: Olist E-Commerce Data Warehouse

This document traces how data travels through the Olist data warehouse, from the original CSV files to the Power BI dashboards. For every layer it shows where the data comes from, what happens to it on the way, and where it goes next. It is written so that a business reader can follow the journey, and a technical reader can find the exact rules.

| | |
|---|---|
| **Project** | Olist E-Commerce Data Warehouse |
| **Database** | `olist_dwh` on SQL Server |
| **Architecture** | Medallion: Sources, Bronze, Silver, Gold, Consumption |
| **ETL tool** | SQL Server Integration Services (SSIS) |
| **Orchestration** | `00_master.dtsx` with a batch ID passed to every child package |
| **Audit area** | `etl` schema |
| **Consumption** | Power BI dashboards and T-SQL analytics queries |
| **Related documents** | `data_dictionary.md`, `data_dictionary_plain_english.md` |

---

## Table of Contents

1. [Purpose and Scope](#1-purpose-and-scope)
2. [Lineage Overview](#2-lineage-overview)
3. [Orchestration](#3-orchestration)
4. [Source to Target Matrix](#4-source-to-target-matrix)
5. [Bronze Layer Lineage](#5-bronze-layer-lineage)
6. [Silver Layer Lineage](#6-silver-layer-lineage)
7. [Gold Layer Lineage: Dimensions](#7-gold-layer-lineage-dimensions)
8. [Gold Layer Lineage: Facts](#8-gold-layer-lineage-facts)
9. [Column Level Lineage for Key Business Fields](#9-column-level-lineage-for-key-business-fields)
10. [Consumption Lineage: From Gold to Dashboards](#10-consumption-lineage-from-gold-to-dashboards)
11. [Audit, Logging and Quality Lineage](#11-audit-logging-and-quality-lineage)
12. [Design Guarantees](#12-design-guarantees)
13. [Impact Analysis](#13-impact-analysis)
14. [Design Notes and Known Limitations](#14-design-notes-and-known-limitations)
15. [End to End Summary](#15-end-to-end-summary)

---

## 1. Purpose and Scope

**Purpose.** Data lineage answers three questions: *where did this number come from, what was done to it, and what will break if something upstream changes?* This document gives a reliable answer to all three for every table in the warehouse.

**Scope.** The lineage covers:

- The nine source CSV files and their Bronze landing tables
- Cleaning and standardising rules from Bronze to Silver
- Dimension and fact loading from Silver to Gold, including key lookups and Unknown member handling
- The audit logbook, rejected row handling and quality checks
- The link from Gold tables to Power BI measures, visuals and the eight business questions

---

## 2. Lineage Overview

```mermaid
flowchart LR
    subgraph SRC["SOURCES"]
        CSV["9 Olist CSV files<br/>(folder set by project parameter)"]
    end

    subgraph BRZ["BRONZE: raw copy"]
        B["9 tables<br/>All columns as text<br/>Truncate and reload"]
    end

    subgraph SLV["SILVER: cleaned"]
        S["9 tables<br/>Typed, trimmed, de-duplicated"]
    end

    subgraph GLD["GOLD: star schema"]
        D["7 dimensions"]
        F["3 facts"]
    end

    subgraph CON["CONSUMPTION"]
        PBI["Power BI<br/>3 dashboard pages"]
        SQL["T-SQL<br/>8 analytics queries"]
    end

    subgraph AUD["AUDIT: etl schema"]
        L["batch_log<br/>load_log<br/>error_rows"]
    end

    CSV -->|"01_bronze_load"| B
    B -->|"02_silver_transform"| S
    S -->|"03_gold_dimensions"| D
    S -->|"04_gold_facts"| F
    D -.->|"key lookups"| F
    D --> PBI
    F --> PBI
    D --> SQL
    F --> SQL

    B -.->|"row counts"| L
    S -.->|"row counts and rejected rows"| L
    D -.->|"row counts"| L
    F -.->|"row counts"| L
```

<p align="center">
  <img src="olist_dwh_medallion_architecture.PNG" alt="Medallion architecture" width="100%">
</p>

---

## 3. Orchestration

One master package runs the whole pipeline. It creates a batch ID first and hands that ID to every child package, so every row loaded and every log entry can be traced to a single run.

```mermaid
flowchart TD
    A["etl_batch_log<br/>Create batch_id, status RUNNING"] --> B["Run 01_bronze_load.dtsx"]
    B --> C["Run 02_silver_transform.dtsx"]
    C --> D["Run 03_gold_dimensions.dtsx"]
    D --> E["Run 04_gold_facts.dtsx"]
    E -->|"all steps succeeded"| F["Mark batch SUCCEEDED"]
    B -.->|"failure"| G["Mark batch FAILED"]
    C -.->|"failure"| G
    D -.->|"failure"| G
    E -.->|"failure"| G
    F --> H["End batch<br/>Stamp end_ts"]
    G --> H
```

### 3.1 Package responsibilities

| Package | Responsibility | Reads from | Writes to |
|---|---|---|---|
| `00_master.dtsx` | Creates the batch, runs the child packages in order, records the final status | Project parameters | `etl.batch_log` |
| `01_bronze_load.dtsx` | Loads each CSV file into its Bronze table | 9 CSV files | 9 Bronze tables, `etl.load_log` |
| `02_silver_transform.dtsx` | Cleans, de-duplicates, converts types and routes bad rows | Bronze tables | 9 Silver tables, `etl.load_log`, `etl.error_rows` |
| `03_gold_dimensions.dtsx` | Builds the 7 dimensions, including customer history | Silver tables, `gold.dim_geography` | 7 Gold dimensions, `etl.load_log` |
| `04_gold_facts.dtsx` | Builds the 3 fact tables and resolves dimension keys | Silver tables, Gold dimensions | 3 Gold facts, `etl.load_log` |

---

## 4. Source to Target Matrix

This matrix follows each source file through every layer.

| Source CSV file | Bronze table | Silver table | Gold target |
|---|---|---|---|
| `olist_customers_dataset.csv` | `bronze.olist_customers` | `silver.customers` | `gold.dim_customer` (SCD Type 2) |
| `olist_geolocation_dataset.csv` | `bronze.olist_geolocation` | `silver.geolocation` | `gold.dim_geography` |
| `olist_sellers_dataset.csv` | `bronze.olist_sellers` | `silver.sellers` | `gold.dim_seller` |
| `product_category_name_translation.csv` | `bronze.olist_product_category_name_translation` | `silver.category_translation` | `gold.dim_product` (through the English category lookup in `silver.products`) |
| `olist_products_dataset.csv` | `bronze.olist_products` | `silver.products` | `gold.dim_product` |
| `olist_orders_dataset.csv` | `bronze.olist_orders` | `silver.orders` | `gold.dim_order_status`, `gold.dim_customer` (valid from dates), `gold.fact_sales`, `gold.fact_payments`, `gold.fact_reviews` |
| `olist_order_items_dataset.csv` | `bronze.olist_order_items` | `silver.order_items` | `gold.fact_sales` |
| `olist_order_payments_dataset.csv` | `bronze.olist_order_payments` | `silver.order_payments` | `gold.dim_payment_type`, `gold.fact_payments` |
| `olist_order_reviews_dataset.csv` | `bronze.olist_order_reviews` | `silver.order_reviews` | `gold.fact_reviews` |
| Generated by a T-SQL calendar script | Not applicable | Not applicable | `gold.dim_date` (2016-01-01 to 2019-12-31) |

### 4.1 Silver to Gold dependencies

To keep the picture readable, each Gold table is shown on its own row. Every row reads from left to right: the tables on the left feed the Gold table on the right. Dashed boxes are Gold tables that are used as inputs, not Silver tables.

**Colour guide:** grey boxes are Silver tables, dark boxes are the Gold tables being built, dashed boxes are other Gold tables used as inputs.

#### Gold dimensions

```mermaid
flowchart LR
    subgraph R1["Geography"]
        direction LR
        g1["silver.geolocation"] --> g2["gold.dim_geography"]
    end

    subgraph R2["Customer (history kept)"]
        direction LR
        c1["silver.customers"] --> c4["gold.dim_customer"]
        c2["silver.orders<br/>valid_from dates"] --> c4
        c3["gold.dim_geography<br/>geography_key"] --> c4
    end

    subgraph R3["Seller"]
        direction LR
        s1["silver.sellers"] --> s3["gold.dim_seller"]
        s2["gold.dim_geography<br/>geography_key"] --> s3
    end

    subgraph R4["Product"]
        direction LR
        p1["silver.category_translation"] --> p2["silver.products<br/>English category added"]
        p2 --> p3["gold.dim_product"]
    end

    subgraph R5["Order status"]
        direction LR
        o1["silver.orders"] --> o2["gold.dim_order_status"]
    end

    subgraph R6["Payment type"]
        direction LR
        y1["silver.order_payments"] --> y2["gold.dim_payment_type"]
    end

    subgraph R7["Date"]
        direction LR
        d1["Generated calendar script<br/>2016 to 2019"] --> d2["gold.dim_date"]
    end

    classDef silver fill:#EEF1F0,stroke:#8FA2A0,color:#1A3637;
    classDef gold fill:#1A3637,stroke:#1A3637,color:#FFFFFF;
    classDef input fill:#FFFFFF,stroke:#678180,color:#1A3637,stroke-dasharray:4 3;

    class g1,c1,c2,s1,p1,p2,o1,y1,d1 silver;
    class g2,c4,s3,p3,o2,y2,d2 gold;
    class c3,s2 input;
```

`gold.dim_geography` is loaded first, because `dim_customer` and `dim_seller` both need its `geography_key`.

#### Gold facts

Each fact is built from Silver data on the left and then looks up its keys in the Gold dimensions on the right.

```mermaid
flowchart LR
    subgraph F1["Sales"]
        direction LR
        a1["silver.order_items"] --> a4["gold.fact_sales"]
        a2["silver.orders"] --> a4
        a3["silver.customers"] --> a4
        a5["Dimensions<br/>date, customer, product,<br/>seller, order status"] -.->|"surrogate keys"| a4
    end

    subgraph F2["Payments"]
        direction LR
        b1["silver.order_payments"] --> b4["gold.fact_payments"]
        b2["silver.orders"] --> b4
        b3["silver.customers"] --> b4
        b5["Dimensions<br/>date, customer,<br/>payment type"] -.->|"surrogate keys"| b4
    end

    subgraph F3["Reviews"]
        direction LR
        c1["silver.order_reviews"] --> c4["gold.fact_reviews"]
        c2["silver.orders"] --> c4
        c3["silver.customers"] --> c4
        c5["Dimensions<br/>date, customer"] -.->|"surrogate keys"| c4
    end

    classDef silver fill:#EEF1F0,stroke:#8FA2A0,color:#1A3637;
    classDef gold fill:#1A3637,stroke:#1A3637,color:#FFFFFF;
    classDef input fill:#FFFFFF,stroke:#678180,color:#1A3637,stroke-dasharray:4 3;

    class a1,a2,a3,b1,b2,b3,c1,c2,c3 silver;
    class a4,b4,c4 gold;
    class a5,b5,c5 input;
```

All dimensions are loaded before any fact, so every key lookup has a dimension row to find.

---

## 5. Bronze Layer Lineage

**Package:** `01_bronze_load.dtsx`
**Source:** 9 CSV files
**Target:** `bronze` schema, 9 tables

### 5.1 Load pattern

1. All Bronze tables are emptied (truncated).
2. Each CSV file is read by its own data flow.
3. The number of rows read is counted.
4. Lineage metadata columns are added.
5. The rows are loaded into the matching Bronze table, and the number of rows written is counted.
6. A SQL task writes the counts to `etl.load_log`.

```mermaid
flowchart LR
    A["Flat File Source"] --> B["Row Count<br/>rows read"]
    B --> C["Derived Columns<br/>source file and batch id"]
    C --> D["Row Count<br/>rows written"]
    D --> E["OLE DB Destination<br/>Bronze table"]
```

### 5.2 Column handling

- Source columns pass straight through with a one to one mapping.
- Bronze stores every source column as text (`NVARCHAR`), so unexpected symbols or formats can never cause a conversion failure during loading.
- Source column names are kept exactly as received, including the spelling mistakes `product_name_lenght` and `product_description_lenght`.

### 5.3 Lineage metadata columns

| Column | Purpose | Where the value comes from |
|---|---|---|
| `dwh_load_ts` | When the row entered Bronze | Default value in SQL Server (current time) |
| `dwh_source_file` | The CSV file the row came from | Set by SSIS from the source folder path |
| `dwh_batch_id` | The pipeline run that loaded the row | Passed down from the master package (`p_batch_id`) |

---

## 6. Silver Layer Lineage

**Package:** `02_silver_transform.dtsx`
**Source:** `bronze` schema
**Target:** `silver` schema, 9 tables

### 6.1 Load pattern

All nine Silver tables are truncated at the start of each run and rebuilt from Bronze. Each table has its own data flow followed by a logging task. Because Silver is always rebuilt from Bronze, it can be reproduced at any time.

Rows that fail a validation rule are not dropped. A Conditional Split sends them to `etl.error_rows`, together with the reason.

### 6.2 Table by table transformations

| Silver table | Bronze source | Transformations |
|---|---|---|
| `silver.customers` | `bronze.olist_customers` | Trim the IDs. Pad `customer_zip_code_prefix` to five digits. Trim and standardise the city. Convert the state code to capitals. |
| `silver.sellers` | `bronze.olist_sellers` | Trim `seller_id`. Pad `seller_zip_code_prefix` to five digits. Trim and standardise the city. Convert the state code to capitals. |
| `silver.geolocation` | `bronze.olist_geolocation` | Reduce about 1,000,000 coordinate readings to one row per five digit postal code prefix. Average the latitude and longitude. Choose the most frequent city for the prefix. |
| `silver.category_translation` | `bronze.olist_product_category_name_translation` | Load the Portuguese to English mapping. Add the two missing translations, `pc_gamer` and `kitchen_portables_and_food_preparators`. |
| `silver.products` | `bronze.olist_products` and `silver.category_translation` | Correct the misspelt headers (`lenght` to `length`). Convert measurements to whole numbers. Look up the English category name. Set missing categories to `Unknown`. |
| `silver.orders` | `bronze.olist_orders` | Convert the five date columns to date and time. Keep empty delivery dates for cancelled or undelivered orders. Derive `is_delivered` (1 when the status is `delivered`). Send rows with missing keys or unreadable purchase dates to `etl.error_rows`. |
| `silver.order_items` | `bronze.olist_order_items` | Convert `order_item_id` to a whole number, `shipping_limit_date` to date and time, and `price` and `freight_value` to money. Derive `total_item_value` as price plus freight. |
| `silver.order_payments` | `bronze.olist_order_payments` | Map the payment type `not_defined` to `Unknown`. Convert `payment_sequential` and `payment_installments` to whole numbers and `payment_value` to money. |
| `silver.order_reviews` | `bronze.olist_order_reviews` | Remove duplicate reviews by keeping the latest answer for each `review_id`. Convert `review_score` to a small whole number and the survey timestamps to date and time. |

### 6.3 Silver lineage metadata

Each Silver row carries `dwh_load_ts` and `dwh_batch_id`, so every Silver row can be traced to the run that produced it.

---

## 7. Gold Layer Lineage: Dimensions

**Package:** `03_gold_dimensions.dtsx`
**Source:** `silver` schema
**Target:** `gold` schema, 7 dimension tables

### 7.1 Load pattern

Dimensions are **not** truncated during normal runs. They are loaded with a `MERGE` or an `INSERT ... WHERE NOT EXISTS`, so a row keeps the same surrogate key from run to run. Every dimension includes a pre-seeded row with key `-1` and the value `Unknown`.

### 7.2 Dimension lineage matrix

| Gold dimension | Upstream source | How it is built |
|---|---|---|
| `gold.dim_date` | Generated T-SQL date loop | One row per calendar day from 2016-01-01 to 2019-12-31, with year, quarter, month, `year_month`, weekday (1 is Monday) and `is_weekend`. Inserts only dates that do not exist yet. |
| `gold.dim_geography` | `silver.geolocation` | Merges one row per postal code prefix and assigns `geography_key`. |
| `gold.dim_product` | `silver.products` | Merges on `product_id` and assigns `product_key`. Holds Portuguese and English category names and the physical measurements. |
| `gold.dim_seller` | `silver.sellers`, `gold.dim_geography` | Merges on `seller_id` and assigns `seller_key`. Looks up `geography_key`, using `-1` when the postal code is not found. |
| `gold.dim_order_status` | `silver.orders` | Merges the distinct order statuses with the `is_delivered` flag. |
| `gold.dim_payment_type` | `silver.order_payments` | Merges the distinct payment types: `credit_card`, `boleto`, `voucher`, `debit_card` and `Unknown`. |
| `gold.dim_customer` | `silver.customers`, `silver.orders`, `gold.dim_geography` | Slowly Changing Dimension Type 2. See section 7.3. |

### 7.3 Customer history (SCD Type 2)

Olist gives a customer a new `customer_id` on every order, so the permanent `customer_unique_id` is used to recognise the same person.

1. For each `customer_unique_id`, every distinct combination of postal code, city and state is found.
2. `valid_from` is the earliest purchase time seen for that combination. If a customer has no order, `2016-01-01` is used.
3. `valid_to` is the `valid_from` of the next version. The latest version gets `9999-12-31`.
4. `is_current` is `1` for the latest version and `0` for earlier ones.
5. An existing open version is closed when a newer one arrives. New versions are inserted only if they do not already exist, so re-running the package creates no duplicates.

### 7.4 Load dependency

`gold.dim_geography` must load before `gold.dim_customer` and `gold.dim_seller`, because both look up `geography_key`.

```mermaid
flowchart LR
    A["dim_date"] --> B["dim_geography"]
    B --> C["dim_product"]
    C --> D["dim_seller"]
    D --> E["dim_order_status"]
    E --> F["dim_payment_type"]
    F --> G["dim_customer"]
    G --> H["Log row counts"]
```

---

## 8. Gold Layer Lineage: Facts

**Package:** `04_gold_facts.dtsx`
**Source:** `silver` schema and the Gold dimensions
**Target:** `gold` schema, 3 fact tables

### 8.1 Load pattern

The fact tables are truncated and fully reloaded each run, in this order: `fact_sales`, `fact_payments`, `fact_reviews`. This happens only after all dimensions are loaded. Each fact follows the same data flow:

```mermaid
flowchart LR
    A["OLE DB Source<br/>Silver query"] --> B["Lookups<br/>Ignore failure"]
    B --> C["Derived Columns<br/>REPLACENULL key, -1<br/>plus load metadata"]
    C --> D["Row Count"]
    D --> E["OLE DB Destination<br/>Gold fact"]
```

### 8.2 Fact lineage matrix

| Gold fact | One row stands for | Silver sources | Keys resolved by lookup | Measures and derived fields |
|---|---|---|---|---|
| `gold.fact_sales` | One item within an order | `silver.order_items`, `silver.orders`, `silver.customers` | `date_key` (purchase date), `customer_key`, `product_key`, `seller_key`, `order_status_key` | `price`, `freight_value`, `total_item_value`, `days_to_deliver`, `delivery_delay_days`, `is_late` |
| `gold.fact_payments` | One payment line | `silver.order_payments`, `silver.orders`, `silver.customers` | `date_key` (purchase date), `customer_key`, `payment_type_key` | `payment_installments`, `payment_value` |
| `gold.fact_reviews` | One review | `silver.order_reviews`, `silver.orders`, `silver.customers` | `date_key` (review creation date), `customer_key` | `review_score`, `review_creation_date`, `review_answer_timestamp` |

### 8.3 Derived delivery fields

These three fields are calculated for delivered orders only. For any other order they stay empty (NULL).

| Field | Rule |
|---|---|
| `days_to_deliver` | Number of days from `order_purchase_ts` to `order_delivered_customer_date` |
| `delivery_delay_days` | Number of days from `order_estimated_delivery_date` to `order_delivered_customer_date`. Negative means early, positive means late. |
| `is_late` | `1` if the delivery date is later than the estimated delivery date, otherwise `0` |

### 8.4 Unknown key handling

Lookups are set to **Ignore failure**, so a row that finds no match is not rejected. A Derived Column then applies `REPLACENULL(key, -1)`, which attaches the row to the `Unknown` member. Every fact row therefore holds a valid key for every dimension.

### 8.5 Customer key resolution

All three facts resolve `customer_key` by matching `customer_unique_id` against the **current** row of `gold.dim_customer` (`is_current = 1`). Every fact row for a person therefore points to that person's latest version. See [section 14](#14-design-notes-and-known-limitations).

---

## 9. Column Level Lineage for Key Business Fields

This table follows individual columns from the source file to the Gold table that reports use.

| Business field | Gold column | Silver column and rule | Bronze column | Source file column |
|---|---|---|---|---|
| Item price | `fact_sales.price` | `silver.order_items.price` converted to money | `bronze.olist_order_items.price` | `price` in `olist_order_items_dataset.csv` |
| Delivery cost | `fact_sales.freight_value` | `silver.order_items.freight_value` converted to money | `bronze.olist_order_items.freight_value` | `freight_value` in `olist_order_items_dataset.csv` |
| Item total value | `fact_sales.total_item_value` | `silver.order_items.total_item_value` = price + freight_value | Calculated from the two Bronze columns above | Calculated |
| Days to deliver | `fact_sales.days_to_deliver` | Calculated from `silver.orders.order_purchase_ts` and `order_delivered_customer_date` | `order_purchase_timestamp`, `order_delivered_customer_date` | The same names in `olist_orders_dataset.csv` |
| Late flag | `fact_sales.is_late` | Compares `order_delivered_customer_date` with `order_estimated_delivery_date` | `order_delivered_customer_date`, `order_estimated_delivery_date` | The same names in `olist_orders_dataset.csv` |
| Delivered flag | `dim_order_status.is_delivered` | `silver.orders.is_delivered` (1 when status is `delivered`) | `bronze.olist_orders.order_status` | `order_status` in `olist_orders_dataset.csv` |
| Payment amount | `fact_payments.payment_value` | `silver.order_payments.payment_value` converted to money | `bronze.olist_order_payments.payment_value` | `payment_value` in `olist_order_payments_dataset.csv` |
| Instalments | `fact_payments.payment_installments` | `silver.order_payments.payment_installments` converted to a whole number | `bronze.olist_order_payments.payment_installments` | `payment_installments` in `olist_order_payments_dataset.csv` |
| Payment method | `dim_payment_type.payment_type` | `silver.order_payments.payment_type` (`not_defined` becomes `Unknown`) | `bronze.olist_order_payments.payment_type` | `payment_type` in `olist_order_payments_dataset.csv` |
| Review score | `fact_reviews.review_score` | `silver.order_reviews.review_score` after removing duplicate reviews | `bronze.olist_order_reviews.review_score` | `review_score` in `olist_order_reviews_dataset.csv` |
| English category | `dim_product.product_category_name_english` | `silver.products.product_category_name_english` from the lookup in `silver.category_translation`, `Unknown` if missing | `bronze.olist_products.product_category_name` and the translation table | `product_category_name` and `product_category_name_english` |
| Real customer | `dim_customer.customer_unique_id` | `silver.customers.customer_unique_id` trimmed | `bronze.olist_customers.customer_unique_id` | `customer_unique_id` in `olist_customers_dataset.csv` |
| Customer state | `dim_customer.customer_state` | `silver.customers.customer_state` in capitals | `bronze.olist_customers.customer_state` | `customer_state` in `olist_customers_dataset.csv` |
| Seller state | `dim_seller.seller_state` | `silver.sellers.seller_state` in capitals | `bronze.olist_sellers.seller_state` | `seller_state` in `olist_sellers_dataset.csv` |
| Month for trends | `dim_date.year_month` | Not applicable | Not applicable | Generated by the calendar script |

---

## 10. Consumption Lineage: From Gold to Dashboards

The Gold layer feeds both the T-SQL analytics queries (`06_analytics_queries.sql`) and the Power BI dashboards. Every dashboard figure can be traced back through the Gold tables listed below.

```mermaid
flowchart LR
    subgraph GOLD["GOLD LAYER"]
        fs["fact_sales"]
        fp["fact_payments"]
        fr["fact_reviews"]
        dd["dim_date"]
        dp["dim_product"]
        dsel["dim_seller"]
        dc["dim_customer"]
        dos["dim_order_status"]
        dpt["dim_payment_type"]
    end

    subgraph P1["PAGE 1: Executive Overview"]
        v1["Revenue and orders by month"]
        v2["Top product categories"]
        v3["Top 10 sellers and review score"]
        k1["Six KPI cards"]
    end

    subgraph P2["PAGE 2: Logistics"]
        v4["Late delivery % by state"]
        v5["Delivery days, top 10 routes"]
        v8["Review score, late vs on time"]
    end

    subgraph P3["PAGE 3: Customer Performance"]
        v6["Payment mix and instalments"]
        v7["Repeat vs one time customers"]
    end

    fs --> v1
    dd --> v1
    fs --> v2
    dp --> v2
    fs --> v3
    dsel --> v3
    fr --> v3
    fs --> v4
    dc --> v4
    dos --> v4
    fs --> v5
    dsel --> v5
    dc --> v5
    fs --> v8
    fr --> v8
    dos --> v8
    fp --> v6
    dpt --> v6
    fs --> v7
    dc --> v7
    fs --> k1
    fr --> k1
    dc --> k1
```

### 10.1 Business question lineage

| # | Business question | SQL query | Gold tables used | Dashboard visual | Page |
|---|---|---|---|---|---|
| 1 | Monthly revenue and orders, 2017 to 2018 | Q1 | `fact_sales`, `dim_date` | Monthly Revenue and Order Count Trend | 1 |
| 2 | Top 10 product categories by revenue | Q2 | `fact_sales`, `dim_product` | Revenue by English Product Category Name | 1 |
| 3 | Top 10 sellers and average review score | Q3 | `fact_sales`, `dim_seller`, `fact_reviews` | Top 10 Sellers by Revenue and Avg Review Score | 1 |
| 4 | Late deliveries by customer state | Q4 | `fact_sales`, `dim_customer`, `dim_order_status` | Late Delivery % by Customer State | 2 |
| 5 | Delivery days, top 10 routes | Q5 | `fact_sales`, `dim_seller`, `dim_customer`, `dim_order_status` | Avg Delivery Days: Top 10 Shipping Routes | 2 |
| 6 | Payment mix and instalments | Q6 | `fact_payments`, `dim_payment_type` | Payment Revenue by Type, Avg Instalments, Payment Summary | 3 |
| 7 | Repeat customer rate | Q7 | `fact_sales`, `dim_customer` | Repeat Customer Rate cards and Repeat vs One-Time donut | 3 |
| 8 | Does late delivery hurt reviews? | Q8 | `fact_sales`, `fact_reviews`, `dim_order_status` | Avg Review Score, Late vs On-Time, and One-Star Rate cards | 2 |

### 10.2 Power BI measure lineage

| Measure | Built from | Gold columns |
|---|---|---|
| Total Revenue | Sum of item value | `fact_sales.total_item_value` |
| Total Orders | Distinct count of orders | `fact_sales.order_id` |
| Average Order Value | Total Revenue divided by Total Orders | `fact_sales.total_item_value`, `order_id` |
| Late Delivery % | Late delivered orders over delivered orders | `fact_sales.is_late`, `dim_order_status.is_delivered` |
| Average Review Score | Average rating | `fact_reviews.review_score` |
| Avg Delivery Days (Route) | Average of days per distinct delivered order | `fact_sales.days_to_deliver`, `dim_seller.seller_state`, `dim_customer.customer_state` |
| One-Star Rate (On-Time and Late) | Reviews scored 1 over all reviews, split by `is_late` | `fact_reviews.review_score`, `fact_sales.is_late` |
| Total Payment Revenue | Sum of payments | `fact_payments.payment_value` |
| Average Installments | Average of instalments | `fact_payments.payment_installments` |
| Unique Customers | Distinct count of real people | `dim_customer.customer_unique_id` |
| Repeat Customers and Repeat Customer Rate | People with more than one distinct order | `dim_customer.customer_unique_id`, `fact_sales.order_id` |
| Avg Customer Lifetime Value | Spend of known customers over Unique Customers | `fact_sales.total_item_value`, `dim_customer.customer_unique_id` |

Dashboard filters **Calendar Year** and **Order Status** come from `dim_date.calendar_year` and `dim_order_status.order_status`.

---

## 11. Audit, Logging and Quality Lineage

### 11.1 Audit tables

| Table | What it captures | Purpose |
|---|---|---|
| `etl.batch_log` | `batch_id`, `start_ts`, `end_ts`, `status` | One row per run of the master package. Status moves from `RUNNING` to `SUCCEEDED` or `FAILED`. |
| `etl.load_log` | `batch_id`, package, table name, `rows_read`, `rows_written`, `rows_error`, timestamp | One row per table load, which supports row count reconciliation |
| `etl.error_rows` | `batch_id`, table name, error code, error column, raw row | Keeps every rejected Silver row so nothing is lost silently |

### 11.2 Logged table loads

| Layer | Tables logged |
|---|---|
| Bronze | 9 |
| Silver | 9 |
| Gold dimensions | 7 |
| Gold facts | 3 |
| **Total** | **28** |

### 11.3 Batch lineage

```mermaid
sequenceDiagram
    participant M as 00_master.dtsx
    participant BL as etl.batch_log
    participant P as Child packages
    participant LL as etl.load_log
    participant ER as etl.error_rows

    M->>BL: Create batch_id, status RUNNING
    M->>P: Run Bronze, Silver, Gold dimensions, Gold facts (pass batch_id)
    P->>LL: Write rows read, written and rejected for each table
    P->>ER: Write rejected Silver rows
    alt All steps succeeded
        M->>BL: Set status SUCCEEDED
    else Any step failed
        M->>BL: Set status FAILED
    end
    M->>BL: Stamp end_ts
```

### 11.4 Data quality check lineage

The 10 automated checks in `Tests/data_quality_checks.sql` read from the audit tables and from each layer. `Tests/data_quality_scorecard.sql` shows the same checks as a single PASS or FAIL list.

| Check | Layer tested | Tables read |
|---|---|---|
| 1. Bronze rows equal the rows in the CSV files | Bronze and audit | `etl.load_log` |
| 2. No duplicate `review_id` | Silver | `silver.order_reviews` |
| 3. One row per postal code prefix | Silver | `silver.geolocation` |
| 4. No missing business keys in dimensions | Gold | All 7 dimensions |
| 5. Every surrogate key is unique | Gold | All 7 dimensions |
| 6. No orphan keys in facts | Gold | 3 facts and their dimensions |
| 7. Gold sales price equals Silver item price | Silver and Gold | `silver.order_items`, `gold.fact_sales` |
| 8. Gold payments equal Silver payments | Silver and Gold | `silver.order_payments`, `gold.fact_payments` |
| 9. One current row per customer | Gold | `gold.dim_customer` |
| 10. No negative prices or delivery costs | Silver | `silver.order_items` |

---

## 12. Design Guarantees

| Guarantee | How the lineage supports it |
|---|---|
| **Re-runnable** | Bronze, Silver and the Gold facts are truncated and rebuilt, and Gold dimensions use merge logic. Running the master package again gives the same counts. |
| **Stable keys** | Dimensions are never truncated, so a surrogate key keeps the same meaning across runs. |
| **No silent data loss** | Rejected Silver rows go to `etl.error_rows`. Unresolved Gold lookups go to the `-1` Unknown member. |
| **Full traceability** | Every row carries a batch ID, and Bronze rows also carry the source file name. |
| **No hard coded paths** | The CSV folder is supplied through the project parameter `p_source_folder`. |
| **Original data untouched** | Bronze keeps the raw values. Cleaning happens only in Silver. |
| **Consistent naming** | Lower case snake_case for all schemas, tables and columns. |

---

## 13. Impact Analysis

Use this table to see what is affected when something upstream changes.

| If this changes | These are affected | What to review |
|---|---|---|
| `olist_orders_dataset.csv` (new column, new date format or new status) | `bronze.olist_orders`, `silver.orders`, `dim_order_status`, `dim_customer` (valid from), all 3 facts | Silver date conversions, the `is_delivered` rule, the delivery calculations, Late Delivery % |
| `olist_order_items_dataset.csv` | `bronze.olist_order_items`, `silver.order_items`, `fact_sales` | Price and freight conversions, Total Revenue, Average Order Value, top categories and sellers |
| `olist_order_payments_dataset.csv` | `bronze.olist_order_payments`, `silver.order_payments`, `dim_payment_type`, `fact_payments` | Payment type mapping, Payment Share %, Average Installments |
| `olist_order_reviews_dataset.csv` | `bronze.olist_order_reviews`, `silver.order_reviews`, `fact_reviews` | De-duplication rule, Average Review Score, One-Star Rate |
| `olist_customers_dataset.csv` | `bronze.olist_customers`, `silver.customers`, `dim_customer`, all 3 facts | Customer history logic, Unique Customers, Repeat Customer Rate |
| `olist_geolocation_dataset.csv` | `bronze.olist_geolocation`, `silver.geolocation`, `dim_geography`, `dim_customer`, `dim_seller` | Postal code padding, one row per prefix |
| `olist_products_dataset.csv` or the translation file | `silver.products`, `dim_product`, `fact_sales` | English category lookup, the Unknown category, Top 10 Categories |
| `olist_sellers_dataset.csv` | `silver.sellers`, `dim_seller`, `fact_sales` | Seller state, top sellers, delivery routes |
| A Silver column is renamed or removed | The Gold dimension or fact that reads it, plus its Power BI measures | The source query and lookups in the Gold packages |
| A Gold column is renamed or removed | Power BI measures, visuals and the analytics queries that use it | `06_analytics_queries.sql` and the data model in Power BI |
| `is_delivered` or `is_late` logic | Late Delivery %, Avg Delivery Days, One-Star Rate, Q4, Q5 and Q8 | All delivery and review visuals on Page 2 |

---

## 14. Design Notes and Known Limitations

These notes record how the current design behaves, so that nobody is surprised later.

1. **Facts point to the current customer version.** `dim_customer` keeps a row for each city and state a customer has had, with `valid_from`, `valid_to` and `is_current`. The fact tables, however, look up `customer_key` using `is_current = 1`. All of a customer's orders are therefore reported under their latest city and state. This keeps counts simple, but it means a sale is not reported under the place where the customer lived at the time. Matching the version valid on the purchase date would need the lookup to use `valid_from` and `valid_to`.
2. **Quality checks run separately.** The 10 checks are scripts in the `Tests` folder. They read the latest batch from the audit tables, but they are not a step inside the master package, so a run can be marked `SUCCEEDED` before the checks are run. Running the scorecard after each load is recommended.
3. **`dim_date` has no source file.** It is generated by a script for 2016 to 2019. Any order outside that range would attach to the `-1` Unknown date.
4. **Gold facts are rebuilt in full.** Facts are truncated and reloaded on every run, so no history is kept in the fact tables themselves.
5. **Silver is rebuilt from Bronze.** Both Bronze and Silver are truncated on every run. The original CSV files are the only permanent record of the raw data.
6. **Cancelled orders have empty delivery fields.** `days_to_deliver`, `delivery_delay_days` and `is_late` are empty for orders that were not delivered, so they are excluded from delivery measures by design.

---

## 15. End to End Summary

| Stage | Input | Main activity | Output |
|---|---|---|---|
| **Source** | Olist public data | Provides the original e-commerce records | 9 CSV files |
| **Bronze** | 9 CSV files | Truncate and fast load, keep raw values, add lineage metadata | 9 Bronze tables |
| **Silver** | Bronze tables | Clean, de-duplicate, convert types, translate categories, route rejected rows | 9 Silver tables and rejected rows |
| **Gold dimensions** | Silver tables and a generated calendar | Build reference tables, assign surrogate keys, keep customer history | 7 dimensions |
| **Gold facts** | Silver tables and Gold dimensions | Resolve keys, apply Unknown fallbacks, calculate delivery measures | 3 facts |
| **Audit** | Master and child package runs | Record batch status, row counts and rejected rows | `etl.batch_log`, `etl.load_log`, `etl.error_rows` |
| **Quality** | Every layer | Run 10 automated checks and report PASS or FAIL | Scorecard |
| **Consumption** | Gold dimensions and facts | Answer 8 business questions in SQL and Power BI | 3 dashboard pages |

---

*Lineage coverage: Source, Bronze, Silver, Gold, Consumption, including audit logging, rejected row handling and quality checks.*
