# SQL Data Warehouse — Bronze → Silver → Gold → Dashboard

A complete, production-style data warehouse built on **PostgreSQL**, following the
medallion architecture (Bronze → Silver → Gold) and ending with a live
**Streamlit + Plotly** business analytics dashboard.

---

## Architecture

```
SOURCE DATA (CSV)
      ↓
BRONZE  — raw ingestion, no transformation
      ↓
SILVER  — cleansed, standardized, deduplicated
      ↓
GOLD    — star schema (dim_customers, dim_products, fact_sales)
      ↓
DASHBOARD — Streamlit + Plotly, consuming Gold only
```

---

## Layers

### Bronze
Raw data loaded directly from CSV files. No transformations applied.

| Table | Source |
|---|---|
| `bronze.crm_cust_info` | `datasets/crm/cust_info.csv` |
| `bronze.crm_prd_info` | `datasets/crm/prd_info.csv` |
| `bronze.crm_sales_details` | `datasets/crm/sales_details.csv` |
| `bronze.erp_cust_az12` | `datasets/erp/CUST_AZ12.csv` |
| `bronze.erp_loc_a101` | `datasets/erp/LOC_A101.csv` |
| `bronze.erp_px_cat_g1v2` | `datasets/erp/PX_CAT_G1V2.csv` |

### Silver
Cleansed and standardized tables. Key transformations:
- Deduplication of customer records (latest `cst_create_date` wins)
- Date normalization from `YYYYMMDD` integers to `DATE`
- Sales arithmetic reconciliation (`sales = quantity × price`)
- Gender vocabulary normalization (`M/Male/F/Female → Male/Female/n/a`)
- ERP customer key stripping (`NAS` prefix, `-` dashes)
- Country name standardization (`US/USA → United States`, `DE → Germany`)

### Gold (Star Schema)
Three PostgreSQL **views** exposing the business-ready model.

```
gold.dim_customers   18,484 rows   — customer_key (surrogate PK)
gold.dim_products       295 rows   — product_key  (surrogate PK)
gold.fact_sales      60,398 rows   — references both dimensions
```

**dim_customers** integrates three Silver sources:
- `crm_cust_info` → name, marital status, gender (primary)
- `erp_cust_az12` → birthdate, gender (fallback)
- `erp_loc_a101`  → country

**dim_products** integrates two Silver sources:
- `crm_prd_info`     → product name, cost, line, dates
- `erp_px_cat_g1v2`  → category, subcategory, maintenance flag

Filtered to `prd_end_dt IS NULL` — current products only.

**fact_sales** joins through Gold dimensions. Grain: one product line per order.

---

## Key Metrics (2011–2013, full years)

| Metric | Value |
|---|---|
| Total Revenue | $29.4M |
| Total Profit | $11.7M |
| Overall Margin | 39.8% |
| Total Orders | 27,659 |
| Avg Order Value | $1,061 |
| Customers | 18,484 |

### Category breakdown

| Category | Revenue | Margin |
|---|---|---|
| Bikes | $28.3M | 39.2% |
| Accessories | $700K | **62.8%** |
| Clothing | $340K | 40.2% |

### Top markets
United States ($9.2M) and Australia ($9.1M) together account for 62% of revenue.

---

## Project Structure

```
sql-data-warehouse-learning/
│
├── datasets/
│   ├── crm/          — cust_info.csv, prd_info.csv, sales_details.csv
│   └── erp/          — CUST_AZ12.csv, LOC_A101.csv, PX_CAT_G1V2.csv
│
├── scripts/
│   ├── init_database.sql
│   ├── bronze/
│   │   ├── ddl_bronze.sql
│   │   └── load_bronze.sql
│   ├── silver/
│   │   ├── ddl_silver.sql
│   │   └── load_silver.sql
│   └── gold/
│       ├── ddl_gold.sql        — DROP VIEW statements (rebuild order)
│       ├── dim_customers.sql
│       ├── dim_products.sql
│       └── fact_sales.sql
│
├── scripts/analytics/
│   ├── business_metrics.sql    — exploratory metric queries
│   └── dashboard_metrics.sql  — final dashboard query set (incl. profit)
│
├── tests/
│   ├── bronze/validate_bronze.sql
│   ├── silver/validate_silver.sql
│   └── gold/validate_gold.sql
│
└── dashboard/
    ├── app.py          — Streamlit dashboard
    ├── database.py     — PostgreSQL connection (psycopg)
    ├── queries.py      — all Gold-layer queries
    └── requirements.txt
```

---

## Running the Warehouse

### Prerequisites
- PostgreSQL (tested on PostgreSQL 16, portable install)
- Python 3.12+

### 1. Start PostgreSQL
```powershell
& "D:\pgsql\pgsql\bin\pg_ctl.exe" -D "D:\pgsql\data" -l "D:\pgsql\pg.log" start
```

### 2. Create the database
```powershell
$env:PGPASSWORD = "12345"
& "D:\pgsql\pgsql\bin\createdb.exe" -U postgres datawarehouse
```

### 3. Run the pipeline in order
```powershell
$psql = "D:\pgsql\pgsql\bin\psql.exe"
$db   = "-U postgres -d datawarehouse"

& $psql $db -f scripts/init_database.sql
& $psql $db -f scripts/bronze/ddl_bronze.sql
& $psql $db -f scripts/bronze/load_bronze.sql
& $psql $db -f scripts/silver/ddl_silver.sql
& $psql $db -f scripts/silver/load_silver.sql
& $psql $db -f scripts/gold/ddl_gold.sql
& $psql $db -f scripts/gold/dim_customers.sql
& $psql $db -f scripts/gold/dim_products.sql
& $psql $db -f scripts/gold/fact_sales.sql
```

### 4. Run the dashboard
```powershell
$env:POSTGRES_PASSWORD = "12345"
cd dashboard
pip install -r requirements.txt
streamlit run app.py
```

Open **http://localhost:8501**

---

## Design Decisions

**Why views for Gold instead of tables?**
Gold represents a business model, not another ingestion store. Views ensure
the Gold layer always reflects the current Silver data without a separate
load step.

**Why surrogate keys in Gold?**
Business entities (Customer, Product) shouldn't be identified by source-system
keys. `customer_key` and `product_key` give the warehouse its own stable identity,
independent of CRM or ERP key structures.

**Why does `fact_sales` join through Gold dimensions instead of Silver directly?**
The source-system complexity (product key suffix extraction, customer key
normalization) is absorbed inside the dimension views. The fact view stays
clean — it only knows `customer_id` and `product_code`, not how those were
derived.

**Profit calculation**
`profit = sales_amount - (quantity × cost)`. Validated: all 60,398 sales rows
have non-null, non-zero product cost. Minimum line profit is $1 — no negative
margins in this dataset.

---

## Dashboard Sections

1. **Executive KPIs** — Revenue, Profit, Margin, Orders, AOV, Customers
2. **Monthly Trend** — Revenue & Profit line chart (2011–2013)
3. **Category Performance** — Revenue bar coloured by margin
4. **Country Performance** — Revenue by market
5. **Margin by Category** — Bar chart highlighting the Accessories margin story
6. **Yearly Revenue vs Profit** — Grouped bar showing the 2012 dip / 2013 surge
7. **Top 10 Products** — Table with Revenue, Profit, Margin, Units Sold

---

## Data Sources

Based on the [Data Warehouse Project by Baraa Khatib Salkini](https://github.com/DataWithBaraa).
Implemented in **PostgreSQL** rather than SQL Server, preserving the architecture
and modeling reasoning while adapting all syntax for the PostgreSQL engine.
