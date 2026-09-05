/*
===============================================================================
Dashboard Metrics — Gold Star Schema Business Analytics
===============================================================================
Purpose:
    Define the full set of business questions → metrics → SQL that power
    the analytical dashboard. These queries consume the Gold layer only.

Business questions answered:
    Executive  -- Revenue, Profit, Orders, AOV, Customers
    Time       -- Monthly and yearly trend (growth signals)
    Products   -- Category, subcategory, product-level performance + margin
    Geography  -- Country revenue, profit, customer base
    Customers  -- Top customers, gender split

Profit formula:
    profit = sales_amount - (quantity * cost)
    Validated in GOLD-09: all 60,398 rows have non-null, non-zero cost.

Profit margin formula:
    profit_margin_pct = (profit / revenue) * 100
===============================================================================
*/


-- ============================================================
-- 1. EXECUTIVE KPI SUMMARY
-- ============================================================

SELECT
    SUM(f.sales_amount)                                             AS total_revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS total_profit,
    COUNT(DISTINCT f.order_number)                                  AS total_orders,
    SUM(f.quantity)                                                 AS total_quantity_sold,
    COUNT(DISTINCT f.customer_key)                                  AS total_customers,
    ROUND(
        SUM(f.sales_amount)
        / NULLIF(COUNT(DISTINCT f.order_number), 0),
        2
    )                                                               AS average_order_value

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key;


-- ============================================================
-- 2. YEARLY PERFORMANCE
-- ============================================================

SELECT
    EXTRACT(YEAR FROM f.order_date)                                 AS order_year,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    COUNT(DISTINCT f.order_number)                                  AS orders,
    SUM(f.quantity)                                                 AS quantity_sold

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
WHERE f.order_date IS NOT NULL
GROUP BY EXTRACT(YEAR FROM f.order_date)
ORDER BY order_year;


-- ============================================================
-- 3. MONTHLY SALES AND PROFIT TREND
-- ============================================================

SELECT
    DATE_TRUNC('month', f.order_date)::DATE                        AS order_month,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    COUNT(DISTINCT f.order_number)                                  AS orders

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
WHERE f.order_date IS NOT NULL
GROUP BY DATE_TRUNC('month', f.order_date)
ORDER BY order_month;


-- ============================================================
-- 4. PRODUCT CATEGORY PERFORMANCE
-- ============================================================

SELECT
    p.category,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    SUM(f.quantity)                                                 AS quantity_sold,
    COUNT(DISTINCT f.order_number)                                  AS orders,
    ROUND(
        100.0
        * SUM(f.sales_amount - (f.quantity * p.cost))
        / NULLIF(SUM(f.sales_amount), 0),
        2
    )                                                               AS profit_margin_pct

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.category
ORDER BY revenue DESC;


-- ============================================================
-- 5. PRODUCT SUBCATEGORY PERFORMANCE
-- ============================================================

SELECT
    p.category,
    p.subcategory,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    SUM(f.quantity)                                                 AS quantity_sold

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.category, p.subcategory
ORDER BY revenue DESC;


-- ============================================================
-- 6. PRODUCT PERFORMANCE
-- ============================================================

SELECT
    p.product_name,
    p.category,
    p.subcategory,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    SUM(f.quantity)                                                 AS quantity_sold,
    COUNT(DISTINCT f.order_number)                                  AS orders,
    ROUND(
        100.0
        * SUM(f.sales_amount - (f.quantity * p.cost))
        / NULLIF(SUM(f.sales_amount), 0),
        2
    )                                                               AS profit_margin_pct

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key
GROUP BY p.product_name, p.category, p.subcategory
ORDER BY revenue DESC;


-- ============================================================
-- 7. COUNTRY PERFORMANCE
-- ============================================================

SELECT
    c.country,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    COUNT(DISTINCT f.customer_key)                                  AS customers,
    COUNT(DISTINCT f.order_number)                                  AS orders

FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
JOIN gold.dim_products  p ON f.product_key  = p.product_key
GROUP BY c.country
ORDER BY revenue DESC;


-- ============================================================
-- 8. TOP CUSTOMER PERFORMANCE
-- ============================================================

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    c.country,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    COUNT(DISTINCT f.order_number)                                  AS orders,
    ROUND(
        SUM(f.sales_amount)
        / NULLIF(COUNT(DISTINCT f.order_number), 0),
        2
    )                                                               AS average_order_value

FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
JOIN gold.dim_products  p ON f.product_key  = p.product_key
GROUP BY c.customer_id, c.first_name, c.last_name, c.country
ORDER BY revenue DESC;


-- ============================================================
-- 9. CUSTOMER GENDER PERFORMANCE
-- ============================================================

SELECT
    c.gender,
    COUNT(DISTINCT f.customer_key)                                  AS customers,
    SUM(f.sales_amount)                                             AS revenue,
    ROUND(
        SUM(f.sales_amount - (f.quantity * p.cost)),
        2
    )                                                               AS profit,
    COUNT(DISTINCT f.order_number)                                  AS orders

FROM gold.fact_sales f
JOIN gold.dim_customers c ON f.customer_key = c.customer_key
JOIN gold.dim_products  p ON f.product_key  = p.product_key
GROUP BY c.gender
ORDER BY revenue DESC;


-- ============================================================
-- PROFIT VALIDATION
-- Purpose: Confirm profit figures are interpretable before
--          placing them on a dashboard.
-- Negative lines are not necessarily errors — they may reflect
-- discounts, loss leaders, or simplified dataset economics.
-- ============================================================

SELECT
    MIN(f.sales_amount - f.quantity * p.cost)                       AS min_line_profit,
    MAX(f.sales_amount - f.quantity * p.cost)                       AS max_line_profit,
    COUNT(*) FILTER (
        WHERE f.sales_amount - f.quantity * p.cost < 0
    )                                                               AS negative_profit_lines,
    COUNT(*) FILTER (
        WHERE f.sales_amount - f.quantity * p.cost = 0
    )                                                               AS zero_profit_lines,
    ROUND(AVG(f.sales_amount - f.quantity * p.cost), 2)             AS avg_line_profit

FROM gold.fact_sales f
JOIN gold.dim_products p ON f.product_key = p.product_key;
