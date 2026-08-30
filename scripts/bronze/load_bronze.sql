/*
===============================================================================
Bronze Layer - Load
===============================================================================
Purpose:
    Load the raw CSV source files into Bronze.

Principle:
    Full load.
    Truncate existing Bronze tables.
    Reload source data.
===============================================================================
*/

TRUNCATE TABLE
    bronze.crm_cust_info,
    bronze.crm_prd_info,
    bronze.crm_sales_details,
    bronze.erp_cust_az12,
    bronze.erp_loc_a101,
    bronze.erp_px_cat_g1v2;


-- ============================================================================
-- CRM
-- ============================================================================

\copy bronze.crm_cust_info FROM 'datasets/crm/cust_info.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');

\copy bronze.crm_prd_info FROM 'datasets/crm/prd_info.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');

\copy bronze.crm_sales_details FROM 'datasets/crm/sales_details.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');


-- ============================================================================
-- ERP
-- ============================================================================

\copy bronze.erp_cust_az12 FROM 'datasets/erp/CUST_AZ12.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');

\copy bronze.erp_loc_a101 FROM 'datasets/erp/LOC_A101.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');

\copy bronze.erp_px_cat_g1v2 FROM 'datasets/erp/PX_CAT_G1V2.csv' WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',');
