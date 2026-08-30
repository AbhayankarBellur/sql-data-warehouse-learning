/*
===============================================================================
Silver Layer - Validation Scripts
===============================================================================
*/

-- 1. Silver Row Counts
SELECT 'crm_cust_info' AS table_name, COUNT(*) AS row_count FROM silver.crm_cust_info
UNION ALL
SELECT 'crm_prd_info', COUNT(*) FROM silver.crm_prd_info
UNION ALL
SELECT 'crm_sales_details', COUNT(*) FROM silver.crm_sales_details
UNION ALL
SELECT 'erp_cust_az12', COUNT(*) FROM silver.erp_cust_az12
UNION ALL
SELECT 'erp_loc_a101', COUNT(*) FROM silver.erp_loc_a101
UNION ALL
SELECT 'erp_px_cat_g1v2', COUNT(*) FROM silver.erp_px_cat_g1v2;


-- 2. CRM Sales Checks
SELECT
    COUNT(*) FILTER (WHERE sls_order_dt IS NULL) AS null_order_dates,
    COUNT(*) FILTER (WHERE sls_sales IS NULL) AS null_sales,
    COUNT(*) FILTER (WHERE sls_price IS NULL) AS null_prices,
    COUNT(*) FILTER (
        WHERE sls_sales <> sls_quantity * sls_price
    ) AS sales_mismatches,
    COUNT(*) FILTER (WHERE sls_sales < 0) AS negative_sales,
    COUNT(*) FILTER (WHERE sls_price < 0) AS negative_prices
FROM silver.crm_sales_details;


-- 3. CRM Sales Temporal Checks
SELECT
    COUNT(*) FILTER (
        WHERE sls_ship_dt IS NOT NULL
          AND sls_order_dt IS NOT NULL
          AND sls_ship_dt < sls_order_dt
    ) AS ship_before_order,

    COUNT(*) FILTER (
        WHERE sls_due_dt IS NOT NULL
          AND sls_order_dt IS NOT NULL
          AND sls_due_dt < sls_order_dt
    ) AS due_before_order
FROM silver.crm_sales_details;


-- 4. CRM Product Temporal Range Check
SELECT COUNT(*) AS invalid_product_dates
FROM silver.crm_prd_info
WHERE prd_end_dt IS NOT NULL
  AND prd_end_dt < prd_start_dt;


-- 5. ERP Customer Quality Check
SELECT
    COUNT(*) FILTER (WHERE bdate > CURRENT_DATE) AS future_birthdates,
    COUNT(*) FILTER (WHERE gen = 'n/a') AS missing_gender
FROM silver.erp_cust_az12;


-- 6. ERP Location Country Check
SELECT
    COUNT(*) FILTER (WHERE cntry = 'United States') AS united_states,
    COUNT(*) FILTER (WHERE cntry = 'Germany') AS germany,
    COUNT(*) FILTER (WHERE cntry = 'n/a') AS missing_country
FROM silver.erp_loc_a101;
