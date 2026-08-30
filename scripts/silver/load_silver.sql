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
