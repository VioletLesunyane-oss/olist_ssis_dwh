# Data Dictionary: Olist E-Commerce Data Warehouse

This dictionary explains every table, column and business measure in the Olist data warehouse in plain language. It is written for anyone who needs to understand the data, whether or not they work with databases.

If you need the exact technical details of every column in the Bronze and Silver layers, such as data types and constraints, see the companion file `data_dictionary.md` in this folder. This document focuses on the **Gold layer** (the tables that reports and dashboards use) and on the **business measures** shown in the Power BI dashboards.

---

## Table of Contents

1. [How to Read This Dictionary](#1-how-to-read-this-dictionary)
2. [The Warehouse at a Glance](#2-the-warehouse-at-a-glance)
3. [How the Tables Connect](#3-how-the-tables-connect)
4. [Dimension Tables (The Details)](#4-dimension-tables-the-details)
5. [Fact Tables (The Events)](#5-fact-tables-the-events)
6. [Special Values and Rules to Know](#6-special-values-and-rules-to-know)
7. [Business Measures Used in Power BI](#7-business-measures-used-in-power-bi)
8. [Quick Lookup: Where Do I Find...?](#8-quick-lookup-where-do-i-find)
9. [Earlier Layers in Brief (ETL, Bronze, Silver)](#9-earlier-layers-in-brief-etl-bronze-silver)
10. [Data Quirks I Fixed Along the Way](#10-data-quirks-i-fixed-along-the-way)

---

## 1. How to Read This Dictionary

| Word | Meaning |
|---|---|
| **Table** | A grid of information, like one sheet in a spreadsheet |
| **Column** | One kind of information in a table, such as a price or a city |
| **Row** | One record in a table, such as one sale |
| **Grain** | What one row in a table stands for. For example, "one row per item sold" |
| **Key** | A unique number or code that identifies a row and lets tables link together |
| **Dimension table** | Describes who, what, where and when |
| **Fact table** | Records events and measurements, such as sales, payments and reviews |

**Data types used in this document**

| Type | Meaning | Example |
|---|---|---|
| Text | Letters, numbers or symbols | `SP` |
| Whole number | A number without decimals | `3` |
| Money | A number with two decimals, in Brazilian Reais (BRL) | `129.90` |
| Date | A calendar day | `2017-03-15` |
| Date and time | A day with a time of day | `2017-03-15 14:32:00` |
| Yes or No | Stored as `1` for Yes and `0` for No | `1` |

All example values are illustrations to show the format. They are not rows taken from the data.

---

## 2. The Warehouse at a Glance

The warehouse is called `olist_dwh`. It has four work areas, called schemas.

| Area | Purpose | Tables |
|---|---|---|
| `etl` | The logbook: records every run, row counts and rejected rows | 3 |
| `bronze` | Raw copies of the 9 original CSV files, untouched | 9 |
| `silver` | The same data after cleaning and standardising | 9 |
| `gold` | Business ready star schema used by reports | 10 (7 dimensions and 3 facts) |

**The Gold tables**

| Table | Type | One row stands for | Answers |
|---|---|---|---|
| `dim_date` | Dimension | One calendar day (2016 to 2019) | When? |
| `dim_customer` | Dimension | One version of a customer (city and state) | Who bought? |
| `dim_seller` | Dimension | One seller | Who sold? |
| `dim_product` | Dimension | One product | What was bought? |
| `dim_geography` | Dimension | One postal code prefix | Where? |
| `dim_order_status` | Dimension | One order status | What stage is the order in? |
| `dim_payment_type` | Dimension | One payment method | How was it paid? |
| `fact_sales` | Fact | One item purchased within an order | How much was sold and how fast was it delivered? |
| `fact_payments` | Fact | One payment line of an order | How was it paid and in how many instalments? |
| `fact_reviews` | Fact | One customer review | How satisfied was the customer? |

---

## 3. How the Tables Connect

The model is a **Star Schema**: the fact tables sit in the middle and the dimension tables surround them. Each fact row carries a key that points to a row in each dimension table.

<p align="center">
  <img src="olist_dwh_star_schema.PNG" alt="Star schema of the Olist data warehouse" width="85%">
</p>

| Fact table | Links to | Using this column |
|---|---|---|
| `fact_sales` | `dim_date` | `date_key` |
| `fact_sales` | `dim_customer` | `customer_key` |
| `fact_sales` | `dim_product` | `product_key` |
| `fact_sales` | `dim_seller` | `seller_key` |
| `fact_sales` | `dim_order_status` | `order_status_key` |
| `fact_payments` | `dim_date` | `date_key` |
| `fact_payments` | `dim_customer` | `customer_key` |
| `fact_payments` | `dim_payment_type` | `payment_type_key` |
| `fact_reviews` | `dim_date` | `date_key` |
| `fact_reviews` | `dim_customer` | `customer_key` |
| `dim_customer` | `dim_geography` | `geography_key` |
| `dim_seller` | `dim_geography` | `geography_key` |

`order_id` is also stored in all three fact tables. It is not a link to a dimension. It simply identifies the order and is used to connect reviews and payments to sales when needed (see [section 6](#6-special-values-and-rules-to-know)).

Every Gold table also carries two housekeeping columns, `dwh_load_ts` (when the row was loaded) and `dwh_batch_id` (which pipeline run loaded it). They are explained in [section 6](#6-special-values-and-rules-to-know) and are not repeated in each table below.

---

## 4. Dimension Tables (The Details)

### 4.1 `gold.dim_date`

**What it describes:** every calendar day from 2016 to 2019, so any sale, payment or review can be grouped by day, month, quarter or year.
**One row stands for:** one calendar day.

| Column | Type | What it means | Example |
|---|---|---|---|
| `date_key` | Whole number | Unique number for the day. `-1` is the Unknown row. | `412` |
| `full_date` | Date | The calendar date | `2017-03-15` |
| `calendar_year` | Whole number | The year | `2017` |
| `calendar_quarter` | Whole number | The quarter of the year, 1 to 4 | `1` |
| `calendar_month` | Whole number | The month number, 1 to 12 | `3` |
| `month_name` | Text | The name of the month | `March` |
| `year_month` | Text | Year and month together, used for monthly trends | `2017-03` |
| `day_of_month` | Whole number | The day of the month, 1 to 31 | `15` |
| `day_of_week` | Whole number | Day of the week: 1 is Monday and 7 is Sunday | `3` |
| `day_name` | Text | The name of the day | `Wednesday` |
| `is_weekend` | Yes or No | `1` for Saturday and Sunday, otherwise `0` | `0` |

### 4.2 `gold.dim_customer`

**What it describes:** the people who bought. Olist gives a customer a new ID for every order, so this table uses the customer's permanent ID (`customer_unique_id`) to recognise the same person across orders.
**One row stands for:** one version of a customer. If a customer moves to a new city or state, a new row is added and the old row is kept as history. This is called a *Slowly Changing Dimension Type 2*.

| Column | Type | What it means | Example |
|---|---|---|---|
| `customer_key` | Whole number | Unique number for this version of the customer. `-1` is the Unknown row. | `5021` |
| `customer_unique_id` | Text | The permanent ID of the real person. Use this to count real customers. | `861eff4711a5...` |
| `geography_key` | Whole number | Link to the customer's postal code in `dim_geography`. `-1` if not found. | `1187` |
| `customer_city` | Text | City for this version of the customer | `Sao Paulo` |
| `customer_state` | Text | Two letter state code for this version | `SP` |
| `valid_from` | Date and time | When this version began (the purchase time of the first order seen at this city and state) | `2017-03-15 14:32:00` |
| `valid_to` | Date and time | When this version ended. `9999-12-31` means it is still the current one. | `9999-12-31 00:00:00` |
| `is_current` | Yes or No | `1` for the latest version of the customer, otherwise `0` | `1` |

### 4.3 `gold.dim_seller`

**What it describes:** the shops that sell on Olist.
**One row stands for:** one seller.

| Column | Type | What it means | Example |
|---|---|---|---|
| `seller_key` | Whole number | Unique number for the seller. `-1` is the Unknown row. | `87` |
| `seller_id` | Text | The seller's original ID from Olist | `4869f7a5dfa2...` |
| `geography_key` | Whole number | Link to the seller's postal code in `dim_geography`. `-1` if not found. | `903` |
| `seller_city` | Text | The seller's city | `Campinas` |
| `seller_state` | Text | The seller's two letter state code | `SP` |

### 4.4 `gold.dim_product`

**What it describes:** the products sold, including a category name in English.
**One row stands for:** one product.

| Column | Type | What it means | Example |
|---|---|---|---|
| `product_key` | Whole number | Unique number for the product. `-1` is the Unknown row. | `2304` |
| `product_id` | Text | The product's original ID from Olist | `1e9e8ef04dbc...` |
| `product_category_name` | Text | Category in Portuguese. `Unknown` when missing. | `beleza_saude` |
| `product_category_name_english` | Text | Category in English. `Unknown` when missing. | `health_beauty` |
| `product_name_length` | Whole number | Number of characters in the product name | `40` |
| `product_description_length` | Whole number | Number of characters in the product description | `287` |
| `product_photos_qty` | Whole number | Number of photos on the listing | `1` |
| `product_weight_g` | Whole number | Weight in grams | `225` |
| `product_length_cm` | Whole number | Length in centimetres | `16` |
| `product_height_cm` | Whole number | Height in centimetres | `10` |
| `product_width_cm` | Whole number | Width in centimetres | `14` |

### 4.5 `gold.dim_geography`

**What it describes:** locations in Brazil, identified by the first five digits of the postal code.
**One row stands for:** one postal code prefix. The original data held about a million repeated coordinate readings. I reduced them to one average position per prefix.

| Column | Type | What it means | Example |
|---|---|---|---|
| `geography_key` | Whole number | Unique number for the location. `-1` is the Unknown row. | `1187` |
| `zip_code_prefix` | Text | The five digit postal code prefix, with the leading zero kept | `01046` |
| `latitude` | Decimal | Average latitude of all readings for the prefix | `-23.545621` |
| `longitude` | Decimal | Average longitude of all readings for the prefix | `-46.639292` |
| `city` | Text | The most common city name for the prefix | `Sao Paulo` |
| `state` | Text | The two letter state code, in capitals | `SP` |

### 4.6 `gold.dim_order_status`

**What it describes:** the stage an order has reached.
**One row stands for:** one order status.

| Column | Type | What it means | Example |
|---|---|---|---|
| `order_status_key` | Whole number | Unique number for the status. `-1` is the Unknown row. | `4` |
| `order_status` | Text | The status name in lower case, such as `delivered`, `shipped`, `canceled`, `approved`, `created`, `invoiced`, `processing` or `unavailable` | `delivered` |
| `is_delivered` | Yes or No | `1` when the status is `delivered`, otherwise `0` | `1` |

### 4.7 `gold.dim_payment_type`

**What it describes:** the ways a customer can pay.
**One row stands for:** one payment method.

| Column | Type | What it means | Example |
|---|---|---|---|
| `payment_type_key` | Whole number | Unique number for the method. `-1` is the Unknown row. | `1` |
| `payment_type` | Text | The method: `credit_card`, `boleto` (a Brazilian bank slip), `voucher`, `debit_card` or `Unknown` | `credit_card` |

---

## 5. Fact Tables (The Events)

### 5.1 `gold.fact_sales`

**What it records:** every item sold, with its money values and its delivery performance.
**One row stands for:** one item purchased within an order. An order with three items has three rows.
**Identified by:** `order_id` together with `order_item_id`.

| Column | Type | What it means | Example |
|---|---|---|---|
| `order_id` | Text | The order this item belongs to | `e481f51cbdc5...` |
| `order_item_id` | Whole number | The item's number within the order (1, 2, 3 and so on) | `1` |
| `date_key` | Whole number | Link to `dim_date` for the purchase day. `-1` if missing. | `412` |
| `customer_key` | Whole number | Link to `dim_customer`. It points to the customer's current version, meaning the latest city and state on record. `-1` if missing. | `5021` |
| `product_key` | Whole number | Link to `dim_product`. `-1` if missing. | `2304` |
| `seller_key` | Whole number | Link to `dim_seller`. `-1` if missing. | `87` |
| `order_status_key` | Whole number | Link to `dim_order_status`. `-1` if missing. | `4` |
| `price` | Money | The price of the item | `129.90` |
| `freight_value` | Money | The delivery cost charged for the item | `12.00` |
| `total_item_value` | Money | `price` plus `freight_value` | `141.90` |
| `order_purchase_ts` | Date and time | When the customer placed the order | `2017-03-15 14:32:00` |
| `order_delivered_customer_date` | Date and time | When the order reached the customer. Empty if it was not delivered. | `2017-03-22 10:05:00` |
| `order_estimated_delivery_date` | Date and time | The delivery date promised to the customer | `2017-03-30 00:00:00` |
| `days_to_deliver` | Whole number | Days from purchase to delivery. Empty if not delivered. | `7` |
| `delivery_delay_days` | Whole number | Days compared with the promise. Negative means early and positive means late. Empty if not delivered. | `-8` |
| `is_late` | Yes or No | `1` if delivered after the promised date, `0` if on time. Empty if not delivered. | `0` |

### 5.2 `gold.fact_payments`

**What it records:** how each order was paid for.
**One row stands for:** one payment line. An order paid with two methods has two rows.
**Identified by:** `order_id` together with `payment_sequential`.

| Column | Type | What it means | Example |
|---|---|---|---|
| `order_id` | Text | The order that was paid for | `e481f51cbdc5...` |
| `payment_sequential` | Whole number | The number of the payment line when several methods are used (1, 2, 3 and so on) | `1` |
| `date_key` | Whole number | Link to `dim_date` for the purchase day. `-1` if missing. | `412` |
| `customer_key` | Whole number | Link to `dim_customer`. `-1` if missing. | `5021` |
| `payment_type_key` | Whole number | Link to `dim_payment_type`. `-1` if missing. | `1` |
| `payment_installments` | Whole number | How many instalments the customer chose | `3` |
| `payment_value` | Money | The amount paid | `141.90` |

### 5.3 `gold.fact_reviews`

**What it records:** how satisfied customers were.
**One row stands for:** one customer review. A review belongs to an order, not to a single item.
**Identified by:** `review_id`.

| Column | Type | What it means | Example |
|---|---|---|---|
| `review_id` | Text | Unique ID of the review | `7bc2406110b9...` |
| `order_id` | Text | The order that was reviewed | `e481f51cbdc5...` |
| `date_key` | Whole number | Link to `dim_date` for the day the survey was sent. `-1` if missing. | `430` |
| `customer_key` | Whole number | Link to `dim_customer` for the customer who placed the order. `-1` if missing. | `5021` |
| `review_score` | Whole number | The rating from 1 (worst) to 5 (best) | `5` |
| `review_creation_date` | Date and time | When the satisfaction survey was sent | `2017-03-23 00:00:00` |
| `review_answer_timestamp` | Date and time | When the customer answered | `2017-03-24 09:12:00` |

---

## 6. Special Values and Rules to Know

**The "Unknown" safety net (`-1`)**
Every dimension table has one special row numbered `-1` and labelled `Unknown`. When a detail is missing, the record is attached to this row instead of being dropped. Reports never break and nothing is lost. When counting real customers, sellers or products, exclude `-1`.

**Empty values (NULL)**
An empty delivery date, `days_to_deliver`, `delivery_delay_days` or `is_late` does not mean an error. It means the order was never delivered, for example because it was cancelled. These orders must be left out of delivery performance measures.

**The date `9999-12-31`**
In `dim_customer`, `valid_to = 9999-12-31` is a placeholder for "no end date yet". It marks the customer's current version.

**What counts as late**
An order is late (`is_late = 1`) when it was delivered after the estimated delivery date, which means `delivery_delay_days` is above 0.

**Why `fact_sales` has no payment amount**
One order can have several items and several payments. Joining them would count the same money more than once. Payments therefore live in their own table, `fact_payments`. Always add up each fact table on its own and never join `fact_sales` and `fact_payments` directly on `order_id`.

**Reviews belong to orders, not items**
To link a review to a seller, go through the distinct pairs of `order_id` and `seller_key` in `fact_sales`. Joining reviews straight onto item rows would repeat each review once per item.

**Counting orders versus items**
`fact_sales` has one row per item, so counting rows counts items. To count orders, count distinct `order_id` values.

**Which customer version a fact row points to**
`dim_customer` keeps a row for each city and state a customer has had. All three fact tables link to the customer's **current** version (`is_current = 1`), not the version that was valid on the purchase date. This means a customer's orders are all reported under their latest city and state. To report a sale by the place where the customer lived at the time, use `valid_from` and `valid_to` in `dim_customer` to find the matching version.

**Counting real customers**
`customer_key` changes when a customer moves, and Olist gives a new ID per order. To count real people, count distinct `customer_unique_id`.

**Housekeeping columns**
Every Gold table has `dwh_load_ts` (the date and time the row was loaded, set by SQL Server) and `dwh_batch_id` (the number of the pipeline run that loaded it, which matches `etl.batch_log`). They exist for traceability and are not used in reports.

---

## 7. Business Measures Used in Power BI

These are the calculated figures shown on the dashboards. Names match the dashboard labels. The calculation column explains each one in words. The exact formulas are in the project's DAX code.

### 7.1 Executive Overview page

| Measure | Plain meaning | How it is calculated | Source |
|---|---|---|---|
| **Total Revenue** | All money earned from items sold, including delivery charges | Sum of `total_item_value` | `fact_sales` |
| **Total Orders** | The number of different orders placed | Count of distinct `order_id` | `fact_sales` |
| **Average Order Value** | The average amount spent per order | Total Revenue divided by Total Orders | `fact_sales` |
| **Late Delivery %** | The share of delivered orders that arrived after the promised date | Late delivered orders divided by all delivered orders (orders with a delivery date) | `fact_sales` |
| **Average Review Score** | The average star rating customers gave | Average of `review_score` | `fact_reviews` |
| **Repeat Customer Rate** | The share of customers who bought more than once | Customers with more than one order divided by all unique customers | `fact_sales`, `dim_customer` |
| **Seller_Avg_Review_Score** | The average rating for the orders of one seller | Average `review_score` for the orders that include the seller | `fact_reviews`, `fact_sales` |

### 7.2 Logistics page

| Measure | Plain meaning | How it is calculated | Source |
|---|---|---|---|
| **Late Delivery % (by state)** | How often orders arrive late in each customer state | Late delivered orders divided by delivered orders, for each `customer_state` | `fact_sales`, `dim_customer` |
| **Shipping Route** | A label for the journey from seller to customer, such as `SP -> RJ` | Seller state and customer state joined together as text. Orders with an Unknown seller or customer are left blank. | `dim_seller`, `dim_customer` |
| **Route Orders** | How busy a route is | Count of distinct delivered orders on the route. Used to pick the top 10 routes. | `fact_sales` |
| **Avg Delivery Days (Route)** | How long delivery takes on a route | Average of `days_to_deliver` per distinct delivered order on the route | `fact_sales` |
| **Delivery Timeliness** | Whether an order was `On Time Delivery` or `Late Delivery` | Based on `is_late` for delivered orders | `fact_sales` |
| **Avg Review Score (Late vs On-Time)** | How delivery timing affects satisfaction | Average `review_score` for late orders and for on-time orders | `fact_reviews`, `fact_sales` |
| **One-Star Rate (On-Time)** | The share of unhappy reviews when delivery was on time | Reviews scored 1 divided by all reviews, for on-time delivered orders | `fact_reviews`, `fact_sales` |
| **One-Star Rate (Late)** | The share of unhappy reviews when delivery was late | Reviews scored 1 divided by all reviews, for late delivered orders | `fact_reviews`, `fact_sales` |

### 7.3 Customer Performance page

| Measure | Plain meaning | How it is calculated | Source |
|---|---|---|---|
| **Total Payment Revenue** | All money paid by customers, by payment method | Sum of `payment_value` | `fact_payments` |
| **Payment Share %** | How much of all payments each method makes up | Payment value of the method divided by total payment value | `fact_payments` |
| **Average Installments** | The typical number of instalments chosen | Average of `payment_installments` | `fact_payments` |
| **Unique Customers** | The number of real people who bought | Count of distinct `customer_unique_id`, excluding Unknown | `dim_customer`, `fact_sales` |
| **Repeat Customers** | People who placed more than one order | Count of `customer_unique_id` with more than one distinct order | `fact_sales`, `dim_customer` |
| **One-Time Customers** | People who bought only once | Unique Customers minus Repeat Customers | `fact_sales`, `dim_customer` |
| **Avg Customer Lifetime Value** | The average total spend per customer | Total spend of known customers divided by Unique Customers | `fact_sales`, `dim_customer` |

### 7.4 Dashboard filters

| Filter | What it does | Based on |
|---|---|---|
| **Calendar Year** | Limits every page to one or more years (2016 to 2019) | `dim_date.calendar_year` |
| **Order Status** | Limits every page to one or more order stages | `dim_order_status.order_status` |

---

## 8. Quick Lookup: Where Do I Find...?

| I want to know | Table | Column or measure |
|---|---|---|
| How much was sold in a month | `fact_sales` and `dim_date` | `total_item_value` by `year_month` |
| The best selling categories | `fact_sales` and `dim_product` | `total_item_value` by `product_category_name_english` |
| A seller's location | `dim_seller` | `seller_city`, `seller_state` |
| Which orders were late | `fact_sales` | `is_late` |
| How long delivery took | `fact_sales` | `days_to_deliver` |
| How much later than promised | `fact_sales` | `delivery_delay_days` |
| How customers paid | `fact_payments` and `dim_payment_type` | `payment_type`, `payment_value` |
| How many instalments were chosen | `fact_payments` | `payment_installments` |
| Customer satisfaction | `fact_reviews` | `review_score` |
| Where a customer lives | `dim_customer` | `customer_city`, `customer_state` |
| A customer's earlier addresses | `dim_customer` | rows with the same `customer_unique_id` and different `valid_from` |
| Whether an order was delivered | `dim_order_status` | `is_delivered` |
| Day of the week of an order | `dim_date` | `day_name`, `is_weekend` |

---

## 9. Earlier Layers in Brief (ETL, Bronze, Silver)

For column by column details, see `data_dictionary.md`.

### 9.1 ETL logbook (`etl` schema)

| Table | What it holds | One row stands for |
|---|---|---|
| `etl.batch_log` | Start time, end time and status (`running`, `succeeded` or `failed`) of each pipeline run | One pipeline run |
| `etl.load_log` | Rows read, rows written and rows rejected for each table loaded | One table in one run |
| `etl.error_rows` | A copy of every row that could not be understood, with the reason | One rejected row |

The logbook is never emptied. A new batch number is created each run.

### 9.2 Bronze layer (raw copies)

Every Bronze table is an exact copy of a source file. All columns are stored as text. Three columns are added to each row: when it was loaded, which file it came from and which run loaded it. The tables are emptied and reloaded on every run.

| Bronze table | Source file | Contents |
|---|---|---|
| `bronze.olist_customers` | `olist_customers_dataset.csv` | Customer records, one per order |
| `bronze.olist_geolocation` | `olist_geolocation_dataset.csv` | Raw coordinate readings |
| `bronze.olist_orders` | `olist_orders_dataset.csv` | Orders and their dates |
| `bronze.olist_order_items` | `olist_order_items_dataset.csv` | Items within orders |
| `bronze.olist_order_payments` | `olist_order_payments_dataset.csv` | Payments |
| `bronze.olist_order_reviews` | `olist_order_reviews_dataset.csv` | Customer reviews |
| `bronze.olist_products` | `olist_products_dataset.csv` | Products |
| `bronze.olist_sellers` | `olist_sellers_dataset.csv` | Sellers |
| `bronze.product_category_name_translation` | `product_category_name_translation.csv` | Portuguese to English category names |

### 9.3 Silver layer (cleaned data)

Silver tables hold the same information after cleaning. Text is trimmed, numbers and dates have real types, and bad rows are sent to `etl.error_rows`.

| Silver table | What was done |
|---|---|
| `silver.customers` | Postal codes padded to 5 digits, city names tidied, state codes in capitals |
| `silver.sellers` | Same tidying as customers |
| `silver.geolocation` | About a million readings reduced to one average position per postal code |
| `silver.orders` | Dates converted from text, a delivered flag added, empty delivery dates kept for cancelled orders |
| `silver.order_items` | Numbers converted, `total_item_value` calculated as price plus delivery cost |
| `silver.order_payments` | Numbers converted |
| `silver.order_reviews` | Duplicate reviews removed, keeping the most recent |
| `silver.products` | Misspelt columns corrected, English category added, missing categories marked `Unknown` |
| `silver.category_translation` | Two missing translations added: `pc_gamer` and `kitchen_portables_and_food_preparators` |

---

## 10. Data Quirks I Fixed Along the Way

| The quirk in the raw data | Where I fixed it | The fix |
|---|---|---|
| Postal codes lost their leading zero, for example `1046` | Silver | Padded to five digits: `01046` |
| Inconsistent city capitalisation and extra spaces | Silver | Trimmed and standardised |
| State codes in mixed case | Silver | Converted to capitals |
| Around one million repeated location readings | Silver | One average position per postal code |
| The same review appearing more than once | Silver | Kept only the latest version |
| Misspelt column names (`lenght`) | Silver | Renamed to `length` |
| Two product categories with no English name | Silver | Translations added by hand |
| Products with no category | Silver | Labelled `Unknown` |
| Dates and numbers stored as text | Silver | Converted to real dates and numbers |
| Cancelled orders have no delivery date | Silver and Gold | Left empty on purpose and excluded from delivery measures |
| Customers get a new ID with every order | Gold | Real people tracked with `customer_unique_id` |
| Customers who move house | Gold | History kept with `valid_from`, `valid_to` and `is_current` |
| Missing details such as an unknown seller | Gold | Attached to the `-1` Unknown row |
