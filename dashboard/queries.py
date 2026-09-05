"""
queries.py
----------
All SQL that the dashboard depends on, in one place.
Each function returns a DataFrame ready for Plotly or st.metric.

Gold layer only — no Bronze, no Silver references.
"""

from database import run_query


def get_kpis():
    return run_query("""
        SELECT
            SUM(f.sales_amount)                                         AS total_revenue,
            ROUND(SUM(f.sales_amount - (f.quantity * p.cost)), 2)       AS total_profit,
            COUNT(DISTINCT f.order_number)                              AS total_orders,
            SUM(f.quantity)                                             AS total_quantity,
            COUNT(DISTINCT f.customer_key)                              AS total_customers,
            ROUND(
                SUM(f.sales_amount)
                / NULLIF(COUNT(DISTINCT f.order_number), 0), 2
            )                                                           AS avg_order_value,
            ROUND(
                100.0
                * SUM(f.sales_amount - (f.quantity * p.cost))
                / NULLIF(SUM(f.sales_amount), 0), 1
            )                                                           AS profit_margin_pct
        FROM gold.fact_sales f
        JOIN gold.dim_products p ON f.product_key = p.product_key
    """)


def get_monthly_trend():
    return run_query("""
        SELECT
            DATE_TRUNC('month', f.order_date)::DATE     AS order_month,
            SUM(f.sales_amount)                         AS revenue,
            ROUND(
                SUM(f.sales_amount - (f.quantity * p.cost)), 2
            )                                           AS profit
        FROM gold.fact_sales f
        JOIN gold.dim_products p ON f.product_key = p.product_key
        WHERE f.order_date IS NOT NULL
          -- exclude partial boundary years so trend is not misleading
          AND EXTRACT(YEAR FROM f.order_date) NOT IN (2010, 2014)
        GROUP BY DATE_TRUNC('month', f.order_date)
        ORDER BY order_month
    """)


def get_category_performance():
    return run_query("""
        SELECT
            p.category,
            SUM(f.sales_amount)                                         AS revenue,
            ROUND(
                SUM(f.sales_amount - (f.quantity * p.cost)), 2
            )                                                           AS profit,
            ROUND(
                100.0
                * SUM(f.sales_amount - (f.quantity * p.cost))
                / NULLIF(SUM(f.sales_amount), 0), 1
            )                                                           AS profit_margin_pct
        FROM gold.fact_sales f
        JOIN gold.dim_products p ON f.product_key = p.product_key
        GROUP BY p.category
        ORDER BY revenue DESC
    """)


def get_country_performance():
    return run_query("""
        SELECT
            c.country,
            SUM(f.sales_amount)                         AS revenue,
            ROUND(
                SUM(f.sales_amount - (f.quantity * p.cost)), 2
            )                                           AS profit,
            COUNT(DISTINCT f.customer_key)              AS customers,
            COUNT(DISTINCT f.order_number)              AS orders
        FROM gold.fact_sales f
        JOIN gold.dim_customers c ON f.customer_key = c.customer_key
        JOIN gold.dim_products  p ON f.product_key  = p.product_key
        WHERE c.country <> 'n/a'
        GROUP BY c.country
        ORDER BY revenue DESC
    """)


def get_top_products(limit: int = 10):
    return run_query(f"""
        SELECT
            p.product_name,
            p.category,
            p.subcategory,
            SUM(f.sales_amount)                                         AS revenue,
            ROUND(
                SUM(f.sales_amount - (f.quantity * p.cost)), 2
            )                                                           AS profit,
            SUM(f.quantity)                                             AS quantity_sold,
            ROUND(
                100.0
                * SUM(f.sales_amount - (f.quantity * p.cost))
                / NULLIF(SUM(f.sales_amount), 0), 1
            )                                                           AS profit_margin_pct
        FROM gold.fact_sales f
        JOIN gold.dim_products p ON f.product_key = p.product_key
        GROUP BY p.product_name, p.category, p.subcategory
        ORDER BY revenue DESC
        LIMIT {limit}
    """)


def get_yearly_performance():
    return run_query("""
        SELECT
            EXTRACT(YEAR FROM f.order_date)::INT        AS order_year,
            SUM(f.sales_amount)                         AS revenue,
            ROUND(
                SUM(f.sales_amount - (f.quantity * p.cost)), 2
            )                                           AS profit,
            COUNT(DISTINCT f.order_number)              AS orders
        FROM gold.fact_sales f
        JOIN gold.dim_products p ON f.product_key = p.product_key
        WHERE f.order_date IS NOT NULL
        GROUP BY EXTRACT(YEAR FROM f.order_date)
        ORDER BY order_year
    """)
