/*
===============================================================================
Gold Layer - dim_products
===============================================================================
Purpose:
    Build the product dimension by integrating two Silver sources into a
    single unified business entity representing current products.

Sources:
    silver.crm_prd_info      -- primary product record (name, cost, line, dates)
    silver.erp_px_cat_g1v2   -- ERP category enrichment (category, subcategory,
                                maintenance flag)

Integration key (proven in GOLD-00):
    REPLACE(SUBSTRING(prd_key FROM 1 FOR 5), '-', '_') = erp_px_cat_g1v2.id
    Example: 'AC-BC-WB-H098' → 'AC-BC' → 'AC_BC' → matches id 'AC_BC'

    Known anomaly -- pedals (CO-PE-PD-xxx):
    The CRM key uses segment 2 = 'PE' but the ERP category id is 'CO_PD'
    (segments 1+3). A CASE handles this single exception explicitly rather
    than changing the general rule.

Derived column -- product_code:
    SUBSTRING(prd_key FROM 7)
    Example: 'AC-BC-WB-H098' → 'WB-H098'
    This is the key used by crm_sales_details.sls_prd_key.
    Exposing it here means fact_sales can join on a clean dimension column
    rather than embedding substring logic in the fact view.

Surrogate key:
    product_key -- warehouse identity, generated via ROW_NUMBER().

Grain decision:
    One row = one current product (prd_end_dt IS NULL).
    Historical product versions are excluded from the analytical dimension.
    Rationale: Gold represents the current business model, not change history.
===============================================================================
*/

CREATE OR REPLACE VIEW gold.dim_products AS
SELECT
    ROW_NUMBER() OVER (
        ORDER BY p.prd_start_dt, p.prd_key
    )                                   AS product_key,

    p.prd_id                            AS product_id,
    p.prd_key                           AS product_number,
    SUBSTRING(p.prd_key FROM 7)         AS product_code,
    p.prd_nm                            AS product_name,
    p.prd_cost                          AS cost,
    p.prd_line                          AS product_line,
    c.cat                               AS category,
    c.subcat                            AS subcategory,
    c.maintenance

FROM silver.crm_prd_info p
LEFT JOIN silver.erp_px_cat_g1v2 c
    ON CASE
           -- Pedal anomaly: CRM key is CO-PE-PD-xxx but ERP category is CO_PD.
           -- Segment 2 ('PE') is a sub-grouping, not the ERP category code.
           -- Use segment 1 + segment 3 for this family only.
           WHEN SPLIT_PART(p.prd_key, '-', 1) = 'CO'
            AND SPLIT_PART(p.prd_key, '-', 2) = 'PE'
               THEN SPLIT_PART(p.prd_key, '-', 1) || '_' || SPLIT_PART(p.prd_key, '-', 3)
           -- Standard rule: segments 1+2, dash replaced with underscore.
           ELSE REPLACE(SUBSTRING(p.prd_key FROM 1 FOR 5), '-', '_')
       END = c.id
WHERE p.prd_end_dt IS NULL;
