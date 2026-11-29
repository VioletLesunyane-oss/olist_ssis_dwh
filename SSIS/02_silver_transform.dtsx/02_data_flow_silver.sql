--02. DFT_load_silver_customers
  --2.1. OLE DB Sourse: bronze_customers
SELECT 
    CAST(NULLIF(LTRIM(RTRIM([customer_id])), N'') AS NVARCHAR(50)) AS [customer_id],
    CAST(NULLIF(LTRIM(RTRIM([customer_unique_id])), N'') AS NVARCHAR(50)) AS [customer_unique_id],
    CAST(RIGHT(N'00000' + NULLIF(LTRIM(RTRIM([customer_zip_code_prefix])), N''), 5) AS NVARCHAR(5)) AS [customer_zip_code_prefix],
    CAST(NULLIF(LTRIM(RTRIM([customer_city])), N'') AS NVARCHAR(100)) AS [customer_city],
    CAST(UPPER(NULLIF(LTRIM(RTRIM([customer_state])), N'')) AS NVARCHAR(10)) AS [customer_state]
FROM [olist_dwh].[bronze].[olist_customers];

  --2.2. Derived Columns: silver_customers_metadata
--2.2.1. Batch ID
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --2.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7

  --2.3. Row Count: variable: user::silver_cust_row_written
variable: user::silver_cust_row_written

  --2.4. OLE DB Destination: silver_customers_destination (data loaded)

--03. DFT_load_silver_orders 
  --3.1. OLE DB Sourse: bronze_orders
SELECT 
    CAST(NULLIF(LTRIM(RTRIM([order_id])), N'') AS NVARCHAR(50)) AS [order_id],
    CAST(NULLIF(LTRIM(RTRIM([customer_id])), N'') AS NVARCHAR(50)) AS [customer_id],
    CAST(LOWER(NULLIF(LTRIM(RTRIM([order_status])), N'')) AS NVARCHAR(20)) AS [order_status],
    TRY_CAST(NULLIF(LTRIM(RTRIM([order_purchase_timestamp])), N'') AS DATETIME2) AS [order_purchase_ts],
    TRY_CAST(NULLIF(LTRIM(RTRIM([order_approved_at])), N'') AS DATETIME2) AS [order_approved_at],
    TRY_CAST(NULLIF(LTRIM(RTRIM([order_delivered_carrier_date])), N'') AS DATETIME2) AS [order_delivered_carrier_date],
    TRY_CAST(NULLIF(LTRIM(RTRIM([order_delivered_customer_date])), N'') AS DATETIME2) AS [order_delivered_customer_date],
    TRY_CAST(NULLIF(LTRIM(RTRIM([order_estimated_delivery_date])), N'') AS DATETIME2) AS [order_estimated_delivery_date],
    CASE WHEN LOWER(LTRIM(RTRIM([order_status]))) = N'delivered' THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS [is_delivered],  
   CAST([order_id] AS NVARCHAR(100)) AS [raw_order_id],
    CAST([customer_id] AS NVARCHAR(100)) AS [raw_customer_id],
    CAST([order_purchase_timestamp] AS NVARCHAR(100)) AS [raw_purchase_ts]
FROM [bronze].[olist_orders];

  --3.2. Conditional Split
  --3.2.1. csp_validate_orders
     -- Bad Rows: 
     Order: 1
     Output Name: bad_rows
     Condition: ISNULL(order_id) || ISNULL(customer_id) || ISNULL(order_purchase_ts)

--3.3. Derived Column: edr_order_errors
--3.3.1. Batch ID
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

--3.3.2. Table Name
Derived Column name: table_name
Derived Column: <add as new column>
Expression: (DT_WSTR,128)"silver.orders"
Data Type: Unicode string [DT_WSTR]		
Length: 128						


--3.3.3. Error Code						
Derived Column name: erroe_code
Derived Column: <add as new column>
Expression: -1
Data Type: DT_I4

  --3.3.4. Error Column										
Derived Column name: error_column
Derived Column: <add as new column>
Expression: 0
Data Type: DT_I4

  --3.3.5. Raw Row		
Derived Column name: raw_row
Derived Column: <add as new column>
Expression: (DT_NTEXT)(REPLACENULL(raw_order_id,"NULL") + "|" + REPLACENULL(raw_customer_id,"NULL") + "|" + REPLACENULL(raw_purchase_ts,"NULL"))								
Data Type: Unicode text stream [DT_NTEXT]

  --3.3. Row Count: variable: user::silver_ord_row_written
  variable: user::silver_ord_error_rows 
  --3.4. OLE DB Destination: [etl].[error_rows]

  -- 3.5. Valid Rows
--Derived Column: silver_orders_metadata
--3.5.1. Batch ID
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4  

--3.5.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7

 --3.6. Row Count: variable: user::silver_ord_row_written
  variable: user::silver_ord_rows_written
  
--3.7. OLE DB Destination: silver_orders_destination (data loaded)
   

--04.DFT_load_silver_order_items
  --4.1. OLE DB Sourse: bronze_order_items
  SELECT 
    CAST(TRIM(order_id) AS NVARCHAR(50)) AS order_id,
    TRY_CAST(order_item_id AS INT) AS order_item_id,
    CAST(TRIM(product_id) AS NVARCHAR(50)) AS product_id,
    CAST(TRIM(seller_id) AS NVARCHAR(50)) AS seller_id,
    TRY_CAST(shipping_limit_date AS DATETIME2) AS shipping_limit_date,
    TRY_CAST(price AS DECIMAL(10, 2)) AS price,
    TRY_CAST(freight_value AS DECIMAL(10, 2)) AS freight_value,
    (TRY_CAST(price AS DECIMAL(10, 2)) + TRY_CAST(freight_value AS DECIMAL(10, 2))) AS total_item_value
FROM [olist_dwh].[bronze].[olist_order_items];

  --4.2. Derived Columns: silver_order_items_metadata
--4.2.1. Batch ID
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --4.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7

  --4.3. Row Count: variable: user::silver_items_row_written
  variable: user::silver_items_row_written
  
  --4.4. OLE DB Destination: silver_order_items_destination (data loaded)

--05. DFT_load_silver_order_payments 
  --5.1. OLE DB Sourse: bronze_order_payments
  SELECT 
    CAST(TRIM(order_id) AS NVARCHAR(32)) AS order_id,
    TRY_CAST(payment_sequential AS SMALLINT) AS payment_sequential,
    CAST(CASE WHEN TRIM(payment_type) = 'not_defined' THEN 'Unknown' ELSE TRIM(payment_type) END AS NVARCHAR(50)) AS payment_type,
    TRY_CAST(payment_installments AS SMALLINT) AS payment_installments,
    TRY_CAST(payment_value AS DECIMAL(10, 2)) AS payment_value
FROM [olist_dwh].[bronze].[olist_order_payments];


  --5.2. Derived Columns: silver_order_payments_metadata
--5.2.1
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --5.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7
  --5.3. Row Count: variable: user::silver_pay_row_written
  variable: user::silver_pay_row_written
  --5.4. OLE DB Destination: silver_order_payments_destination (data loaded)

--06. DFT_load_silver_order_reiews 
  --6.1. OLE DB Sourse: bronze_order_reviews
  WITH ranked_reviews AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY review_id ORDER BY TRY_CAST(review_answer_timestamp AS DATETIME2) DESC) as rn
    FROM [olist_dwh].[bronze].[olist_order_reviews]
)
SELECT 
    CAST(TRIM(review_id) AS NVARCHAR(50)) AS review_id,
    CAST(TRIM(order_id) AS NVARCHAR(50)) AS order_id,
    TRY_CAST(review_score AS TINYINT) AS review_score,
    CAST(review_comment_title AS NVARCHAR(200)) AS review_comment_title,
    CAST(review_comment_message AS NVARCHAR(MAX)) AS review_comment_message,
    TRY_CAST(review_creation_date AS DATETIME2) AS review_creation_date,
    TRY_CAST(review_answer_timestamp AS DATETIME2) AS review_answer_timestamp
FROM ranked_reviews
WHERE rn = 1;

  --6.2. Derived Columns: silver_order_reviews_metadata
  --6.2.1. Batch Id
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --6.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7
  --6.3. Row Count: variable: user::silver_rev_row_written
  variable: user::silver_rev_row_written
  --6.4. OLE DB Destination: silver_order_reviews_destination (data loaded)

--07. DFT_load_silver_sellers 
  --7.1. OLE DB Sourse: bronze_sellers
  SELECT 
    CAST(TRIM(seller_id) AS NVARCHAR(50)) AS seller_id,
    CAST(RIGHT('00000' + TRIM(seller_zip_code_prefix), 5) AS NVARCHAR(5)) AS seller_zip_code_prefix,
    CAST(LOWER(TRIM(seller_city)) AS NVARCHAR(100)) AS seller_city,
    CAST(UPPER(TRIM(seller_state)) AS NVARCHAR(10)) AS seller_state
FROM [olist_dwh].[bronze].[olist_sellers];

  --7.2. Derived Columns: silver_sellers_metadata
  --7.2.1. Batch Id
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --7.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: dabase_timestamp
Scale : 7
  --7.3. Row Count: variable: user::silver_sell_row_written
  variable: user::silver_sell_row_written
  --7.4. OLE DB Destination: silver_sellers_destination (data loaded)

--08. DFT_load_silver_geolocation
  --8.1. OLE DB Sourse: bronze_geolocation
WITH [g] AS (
    SELECT CAST(RIGHT(N'00000' + LTRIM(RTRIM([geolocation_zip_code_prefix])), 5) AS NVARCHAR(5)) AS [zip],
           TRY_CAST(NULLIF(LTRIM(RTRIM([geolocation_lat])), N'') AS DECIMAL(9,6))  AS [lat],
           TRY_CAST(NULLIF(LTRIM(RTRIM([geolocation_lng])), N'') AS DECIMAL(9,6))  AS [lng],
           LOWER(LTRIM(RTRIM([geolocation_city])))  AS [city_raw],
           UPPER(LTRIM(RTRIM([geolocation_state]))) AS [state_raw]
    FROM [olist_dwh].[bronze].[olist_geolocation]
    WHERE NULLIF(LTRIM(RTRIM([geolocation_zip_code_prefix])), N'') IS NOT NULL
),
[agg] AS (
    SELECT [zip], 
           AVG([lat]) AS [lat], 
           AVG([lng]) AS [lng]
    FROM [g]
    GROUP BY [zip]
),
[ranked] AS (
    SELECT [zip], 
           [city_raw], 
           [state_raw],
           ROW_NUMBER() OVER (PARTITION BY [zip] ORDER BY COUNT(*) DESC, [city_raw], [state_raw]) AS [rn]
    FROM [g]
    GROUP BY [zip], [city_raw], [state_raw]
)
SELECT [a].[zip]                                                         AS [geolocation_zip_code_prefix],
       CAST([a].[lat] AS DECIMAL(9,6))                                   AS [geolocation_lat],
       CAST([a].[lng] AS DECIMAL(9,6))                                   AS [geolocation_lng],
       CAST([silver].[fn_proper_case]([r].[city_raw]) AS NVARCHAR(100))  AS [geolocation_city],
       CAST([r].[state_raw] AS NVARCHAR(10))                              AS [geolocation_state]
FROM [agg] AS [a]
JOIN [ranked] AS [r] ON [r].[zip] = [a].[zip] AND [r].[rn] = 1;
  
  --8.2. Derived Columns: silver_geolocation_metadata
--8.2.1. Batch Id
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --8.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: DT_DBTIMESTAMP2
Scale: 7
  --8.3. Row Count: variable: user::silver_geo_row_written
  variable: user::silver_geo_row_written
  --8.4. OLE DB Destination: silver_geolocation_destination (data loaded)

--9. DFT_load_silver_category_translation 
  --9.1. OLE DB Sourse: bronze_category_translation
SELECT CAST(NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE([product_category_name], CHAR(13), N''), 
        CHAR(10), N''), CHAR(9), N''), NCHAR(160), N''))), N'') AS NVARCHAR(100)) AS [product_category_name],
       CAST(NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE([product_category_name_english], CHAR(13), N''), 
        CHAR(10), N''), CHAR(9), N''), NCHAR(160), N''))), N'') AS NVARCHAR(100)) AS [product_category_name_english]
FROM [olist_dwh].[bronze].[olist_product_category_name_translation]
UNION ALL
SELECT [v].[product_category_name], [v].[product_category_name_english]
FROM (VALUES (CAST(N'pc_gamer' AS NVARCHAR(100)), CAST(N'pc_gamer' AS NVARCHAR(100))),
             (N'portateis_cozinha_e_preparadores_de_alimentos', N'portable_kitchen_and_food_preparers'))
     AS [v] ([product_category_name], [product_category_name_english])
WHERE NOT EXISTS (SELECT 1
                  FROM [olist_dwh].[bronze].[olist_product_category_name_translation] AS [b]
                  WHERE LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE([b].[product_category_name], CHAR(13), N''), 
                  CHAR(10), N''), CHAR(9), N''), NCHAR(160), N''))) = [v].[product_category_name]);
  
  --09.2. Derived Columns: silver_category_translation_metadata
  --09.2.1. Batch Id
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --09.2.2. Looad Timestamp
Derived Column name: dwh_load_ts
Derived Column: <add as new column>
Expression: (DT_DBTIMESTAMP2,7)GETDATE()
Data Type: DT_DBTIMESTAMP2
Scale: 7
  --09.3. Row Count: variable: user::silver_trans_row_written
variable: user::silver_trans_row_written
  --09.4. OLE DB Destination: silver_category_translation_destination

--10. DFT_load_silver_products 
  --10.1. OLE DB Sourse: bronze_products
 SELECT 
    CAST(NULLIF(LTRIM(RTRIM([product_id])), N'') AS NVARCHAR(50)) AS [product_id],
    CAST(ISNULL(NULLIF(LTRIM(RTRIM([product_category_name])), N''), N'Unknown') AS NVARCHAR(200)) AS [product_category_name],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_name_lenght])), N'') AS INT) AS [product_name_length],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_description_lenght])), N'') AS INT) AS [product_description_length],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_photos_qty])), N'') AS INT) AS [product_photos_qty],
    CAST(NULLIF(LTRIM(RTRIM([product_weight_g])), N'') AS NVARCHAR(20)) AS [raw_weight_g],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_length_cm])), N'') AS INT) AS [product_length_cm],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_height_cm])), N'') AS INT) AS [product_height_cm],
    TRY_CAST(NULLIF(LTRIM(RTRIM([product_width_cm])), N'') AS INT) AS [product_width_cm]
FROM [bronze].[olist_products];
  
  --10.2. Data Conversion
    --10.2.1. DCN_products
    Input column: raw_weight_g		
    Output Alias: product_weight_g		
    Data Type: four-byte signed integer [DT_I4]								

  --10.3. Lookup
  -- Connection
  SELECT 
   CAST(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE([product_category_name], CHAR(13), N''), CHAR(10), N''), 
      CHAR(9), N''), NCHAR(160), N''))) AS NVARCHAR(200)) AS [product_category_name],
    CAST(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE([product_category_name_english], CHAR(13), N''), CHAR(10), N''), 
      CHAR(9), N''), NCHAR(160), N''))) AS NVARCHAR(200)) AS [product_category_name_english]
FROM [silver].[category_translation];

-- Columns
Lookup column: product_category_name
Lookup operation: <add as new column>
Output Alias: product_category_name_english
  
--10.4. Derive Column
  Derived Columns: silver_products_metadata
--10.2.1. Batch Id
Derived Column name: dwh_batch_id
Derived Column: <add as new column>
Expression: @[$Package::p_batch_id]
Data Type: DT_I4

  --10.2.2. Product Category Name English
Derived Column name: product_category_name_english
Derived Column: Replace'product_category_name_english'
Expression: (DT_WSTR,200)REPLACENULL(product_category_name_english,"Unknown")
Data Type: DT_WSTR
Scale: 200

  --10.3. Row Count: variable: user::silver_prod_row_written
  variable: user::silver_prod_rows_written
  --10.4. OLE DB Destination: silver_products_destination (data loaded)