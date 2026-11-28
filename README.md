<p align="center">
  <img src="Docs/readme_banner.jpg" alt="Olist E-Commerce Data Warehouse banner" width="100%">
</p>

<h1 align="center">Olist E-Commerce Data Warehouse</h1>

<p align="center">
  <b>Turning 9 messy spreadsheets into one trusted source of business answers</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Database-SQL%20Server-1A3637?style=for-the-badge" alt="SQL Server">
  <img src="https://img.shields.io/badge/Pipeline-SSIS-415959?style=for-the-badge" alt="SSIS">
  <img src="https://img.shields.io/badge/Reporting-Power%20BI-678180?style=for-the-badge" alt="Power BI">
  <img src="https://img.shields.io/badge/Dataset-Olist%20Brazil-8FA2A0?style=for-the-badge" alt="Olist dataset">
</p>

---

## Table of Contents

1. [Introduction](#introduction)
2. [The Business Problem](#the-business-problem)
3. [The Project at a Glance](#the-project-at-a-glance)
4. [The Architecture](#the-architecture)
5. [Repository Structure](#repository-structure)
6. [Phase by Phase Walkthrough](#phase-by-phase-walkthrough)
   - [Phase 0: Preparing the Warehouse](#phase-0-preparing-the-warehouse)
   - [Phase 1: Bronze Layer, Collecting the Raw Data](#phase-1-bronze-layer-collecting-the-raw-data)
   - [Phase 2: Silver Layer, Cleaning the Data](#phase-2-silver-layer-cleaning-the-data)
   - [Phase 3: Gold Layer, Organising Data for Reporting](#phase-3-gold-layer-organising-data-for-reporting)
   - [Phase 4: The Master Switch](#phase-4-the-master-switch)
   - [Phase 5: Checking the Quality](#phase-5-checking-the-quality)
   - [Phase 6: Answering the Business Questions](#phase-6-answering-the-business-questions)
   - [Phase 7: The Power BI Dashboards](#phase-7-the-power-bi-dashboards)
7. [What the Data Told Me](#what-the-data-told-me)
8. [How to Run This Project](#how-to-run-this-project)
9. [Plain English Glossary](#plain-english-glossary)
10. [Tools Used](#tools-used)

---

## Introduction

This project is an end to end business intelligence solution built on the public dataset of Olist, a Brazilian online marketplace. The dataset describes roughly 100,000 real orders, but the information is spread across nine separate files covering customers, orders, items, payments, reviews, products, sellers and locations. In that raw form it contains duplicated records, missing and inconsistent values, and dates stored as plain text, so no single file can answer a business question on its own.

To solve this, I designed and built a data warehouse that collects the raw files, cleans and standardises them, and organises them into a structure made for reporting. The warehouse follows the Medallion Architecture, which moves data through three stages: Bronze (raw), Silver (cleaned) and Gold (ready for reporting). The whole process is automated with SQL Server Integration Services (SSIS), records every run in an audit log, and is verified by 10 automated quality checks, so the results are accurate, traceable and repeatable.

On top of the warehouse, I built a three page Power BI report that answers eight defined business questions. They cover revenue trends, product and seller performance, delivery speed, customer satisfaction, payment behaviour and customer retention. Decision makers can explore the answers with simple filters and no technical knowledge.

This document is written for a general audience. It follows the project phase by phase, explains what I did and why in everyday language, and presents the results. Any technical term is explained in the glossary at the end.

Data Source: 🔗 https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce

---

## The Business Problem

**Olist** is an online marketplace in Brazil. It connects small shops with customers across the country. Its public data holds around **100,000 real orders** spread over **9 separate CSV files** (simple spreadsheet files) covering customers, orders, items, payments, reviews, products, sellers, locations and product category translations.

The data in those files is hard to use as it comes. It has:

- The same location repeated more than a million times
- Customer reviews that appear twice
- Product categories with no English name
- Postal codes that lost their leading zero
- Dates stored as plain text
- Spelling mistakes in column names

The business needed trustworthy answers to **eight questions**:

| # | Question the business asked |
|---|---|
| 1 | How are revenue and the number of orders changing month by month, from 2017 to 2018? |
| 2 | Which 10 product categories earn the most? |
| 3 | Who are the top 10 sellers, and how happy are their customers? |
| 4 | What percentage of orders arrive late in each Brazilian state? |
| 5 | How long does delivery take on the 10 busiest shipping routes? |
| 6 | How do customers prefer to pay, and how many instalments do they choose? |
| 7 | How many customers come back and buy again? |
| 8 | Does a late delivery hurt the review score? |

My job was to build a system that could answer all eight reliably, every time, without anyone copying and pasting by hand.

---

## The Project at a Glance

| What | How much |
|---|---|
| Raw files collected | 9 CSV files |
| Real orders in the data | About 100,000 |
| Layers of data (Bronze, Silver, Gold) | 3 |
| Reference lists in the final model (dimensions) | 7 |
| Measurement tables in the final model (facts) | 3 |
| Automated quality checks | 10 |
| Business questions answered | 8 |
| Dashboard pages | 3 |

---

## The Architecture

I organised the warehouse in three stages called **Bronze**, **Silver** and **Gold**. This is known as the **Medallion Architecture**. The easiest way to understand it is to think of cooking a meal:

| Layer | Kitchen comparison | What it means for the data |
|---|---|---|
| **Bronze** | Ingredients delivered from the supplier | An exact copy of the raw files. Nothing is changed, so I can always go back to the original. |
| **Silver** | Washing and chopping the ingredients | The data is cleaned: duplicates removed, spellings fixed, dates and numbers set correctly. |
| **Gold** | The finished plate, ready to serve | The data is arranged neatly so that reports and dashboards can use it instantly. |

Beside these three layers sits a fourth area called **ETL**. It works like a security camera and a logbook. It records when each run started, how many rows moved, and whether anything went wrong.

<p align="center">
  <img src="Docs/olist_dwh_medallion_architecture.PNG" alt="Medallion architecture of the Olist data warehouse" width="100%">
</p>
<p align="center"><i>The full architecture: sources on the left, the three layers in the middle, and the reports on the right, with the logging area underneath.</i></p>

**Promises I built into the design**

- **Safe to run again.** Running the whole process twice gives the same result. Nothing is doubled.
- **Nothing disappears quietly.** Any row that cannot be understood is saved in a separate error area for review.
- **No hand-typed file paths.** The folder with the files is set once, in one place.
- **Original files stay original.** The raw CSV files are never edited.

---

## Repository Structure

```text
olist_ssis_dwh/
│
├── Data/
│   └── 9 Datasets/               The 9 original Olist CSV files
│
├── SSMS/                         SQL scripts that build the database (run in number order)
│   ├── 00_create_database.sql        Creates the database
│   ├── 01_create_schemas.sql         Creates the four work areas
│   ├── 02_bronze_ddl.sql             Builds the Bronze tables
│   ├── 03_silver_ddl.sql             Builds the Silver tables
│   ├── 04_gold_ddl.sql               Builds the Gold tables
│   ├── 05_etl_audit_ddl.sql          Builds the logbook tables
│   └── 06_analytics_queries.sql      The 8 business questions
│
├── SSIS/                         The steps used inside each automated package
│   ├── 00_master.dtsx/               The master switch
│   ├── 01_bronze_load.dtsx/          Collecting the raw data
│   ├── 02_silver_transform.dtsx/     Cleaning the data
│   ├── 03_gold_dimensions.dtsx/      Building the reference lists
│   └── 04_gold_facts.dtsx/           Building the measurement tables
│
├── Tests/                        Automated quality checks
│   ├── data_quality_checks.sql       The 10 checks
│   └── data_quality_scorecard.sql    A simple PASS or FAIL summary
│
├── Docs/                         Diagrams, dashboards and documents
│   ├── olist_dwh_medallion_architecture.PNG
│   ├── olist_dwh_star_schema.PNG
│   ├── 00 to 04 package flow diagrams
│   ├── Page 1, 2 and 3 dashboard images
│   ├── data_dictionary.md            What every table and column means
│   └── data_lineage.md               The journey of the data from file to report
│
├── Project Milestone Images/     Screenshots taken while building, as proof of each step
│
└── README.md                     This document
```

---

## Phase by Phase Walkthrough

### Phase 0: Preparing the Warehouse

**The goal:** build an empty, well organised home for the data before anything is moved in.

**What I did:**

1. Created a new database called `olist_dwh`.
2. Split it into four clearly labelled work areas: **bronze**, **silver**, **gold** and **etl**.
3. Built three logbook tables inside the `etl` area:

| Logbook | What it records |
|---|---|
| `batch_log` | When each full run started, when it finished, and whether it succeeded or failed |
| `load_log` | For every table, how many rows were read, how many were saved, and how many were rejected |
| `error_rows` | A quarantine box for any row that could not be understood, so nothing vanishes silently |

**Scripts:** `SSMS/00_create_database.sql` to `SSMS/05_etl_audit_ddl.sql`

---

### Phase 1: Bronze Layer, Collecting the Raw Data

**The goal:** bring all 9 files into the database exactly as they are.

**What I did:** I built an automated package that reads each of the 9 files and places it in its own Bronze table. Every column is first stored as plain text. This is deliberate: a strange symbol or odd date format can never crash the import. Each row is also stamped with the time it arrived, the file it came from, and the run number, so I can always trace where it started.

Before each load the Bronze tables are emptied, which is why running the process twice never creates duplicates.

<p align="center">
  <img src="Docs/01_bronze_load_dtsx.PNG" alt="Bronze load package flow" width="90%">
</p>
<p align="center"><i>The Bronze package: each file is loaded into its own table, and each load is logged.</i></p>

<p align="center">
  <img src="Project%20Milestone%20Images/01_bronze_load.dtsx%20RUNS/Bronze%20Layer%20Package%20ran%20successfully.PNG" alt="Bronze package ran successfully" width="80%">
</p>
<p align="center"><i>Proof of a successful run. Every step turned green.</i></p>

---

### Phase 2: Silver Layer, Cleaning the Data

**The goal:** fix everything that was wrong with the raw data so that it can be trusted.

**What I fixed:**

| The problem in the raw data | How I fixed it |
|---|---|
| Postal codes lost their leading zero (for example `1046`) | Added the missing zero so every code has five digits (`01046`) |
| City names with extra spaces or mixed capitals, and state codes in lower case | Trimmed spaces, tidied city names and made state codes capital letters (`sp` became `SP`) |
| About 1 million repeated location readings | Reduced them to one clean average location per postal code |
| The same review appearing more than once | Kept only the most recent version of each review |
| Spelling mistakes in column names (`lenght`) | Corrected them (`length`) |
| Two product categories with no English name (`pc_gamer` and `kitchen_portables_and_food_preparators`) | Added the missing translations by hand |
| Products with no category | Labelled them `Unknown` so they still count |
| Dates and numbers stored as text | Converted them to real dates and real numbers |
| Cancelled orders have no delivery date | Kept the date empty on purpose, because there was no delivery |
| Rows with a missing ID or an unreadable date | Moved to the quarantine box (`error_rows`) instead of being thrown away |

I also added two helpful columns for later: whether an order was **delivered**, and how many **days** it took to arrive.

<p align="center">
  <img src="Docs/02_silver_transformation_package_flow.PNG" alt="Silver transformation package flow" width="100%">
</p>
<p align="center"><i>The Silver package: the tables are emptied first, then each one is cleaned in its own step and logged.</i></p>

<p align="center">
  <img src="Project%20Milestone%20Images/02_silver_transformation.dtsx/Package%20ran%20successfully.PNG" alt="Silver package ran successfully" width="80%">
</p>
<p align="center"><i>Proof of a successful run.</i></p>

---

### Phase 3: Gold Layer, Organising Data for Reporting

**The goal:** arrange the clean data so that questions can be answered quickly and simply.

**The idea behind it:** I used a layout called a **Star Schema**. Picture a star with a centre and points:

- The **centre** holds the events that happened, such as a sale, a payment or a review. These are called **fact tables**.
- The **points** hold the details that describe those events: *who* bought, *what* was bought, *where* it was sent and *when*. These are called **dimension tables**.

This layout is the standard in reporting because every question becomes a simple combination of "a measurement" and "a detail".

<p align="center">
  <img src="Docs/olist_dwh_star_schema.PNG" alt="Star schema of the Olist data warehouse" width="90%">
</p>
<p align="center"><i>The Star Schema. The three fact tables sit at the bottom and the seven dimension tables surround them.</i></p>

**The 7 dimension tables (the details):**

| Table | What it describes |
|---|---|
| `dim_date` | Every calendar day from 2016 to 2019, with its month, quarter, year and weekday |
| `dim_customer` | The people who bought |
| `dim_seller` | The shops that sold |
| `dim_product` | The products, including the English category name |
| `dim_geography` | Locations by postal code, with city, state and coordinates |
| `dim_order_status` | The stage of an order, such as delivered or cancelled |
| `dim_payment_type` | How the customer paid |

**The 3 fact tables (the events):**

| Table | What it measures |
|---|---|
| `fact_sales` | Every item sold: price, delivery cost, total value, days taken to deliver, and whether it arrived late |
| `fact_payments` | Every payment: method, number of instalments and amount |
| `fact_reviews` | Every review: the score from 1 to 5 stars and when it was given |

**Two clever touches:**

1. **Remembering where a customer used to live.** Olist gives a customer a new ID for every order, so I used the customer's permanent ID to recognise real people. When a customer moves city, the system keeps the old address as history and adds the new one, instead of erasing the past. This technique is called *Slowly Changing Dimension Type 2*.
2. **A safety net called "Unknown".** Every reference list has a special row numbered `-1` labelled "Unknown". If a detail is ever missing, the record is attached to "Unknown" and still counts. Reports never break and nothing is lost.

<p align="center">
  <img src="Docs/03_gold_dimensions_package_flow.PNG" alt="Gold dimensions package flow" width="90%">
</p>
<p align="center"><i>The package that builds the seven reference lists.</i></p>

<p align="center">
  <img src="Docs/04_gold_facts_package_flow.PNG" alt="Gold facts package flow" width="90%">
</p>
<p align="center"><i>The package that builds the three measurement tables.</i></p>

<p align="center">
  <img src="Project%20Milestone%20Images/03_gold_dimensions/Package%20ran%20successfullyPNG.PNG" alt="Gold dimensions package ran successfully" width="45%">
  <img src="Project%20Milestone%20Images/04_gold_facts/Package%20ran%20successfully.PNG" alt="Gold facts package ran successfully" width="45%">
</p>
<p align="center"><i>Proof of successful runs for the dimensions (left) and the facts (right).</i></p>

---

### Phase 4: The Master Switch

**The goal:** run the whole system with a single click.

**What I did:** I built one master package that acts as a conductor. When it starts, it:

1. Opens a new entry in the run logbook and gives the run a unique number.
2. Runs the four packages in strict order: **Bronze, then Silver, then Gold dimensions, then Gold facts**, passing the run number to each one.
3. Marks the run as **succeeded** if every step worked, or **failed** if any step did not.
4. Stamps the finish time.

Because every run has a number, I can always see what happened, when, and how many rows moved.

<p align="center">
  <img src="Docs/00_master_package_flow.PNG" alt="Master package flow" width="75%">
</p>
<p align="center"><i>Green arrows show the success path. Red arrows show what happens if any step fails.</i></p>

<p align="center">
  <img src="Project%20Milestone%20Images/00_master.dtsx/Master%20Package%20ran%20successfully.PNG" alt="Master package ran successfully" width="80%">
</p>
<p align="center"><i>Proof that the full process ran from start to finish.</i></p>

---

### Phase 5: Checking the Quality

**The goal:** prove the data is correct, instead of just hoping it is.

**What I did:** I wrote **10 automated checks**. Each check hunts for one kind of mistake and must find none. The scorecard script runs all ten together and shows a simple **PASS** or **FAIL** for each.

| # | What the check confirms |
|---|---|
| 1 | The number of rows in Bronze matches the number of rows in the original files |
| 2 | No review appears twice |
| 3 | Every postal code has exactly one location |
| 4 | No reference list has a missing key |
| 5 | Every key is unique |
| 6 | Every sale, payment and review points to a real customer, product, seller or date |
| 7 | Total sales value in Gold equals total sales value in Silver |
| 8 | Total payments in Gold equal total payments in Silver |
| 9 | Each customer has only one "current" record |
| 10 | There are no negative prices or delivery costs |

Checks 7 and 8 are like adding up a till at the end of the day: the money in must equal the money counted.

**Scripts:** `Tests/data_quality_checks.sql` and `Tests/data_quality_scorecard.sql`

---

### Phase 6: Answering the Business Questions

**The goal:** use the Gold layer to answer the eight questions from the business.

**What I did:** I wrote one query for each question. Each query reads only from the Gold layer, which is the reason that layer exists. The queries are in `SSMS/06_analytics_queries.sql`.

| # | Question | How I answered it |
|---|---|---|
| 1 | Monthly revenue and orders, 2017 to 2018 | Counted orders and added up item value, delivery cost and total revenue for each month |
| 2 | Top 10 product categories | Added up revenue for each English category name and kept the 10 highest |
| 3 | Top 10 sellers and their review score | Ranked sellers by revenue and joined in the average star rating of their orders |
| 4 | Late deliveries by state | For delivered orders, counted how many arrived late in each customer state and turned it into a percentage |
| 5 | Delivery days on the top 10 routes | Paired each seller state with each customer state and averaged the delivery days of the 10 busiest pairs |
| 6 | Payment types and instalments | Added up payment value for each method, worked out its share of the total, and averaged the instalments |
| 7 | Repeat customer rate | Used the customer's permanent ID, counted the people with more than one order, and divided by all customers |
| 8 | Does late delivery hurt reviews? | Compared the average review score and the share of 1 star reviews for late and on-time orders |

---

### Phase 7: The Power BI Dashboards

**The goal:** let anyone see the answers without writing a single line of code.

**What I did:** I connected Power BI to the Gold layer and built three dashboard pages. Every page has two filters on the left, **Calendar Year** and **Order Status**, so the numbers can be narrowed to a period or a stage of the order.

#### Page 1: Executive Overview

The big picture, at a glance. It shows total revenue, total orders, average order value, late delivery percentage, average review score and repeat customer rate. Below are the monthly trend, the top product categories and the top 10 sellers with their review scores.

<p align="center">
  <img src="Docs/Page%201.%20Executive%20Overview.PNG" alt="Executive Overview dashboard" width="100%">
</p>

#### Page 2: Logistics

Everything about delivery. It shows the share of late orders in each state, the average delivery days on the 10 busiest routes, and how late delivery changes the review score.

<p align="center">
  <img src="Docs/Page%202.%20Logistics.PNG" alt="Logistics dashboard" width="100%">
</p>

#### Page 3: Customer Performance

Everything about the customers. It shows how people pay, how many instalments they choose, how many customers return, and how much a customer is worth over time.

<p align="center">
  <img src="Docs/Page%203.%20Customer%20Performance.PNG" alt="Customer Performance dashboard" width="100%">
</p>

---

## What the Data Told Me

All money amounts are in Brazilian Reais, as supplied in the Olist data.

| # | Question | The answer |
|---|---|---|
| 1 | Revenue and orders | The business earned about **15.84 million** from about **99 thousand** orders. The average order was worth **160.58**. |
| 2 | Top categories | **Health and beauty** earns the most at **1.44 million**, followed by **watches and gifts** at 1.31 million and **bed, bath and table** at 1.24 million. |
| 3 | Top sellers | The top seller, based in São Paulo state, earned about **249,641** from 1,132 orders with an average review of 4.13. The top 10 sellers together earned about **2.03 million**. |
| 4 | Late deliveries by state | Overall, **8.11%** of orders arrive late. It ranges from **1.3%** in Amazonas to **23.9%** in Maranhão. São Paulo sits at 5.8%. |
| 5 | Delivery routes | Deliveries inside São Paulo take about **7.9 days**. Sending from São Paulo to Bahia takes the longest of the top 10 routes at **19.7 days**. |
| 6 | Payments | **Credit card** is used for **78.34%** of payment value, then boleto (a Brazilian bank slip) at 17.92%, vouchers at 2.37% and debit cards at 1.36%. Credit card customers average **3.51 instalments**. |
| 7 | Repeat customers | Only **3.03%** of customers come back, which is about 2,913 of 95 thousand. Around **97%** buy once. A customer is worth **166.04** on average. |
| 8 | Late delivery and reviews | Yes, it hurts a lot. On-time orders average **4.3 stars**, late orders only **2.6**. The share of 1 star reviews jumps from **6.56%** to **46.18%** when an order is late. |

**What this means for the business**

- Late delivery is the clearest threat to customer happiness. Nearly half of late orders earn the lowest possible score.
- Delivery times are much longer for far-away states, so improving delivery to the north and north-east would help the most.
- Very few customers return. Better delivery and follow-up could grow repeat business.

---

## How to Run This Project

**What you need:** SQL Server, SQL Server Management Studio (SSMS), Visual Studio with SQL Server Integration Services (SSIS), and Power BI Desktop.

**Step 1: Build the database**

Open SSMS and run the scripts in the `SSMS` folder in number order, from `00_create_database.sql` to `05_etl_audit_ddl.sql`.

**Step 2: Point the project at the data**

Open the SSIS project in Visual Studio. Set the source folder setting to the place where the 9 CSV files are saved, and make sure the connection points to your SQL Server.

**Step 3: Run the master package**

Run `00_master.dtsx`. When every step turns green, the warehouse is loaded.

**Step 4: Check the results**

In SSMS, run `SELECT * FROM etl.batch_log;` to see the run recorded as succeeded. Then run `Tests/data_quality_scorecard.sql` to see every check.

**Step 5: Ask the questions**

Run `SSMS/06_analytics_queries.sql` to see the answers, or connect Power BI to the Gold layer to build the dashboards.

---

## Plain English Glossary

| Term | What it means |
|---|---|
| **Data warehouse** | One organised place where a business keeps clean data for reporting |
| **CSV file** | A simple spreadsheet saved as plain text |
| **ETL** | Extract, Transform, Load. Collect the data, clean it, then store it |
| **Pipeline or package** | An automated series of steps that moves and cleans data |
| **Bronze, Silver, Gold** | The three stages of data: raw, cleaned, and ready for reports |
| **Star Schema** | A tidy layout with events in the centre and descriptive details around them |
| **Fact table** | A table of events or measurements, such as sales |
| **Dimension table** | A table of descriptions, such as customers, products or dates |
| **Key** | A unique number that identifies a row and links tables together |
| **Batch** | One complete run of the pipeline |
| **Quarantine (error rows)** | A holding area for records that could not be understood |
| **Dashboard** | A visual page of charts and numbers that answers business questions |
| **Boleto** | A popular Brazilian payment method based on a bank slip |

---

## Tools Used

| Tool | What I used it for |
|---|---|
| **SQL Server** | Storing the data |
| **SQL Server Management Studio (SSMS)** | Writing and running the scripts |
| **SQL Server Integration Services (SSIS)** | Building the automated packages |
| **Power BI** | Building the dashboards |
| **draw.io** | Drawing the architecture, star schema and package diagrams |
| **Kaggle** | Source of the Olist dataset |

---

<p align="center">
  Built by <a href="https://github.com/VioletLesunyane-oss">VioletLesunyane-oss</a>
</p>
