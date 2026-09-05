/*
===============================================================================
Business Metrics — Gold Star Schema Analytics
===============================================================================
Purpose:
    Exploratory analysis and business metrics against the Gold layer.
    These queries do not modify the warehouse — they consume it.

Layer dependency:
    gold.fact_sales
    gold.dim_customers
    gold.dim_products
===============================================================================
*/


-- ============================================================
-- 1. EXECUTIVE KPI SUMMARY
-- ============================================================

SELECT
    SUM(sales_amount)                                           AS total_sales,
    COUNT(DISTINCT order_number)                                AS total_orders,
    SUM(quantity)                                               AS total_quantity,
    COUNT(DISTINCT customer_key)                                AS total_customers,
    COUNT(DISTINCT product_key)                                 AS total_products,
    ROUND(
        SUM(sales_amount)
        / NULLIF(COUNT(DISTINCT order_number), 0),
        2
    )                                                           AS average_order_value
FROM gold.fact_sales;


-- ============================================================
-- 2. SALES PERFORMANCE BY YEAR
-- ============================================================

SELECT
    EXTRACT(YEAR FROM order_date)           AS order_year,
    SUM(sales_amount)                       AS total_sales,
    COUNT(DISTINCT order_number)            AS total_orders,
    SUM(quantity)                           AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY EXTRACT(YEAR FROM order_date)
ORDER BY order_year;


-- ============================================================
-- 3. MONTHLY SALES TREND
-- ============================================================

SELECT
    DATE_TRUNC('month', order_date)::DATE   AS order_month,
    SUM(sales_amount)                       AS total_sales,
    COUNT(DISTINCT order_number)            AS total_orders,
    SUM(quantity)                           AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY order_month;


-- ============================================================
-- 4. SALES BY PRODUCT CATEGORY
-- ============================================================

SELECT
    p.category,
    SUM(f.sales_amount)                     AS total_sales,
    COUNT(DISTINCT f.order_number)          AS total_orders,
    SUM(f.quantity)                         AS total_quantity
FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.category
ORDER BY total_sales DESC;


-- ============================================================
-- 5. SALES BY PRODUCT SUBCATEGORY
-- ============================================================

SELECT
    p.category,
    p.subcategory,
    SUM(f.sales_amount)                     AS total_sales,
    SUM(f.quantity)                         AS total_quantity
FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.category, p.subcategory
ORDER BY total_sales DESC;


-- ============================================================
-- 6. TOP 10 PRODUCTS BY REVENUE
-- ============================================================

SELECT
    p.product_name,
    p.category,
    SUM(f.sales_amount)                     AS total_sales,
    SUM(f.quantity)                         AS total_quantity,
    COUNT(DISTINCT f.order_number)          AS total_orders
FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.product_name, p.category
ORDER BY total_sales DESC
LIMIT 10;


-- ============================================================
-- 7. TOP 10 CUSTOMERS BY REVENUE
-- ============================================================

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    c.country,
    SUM(f.sales_amount)                     AS total_sales,
    COUNT(DISTINCT f.order_number)          AS total_orders
FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
GROUP BY c.customer_id, c.first_name, c.last_name, c.country
ORDER BY total_sales DESC
LIMIT 10;


-- ============================================================
-- 8. SALES BY COUNTRY
-- ============================================================

SELECT
    c.country,
    SUM(f.sales_amount)                     AS total_sales,
    COUNT(DISTINCT f.customer_key)          AS total_customers,
    COUNT(DISTINCT f.order_number)          AS total_orders
FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
GROUP BY c.country
ORDER BY total_sales DESC;


-- ============================================================
-- 9. SALES BY GENDER
-- ============================================================

SELECT
    c.gender,
    COUNT(DISTINCT f.customer_key)          AS customers,
    SUM(f.sales_amount)                     AS total_sales,
    COUNT(DISTINCT f.order_number)          AS total_orders
FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
GROUP BY c.gender
ORDER BY total_sales DESC;


-- ============================================================
-- DISCOVERY QUERIES
-- Purpose: Profile the data before committing to dashboard KPIs.
-- ============================================================

-- D1. Date range and scale of the dataset
SELECT
    MIN(order_date)                         AS first_order_date,
    MAX(order_date)                         AS last_order_date,
    COUNT(DISTINCT order_number)            AS total_orders,
    COUNT(DISTINCT customer_key)            AS customers_with_sales,
    COUNT(DISTINCT product_key)             AS products_sold
FROM gold.fact_sales
WHERE order_date IS NOT NULL;


-- D2. Cost coverage in the product dimension
SELECT
    COUNT(*)                                AS total_products,
    COUNT(cost)                             AS products_with_cost,
    COUNT(*) - COUNT(cost)                  AS products_without_cost,
    MIN(cost)                               AS min_cost,
    MAX(cost)                               AS max_cost
FROM gold.dim_products;


-- D3. Whether every sale can support a profit calculation
SELECT
    COUNT(*)                                AS sales_rows,
    COUNT(*) FILTER (
        WHERE p.cost IS NULL
    )                                       AS sales_rows_without_cost
FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key;
