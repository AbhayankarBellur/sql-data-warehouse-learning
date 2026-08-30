/*
===============================================================================
Silver Layer - Load
===============================================================================
Purpose:
    Perform cleansing, standardization, and normalization on Bronze tables
    and load the output into Silver tables.
===============================================================================
*/

-- ============================================================================
-- CRM Customer Info
-- ============================================================================
TRUNCATE TABLE silver.crm_cust_info;

WITH ranked_customers AS (
    SELECT
        cst_id,
        cst_key,
        TRIM(cst_firstname) AS cst_firstname,
        TRIM(cst_lastname) AS cst_lastname,

        CASE
            WHEN cst_marital_status IS NULL OR TRIM(cst_marital_status) = '' THEN 'n/a'
            ELSE TRIM(cst_marital_status)
        END AS cst_marital_status,

        CASE
            WHEN cst_gndr IS NULL OR TRIM(cst_gndr) = '' THEN 'n/a'
            ELSE TRIM(cst_gndr)
        END AS cst_gndr,

        cst_create_date,

        ROW_NUMBER() OVER (
            PARTITION BY cst_id
            ORDER BY cst_create_date DESC
        ) AS row_num

    FROM bronze.crm_cust_info
    WHERE cst_id IS NOT NULL
)

INSERT INTO silver.crm_cust_info (
    cst_id,
    cst_key,
    cst_firstname,
    cst_lastname,
    cst_marital_status,
    cst_gndr,
    cst_create_date
)
SELECT
    cst_id,
    cst_key,
    cst_firstname,
    cst_lastname,
    cst_marital_status,
    cst_gndr,
    cst_create_date
FROM ranked_customers
WHERE row_num = 1;


-- ============================================================================
-- CRM Product Info
-- ============================================================================
TRUNCATE TABLE silver.crm_prd_info;

WITH product_base AS (
    SELECT
        prd_id,
        prd_key,
        TRIM(prd_nm) AS prd_nm,

        COALESCE(prd_cost, 0) AS prd_cost,

        CASE
            WHEN TRIM(prd_line) = '' OR prd_line IS NULL THEN 'n/a'
            ELSE TRIM(prd_line)
        END AS prd_line,

        prd_start_dt,

        LEAD(prd_start_dt) OVER (
            PARTITION BY prd_key
            ORDER BY prd_start_dt
        ) AS next_start_dt

    FROM bronze.crm_prd_info
)

INSERT INTO silver.crm_prd_info (
    prd_id,
    prd_key,
    prd_nm,
    prd_cost,
    prd_line,
    prd_start_dt,
    prd_end_dt
)
SELECT
    prd_id,
    prd_key,
    prd_nm,
    prd_cost,
    prd_line,
    prd_start_dt,
    next_start_dt - INTERVAL '1 day'
FROM product_base;


-- ============================================================================
-- CRM Sales Details
-- ============================================================================
TRUNCATE TABLE silver.crm_sales_details;

WITH cleaned_sales AS (
    SELECT
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,

        -- Convert YYYYMMDD integers to proper dates.
        CASE
            WHEN sls_order_dt > 0
             AND sls_order_dt >= 19000101
             AND sls_order_dt <= 29991231
            THEN TO_DATE(sls_order_dt::TEXT, 'YYYYMMDD')
            ELSE NULL
        END AS sls_order_dt,

        CASE
            WHEN sls_ship_dt > 0
             AND sls_ship_dt >= 19000101
             AND sls_ship_dt <= 29991231
            THEN TO_DATE(sls_ship_dt::TEXT, 'YYYYMMDD')
            ELSE NULL
        END AS sls_ship_dt,

        CASE
            WHEN sls_due_dt > 0
             AND sls_due_dt >= 19000101
             AND sls_due_dt <= 29991231
            THEN TO_DATE(sls_due_dt::TEXT, 'YYYYMMDD')
            ELSE NULL
        END AS sls_due_dt,

        sls_sales,
        sls_quantity,
        sls_price

    FROM bronze.crm_sales_details
),

normalized_sales AS (
    SELECT
        *,
        
        ABS(sls_quantity) AS clean_quantity,
        ABS(sls_price) AS clean_price,

        CASE
            WHEN sls_sales IS NULL
                THEN ABS(sls_quantity) * ABS(sls_price)

            WHEN sls_sales <= 0
                THEN ABS(sls_quantity) * ABS(sls_price)

            WHEN sls_quantity IS NOT NULL
             AND sls_price IS NOT NULL
             AND sls_sales <> ABS(sls_quantity) * ABS(sls_price)
                THEN ABS(sls_quantity) * ABS(sls_price)

            ELSE sls_sales
        END AS clean_sales

    FROM cleaned_sales
)

INSERT INTO silver.crm_sales_details (
    sls_ord_num,
    sls_prd_key,
    sls_cust_id,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt,
    sls_sales,
    sls_quantity,
    sls_price
)
SELECT
    sls_ord_num,
    sls_prd_key,
    sls_cust_id,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt,
    clean_sales,
    clean_quantity,

    CASE
        WHEN sls_price IS NULL OR sls_price <= 0
            THEN clean_sales / NULLIF(clean_quantity, 0)
        ELSE clean_price
    END AS clean_price

FROM normalized_sales;


-- ============================================================================
-- ERP Customer
-- ============================================================================
TRUNCATE TABLE silver.erp_cust_az12;

INSERT INTO silver.erp_cust_az12 (
    cid,
    bdate,
    gen
)
SELECT
    CASE
        WHEN TRIM(cid) LIKE 'NAS%'
            THEN SUBSTRING(TRIM(cid) FROM 4)
        ELSE TRIM(cid)
    END AS cid,

    CASE
        WHEN bdate > CURRENT_DATE
            THEN NULL
        ELSE bdate
    END AS bdate,

    CASE
        WHEN UPPER(TRIM(gen)) IN ('M', 'MALE')
            THEN 'Male'

        WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE')
            THEN 'Female'

        ELSE 'n/a'
    END AS gen

FROM bronze.erp_cust_az12;


-- ============================================================================
-- ERP Location
-- ============================================================================
TRUNCATE TABLE silver.erp_loc_a101;

INSERT INTO silver.erp_loc_a101 (
    cid,
    cntry
)
SELECT
    REPLACE(TRIM(cid), '-', '') AS cid,

    CASE
        WHEN UPPER(TRIM(cntry)) IN
             ('US', 'USA', 'UNITED STATES')
            THEN 'United States'

        WHEN UPPER(TRIM(cntry)) IN
             ('DE', 'GERMANY')
            THEN 'Germany'

        WHEN TRIM(cntry) = ''
          OR cntry IS NULL
            THEN 'n/a'

        ELSE TRIM(cntry)
    END AS cntry

FROM bronze.erp_loc_a101;


-- ============================================================================
-- ERP Product Category
-- ============================================================================
TRUNCATE TABLE silver.erp_px_cat_g1v2;

INSERT INTO silver.erp_px_cat_g1v2 (
    id,
    cat,
    subcat,
    maintenance
)
SELECT
    TRIM(id),
    TRIM(cat),
    TRIM(subcat),
    TRIM(maintenance)
FROM bronze.erp_px_cat_g1v2;
