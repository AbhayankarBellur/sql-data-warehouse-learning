/*
===============================================================================
Bronze Layer - Table Definitions
===============================================================================
Purpose:
    Create Bronze tables that mirror the source CSV files.

Principle:
    Bronze contains raw source data.
    No cleansing, standardization, or business transformations happen here.
===============================================================================
*/

DROP TABLE IF EXISTS bronze.crm_cust_info;
DROP TABLE IF EXISTS bronze.crm_prd_info;
DROP TABLE IF EXISTS bronze.crm_sales_details;
DROP TABLE IF EXISTS bronze.erp_cust_az12;
DROP TABLE IF EXISTS bronze.erp_loc_a101;
DROP TABLE IF EXISTS bronze.erp_px_cat_g1v2;


-- CRM: Customer Information
CREATE TABLE bronze.crm_cust_info (
    cst_id            INTEGER,
    cst_key           TEXT,
    cst_firstname     TEXT,
    cst_lastname      TEXT,
    cst_marital_status TEXT,
    cst_gndr          TEXT,
    cst_create_date   DATE
);


-- CRM: Product Information
CREATE TABLE bronze.crm_prd_info (
    prd_id       INTEGER,
    prd_key      TEXT,
    prd_nm       TEXT,
    prd_cost     NUMERIC,
    prd_line     TEXT,
    prd_start_dt DATE,
    prd_end_dt   DATE
);


-- CRM: Sales Details
CREATE TABLE bronze.crm_sales_details (
    sls_ord_num  TEXT,
    sls_prd_key  TEXT,
    sls_cust_id  INTEGER,
    sls_order_dt INTEGER,
    sls_ship_dt  INTEGER,
    sls_due_dt   INTEGER,
    sls_sales    NUMERIC,
    sls_quantity INTEGER,
    sls_price    NUMERIC
);


-- ERP: Customer Information
CREATE TABLE bronze.erp_cust_az12 (
    cid    TEXT,
    bdate  DATE,
    gen    TEXT
);


-- ERP: Location
CREATE TABLE bronze.erp_loc_a101 (
    cid    TEXT,
    cntry  TEXT
);


-- ERP: Product Category
CREATE TABLE bronze.erp_px_cat_g1v2 (
    id          TEXT,
    cat         TEXT,
    subcat      TEXT,
    maintenance TEXT
);
