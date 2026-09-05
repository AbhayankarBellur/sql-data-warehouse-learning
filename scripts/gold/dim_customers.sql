/*
===============================================================================
Gold Layer - dim_customers
===============================================================================
Purpose:
    Build the customer dimension by integrating three Silver sources into a
    single unified business entity.

Sources:
    silver.crm_cust_info   -- primary customer record (name, marital, gender)
    silver.erp_cust_az12   -- ERP demographics (birthdate, gender fallback)
    silver.erp_loc_a101    -- ERP location (country)

Integration keys (proven in GOLD-00):
    crm_cust_info.cst_key = erp_cust_az12.cid  (Silver strips NAS prefix)
    crm_cust_info.cst_key = erp_loc_a101.cid   (Silver strips dashes)

Surrogate key:
    customer_key -- warehouse identity, generated via ROW_NUMBER()
    Replaces source-system cst_id as the Gold identifier.

Business rule -- gender priority:
    CRM gender wins when present (not 'n/a').
    ERP gender is the fallback.
    Rationale: CRM is the primary customer system.

Grain:
    One row = one unique customer.
===============================================================================
*/

CREATE OR REPLACE VIEW gold.dim_customers AS
SELECT
    ROW_NUMBER() OVER (
        ORDER BY c.cst_id
    )                        AS customer_key,

    c.cst_id                 AS customer_id,
    c.cst_key                AS customer_number,
    c.cst_firstname          AS first_name,
    c.cst_lastname           AS last_name,
    c.cst_marital_status     AS marital_status,

    -- CRM gender takes priority; fall back to ERP if CRM is 'n/a'.
    -- Normalize both systems to the same vocabulary: 'Male' / 'Female' / 'n/a'.
    CASE
        WHEN c.cst_gndr = 'M'   THEN 'Male'
        WHEN c.cst_gndr = 'F'   THEN 'Female'
        WHEN c.cst_gndr <> 'n/a' THEN c.cst_gndr   -- forward-safe for any future values
        ELSE COALESCE(e.gen, 'n/a')
    END                      AS gender,

    e.bdate                  AS birthdate,
    l.cntry                  AS country,
    c.cst_create_date        AS create_date

FROM silver.crm_cust_info c
LEFT JOIN silver.erp_cust_az12 e
    ON c.cst_key = e.cid
LEFT JOIN silver.erp_loc_a101 l
    ON c.cst_key = l.cid;
