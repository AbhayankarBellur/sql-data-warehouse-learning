/*
===============================================================================
Gold Layer - fact_sales
===============================================================================
Purpose:
    Central fact table of the star schema. Represents sales events at the
    grain of one product line within one order for one customer.

Source:
    silver.crm_sales_details

Dimension joins (through Gold views, not back to Silver):
    customer_key  -- via gold.dim_customers ON sls_cust_id = customer_id
    product_key   -- via gold.dim_products  ON sls_prd_key = product_code

Why join through Gold dimensions rather than Silver directly:
    dim_customers absorbed the CRM + ERP + Location integration complexity.
    dim_products  absorbed the product key suffix extraction and category join.
    fact_sales should not re-implement any of that source-system logic.
    The fact view stays clean by treating dimensions as its only dependency.

Join keys (proven in GOLD-00):
    sls_cust_id = customer_id    (direct integer match, CRM native key)
    sls_prd_key = product_code   (suffix match resolved inside dim_products)

Grain:
    One row = one product line within one order belonging to one customer.
    Proven unique on (sls_ord_num, sls_prd_key) in GOLD-00 verification.

Measures:
    sales_amount  -- authoritative sales value (reconciled in Silver)
    quantity      -- units sold (normalized to positive in Silver)
    price         -- unit price (derived from sales/quantity where missing)
===============================================================================
*/

CREATE OR REPLACE VIEW gold.fact_sales AS
SELECT
    s.sls_ord_num   AS order_number,
    p.product_key,
    c.customer_key,
    s.sls_order_dt  AS order_date,
    s.sls_ship_dt   AS shipping_date,
    s.sls_due_dt    AS due_date,
    s.sls_sales     AS sales_amount,
    s.sls_quantity  AS quantity,
    s.sls_price     AS price

FROM silver.crm_sales_details s
LEFT JOIN gold.dim_customers c
    ON s.sls_cust_id = c.customer_id
LEFT JOIN gold.dim_products p
    ON s.sls_prd_key = p.product_code;
