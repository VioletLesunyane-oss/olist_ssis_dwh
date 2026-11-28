-- ============================================================================
-- PHASE 6: Business Analytics Queries (Gold Layer Star Schema)
-- ============================================================================


-- ============================================================================
-- Q1: Monthly Revenue & Order Volume Trends (2017–2018)
-- Tracks total items sold, distinct orders, product revenue, freight, and total revenue.
-- ============================================================================
USE [olist_dwh];
GO

SELECT 
    DATEFROMPARTS(d.[calendar_year], d.[calendar_month], 1) AS [month_date],
    SUM(f.[total_item_value])                              AS [monthly_revenue],
    COUNT(DISTINCT f.[order_id])                           AS [order_count]
FROM [gold].[fact_sales] AS f
JOIN [gold].[dim_date] AS d 
    ON f.[date_key] = d.[date_key]
WHERE d.[calendar_year] IN (2017, 2018)
  AND d.[date_key] <> -1
GROUP BY 
    DATEFROMPARTS(d.[calendar_year], d.[calendar_month], 1)
ORDER BY 
    [month_date];
GO

-- ============================================================================
-- Q2: Top 10 Product Categories by Revenue & Order Volume (English Names)
-- Ranks categories by total sales value.
-- ============================================================================
USE [olist_dwh];
GO

SELECT TOP 10
    p.[product_category_name_english] AS [category_english],
    SUM(f.[total_item_value])         AS [total_revenue]
FROM [gold].[fact_sales] AS f
JOIN [gold].[dim_product] AS p 
    ON f.[product_key] = p.[product_key]
WHERE p.[product_key] <> -1
  AND p.[product_category_name_english] <> N'Unknown'
GROUP BY 
    p.[product_category_name_english]
ORDER BY 
    [total_revenue] DESC;
GO

-- ============================================================================
-- Q3. Top 10 sellers by revenue and their average review score
-- ============================================================================
USE [olist_dwh];
GO

WITH seller_revenue AS (
    SELECT 
        s.[seller_id],
        s.[seller_state],
        COUNT(DISTINCT f.[order_id]) AS [total_orders],
        SUM(f.[total_item_value])    AS [total_revenue]
    FROM [gold].[fact_sales] AS f
    JOIN [gold].[dim_seller] AS s 
        ON f.[seller_key] = s.[seller_key]
    WHERE s.[seller_key] <> -1
    GROUP BY 
        s.[seller_id],
        s.[seller_state]
),
seller_reviews AS (
    SELECT 
        so.[seller_id],
        CAST(AVG(CAST(r.[review_score] AS DECIMAL(5,2))) AS DECIMAL(3,2)) AS [avg_review_score]
    FROM (
        SELECT DISTINCT 
            s.[seller_id], 
            f.[order_id]
        FROM [gold].[fact_sales] AS f
        JOIN [gold].[dim_seller] AS s 
            ON f.[seller_key] = s.[seller_key]
        WHERE s.[seller_key] <> -1
    ) AS so
    JOIN [gold].[fact_reviews] AS r 
        ON so.[order_id] = r.[order_id]
    WHERE r.[review_score] IS NOT NULL
    GROUP BY 
        so.[seller_id]
)
SELECT TOP 10
    rev.[seller_id],
    rev.[seller_state],
    rev.[total_orders],
    rev.[total_revenue],
    rvw.[avg_review_score]
FROM seller_revenue AS rev
LEFT JOIN seller_reviews AS rvw 
    ON rev.[seller_id] = rvw.[seller_id]
ORDER BY 
    rev.[total_revenue] DESC;
GO


-- ============================================================================
-- Q4: % of orders delivered late, by customer state
-- ============================================================================
USE [olist_dwh];
GO

WITH order_delivery AS (
    SELECT DISTINCT
        f.[order_id],
        c.[customer_state],
        CAST(f.[is_late] AS INT) AS [is_late_int]
    FROM [gold].[fact_sales] AS f
    JOIN [gold].[dim_customer] AS c 
        ON f.[customer_key] = c.[customer_key]
    JOIN [gold].[dim_order_status] AS os 
        ON f.[order_status_key] = os.[order_status_key]
    WHERE os.[is_delivered] = 1
      AND c.[customer_key] <> -1
      AND f.[is_late] IS NOT NULL
)
SELECT 
    [customer_state],
    COUNT(*) AS [delivered_orders],
    SUM([is_late_int]) AS [late_orders],
    CAST(SUM([is_late_int]) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS [late_delivery_pct]
FROM order_delivery
GROUP BY 
    [customer_state]
ORDER BY 
    [delivered_orders] DESC;
GO

-- ============================================================================
-- Q5: Top 10 States by Customer Spend & Average Order Value (AOV)
-- ============================================================================
USE [olist_dwh];
GO

WITH route_deliveries AS (
    SELECT DISTINCT
        f.[order_id],
        s.[seller_state],
        c.[customer_state],
        f.[days_to_deliver]
    FROM [gold].[fact_sales] AS f
    JOIN [gold].[dim_seller] AS s 
        ON f.[seller_key] = s.[seller_key]
    JOIN [gold].[dim_customer] AS c 
        ON f.[customer_key] = c.[customer_key]
    JOIN [gold].[dim_order_status] AS os 
        ON f.[order_status_key] = os.[order_status_key]
    WHERE os.[is_delivered] = 1
      AND s.[seller_key] <> -1
      AND c.[customer_key] <> -1
      AND f.[days_to_deliver] IS NOT NULL
)
SELECT TOP 10
    CONCAT([seller_state], N' -> ', [customer_state]) AS [shipping_route],
    COUNT(*) AS [delivered_orders],
    CAST(AVG(CAST([days_to_deliver] AS DECIMAL(10,2))) AS DECIMAL(5,2)) AS [avg_delivery_days]
FROM route_deliveries
GROUP BY 
    [seller_state], 
    [customer_state]
ORDER BY 
    [delivered_orders] DESC;
GO

-- ============================================================================
-- Q6: Payment type mix by revenue and average installments
-- ============================================================================
USE [olist_dwh];
GO


SELECT 
    pt.[payment_type],
    COUNT(DISTINCT fp.[order_id]) AS [distinct_orders],
    COUNT(*) AS [payment_transactions],
    SUM(fp.[payment_value]) AS [total_revenue],
    CAST(SUM(fp.[payment_value]) * 100.0 / SUM(SUM(fp.[payment_value])) OVER () AS DECIMAL(5,2)) AS [revenue_share_pct],
    CAST(AVG(CAST(fp.[payment_installments] AS DECIMAL(10,2))) AS DECIMAL(5,2)) AS [avg_installments]
FROM [gold].[fact_payments] AS fp
JOIN [gold].[dim_payment_type] AS pt 
    ON fp.[payment_type_key] = pt.[payment_type_key]
GROUP BY 
    pt.[payment_type]
ORDER BY 
    [total_revenue] DESC;
GO


-- ============================================================================
-- 7. Repeat customer rate (customers with > 1 order, using customer_unique_id)
-- ============================================================================
USE [olist_dwh];
GO

WITH customer_orders AS (
    SELECT 
        c.[customer_unique_id],
        COUNT(DISTINCT f.[order_id]) AS [order_count],
        SUM(f.[total_item_value]) AS [lifetime_spend]
    FROM [gold].[fact_sales] AS f
    JOIN [gold].[dim_customer] AS c 
        ON f.[customer_key] = c.[customer_key]
    WHERE c.[customer_key] <> -1
    GROUP BY 
        c.[customer_unique_id]
)
SELECT 
    COUNT(*) AS [total_unique_customers],
    SUM(CASE WHEN [order_count] = 1 THEN 1 ELSE 0 END) AS [one_time_customers],
    SUM(CASE WHEN [order_count] > 1 THEN 1 ELSE 0 END) AS [repeat_customers],
    CAST(SUM(CASE WHEN [order_count] > 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS [repeat_customer_rate_pct],
    CAST(AVG([lifetime_spend]) AS DECIMAL(10,2)) AS [avg_customer_lifetime_value]
FROM customer_orders;
GO

-- ============================================================================
-- Q8: Impact of Late Deliveries on Customer Review Scores
-- Compares average review scores and 1-star rates for On-Time vs. Late orders.
-- ============================================================================
USE [olist_dwh];
GO

WITH order_timeliness AS (
    SELECT DISTINCT
        f.[order_id],
        f.[is_late]
    FROM [gold].[fact_sales] AS f
    JOIN [gold].[dim_order_status] AS os 
        ON f.[order_status_key] = os.[order_status_key]
    WHERE os.[is_delivered] = 1
      AND f.[is_late] IS NOT NULL
)
SELECT 
    CASE WHEN ot.[is_late] = 1 THEN N'Late Delivery' ELSE N'On-Time Delivery' END AS [delivery_status],
    COUNT(DISTINCT r.[review_id]) AS [total_reviews],
    CAST(AVG(CAST(r.[review_score] AS DECIMAL(5,2))) AS DECIMAL(3,2)) AS [avg_review_score],
    SUM(CASE WHEN r.[review_score] = 1 THEN 1 ELSE 0 END) AS [one_star_reviews],
    CAST(SUM(CASE WHEN r.[review_score] = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS [one_star_rate_pct]
FROM order_timeliness AS ot
JOIN [gold].[fact_reviews] AS r 
    ON ot.[order_id] = r.[order_id]
GROUP BY 
    ot.[is_late]
ORDER BY 
    ot.[is_late];
GO


-- ============================================================================
-- Key Perfomance Indicaters
-- ============================================================================
USE [olist_dwh];
GO

WITH sales_kpis AS (
    SELECT 
        SUM([total_item_value]) AS [total_revenue],
        COUNT(DISTINCT [order_id]) AS [total_orders],
        CAST(SUM([total_item_value]) / NULLIF(COUNT(DISTINCT [order_id]), 0) AS DECIMAL(10,2)) AS [avg_order_value]
    FROM [gold].[fact_sales]
),
delivery_kpis AS (
    SELECT 
        CAST(SUM(CAST([is_late] AS INT)) * 100.0 / NULLIF(COUNT(*), 0) AS DECIMAL(5,2)) AS [pct_late_deliveries]
    FROM (
        SELECT DISTINCT 
            f.[order_id], 
            f.[is_late]
        FROM [gold].[fact_sales] AS f
        JOIN [gold].[dim_order_status] AS os 
            ON f.[order_status_key] = os.[order_status_key]
        WHERE os.[is_delivered] = 1
          AND f.[is_late] IS NOT NULL
    ) AS delivered_orders
),
review_kpis AS (
    SELECT 
        CAST(AVG(CAST([review_score] AS DECIMAL(5,2))) AS DECIMAL(3,2)) AS [avg_review_score]
    FROM [gold].[fact_reviews]
    WHERE [review_score] IS NOT NULL
),
customer_kpis AS (
    SELECT 
        CAST(SUM(CASE WHEN [order_count] > 1 THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(*), 0) AS DECIMAL(5,2)) AS [repeat_customer_rate_pct]
    FROM (
        SELECT 
            c.[customer_unique_id],
            COUNT(DISTINCT f.[order_id]) AS [order_count]
        FROM [gold].[fact_sales] AS f
        JOIN [gold].[dim_customer] AS c 
            ON f.[customer_key] = c.[customer_key]
        WHERE c.[customer_key] <> -1
        GROUP BY c.[customer_unique_id]
    ) AS customer_orders
)
SELECT 
    s.[total_revenue],
    s.[total_orders],
    s.[avg_order_value],
    d.[pct_late_deliveries],
    r.[avg_review_score],
    c.[repeat_customer_rate_pct]
FROM sales_kpis AS s
CROSS JOIN delivery_kpis AS d
CROSS JOIN review_kpis AS r
CROSS JOIN customer_kpis AS c;
GO

