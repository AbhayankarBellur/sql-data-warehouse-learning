/*
===============================================================================
Gold Layer - View Definitions (Drop/Rebuild)
===============================================================================
Purpose:
    Drop all Gold views in dependency order before rebuilding.
    fact_sales must be dropped first because it references both dimensions.
===============================================================================
*/

DROP VIEW IF EXISTS gold.fact_sales;
DROP VIEW IF EXISTS gold.dim_products;
DROP VIEW IF EXISTS gold.dim_customers;
