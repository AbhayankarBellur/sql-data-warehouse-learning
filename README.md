# SQL Data Warehouse — Learning Record

> A hands-on SQL Data Warehouse built from raw CRM and ERP data, following Baraa's project architecture while independently implementing, profiling, validating, and documenting every transformation.

---

# 1. What This Project Is

This project is a learning-focused implementation of a modern SQL Data Warehouse.

The goal is **not simply to reproduce a finished data warehouse**.

The goal is to understand the engineering decisions that transform messy operational data into trustworthy information that can eventually support business decisions.

The project follows the progression:

```text
RAW SOURCE SYSTEMS
       │
       ▼
    BRONZE
       │
       │  faithful ingestion
       │
       ▼
    SILVER
       │
       │  cleansing + standardization
       │  integration + reconciliation
       │
       ▼
     GOLD
       │
       │  business-facing modeling
       │
       ▼
 BUSINESS INSIGHTS
```

The architecture and learning approach are heavily inspired by Baraa's
**SQL Data Warehouse from Scratch** project.

However, this repository is intentionally structured as a learning implementation:

* Baraa's repository provides the original datasets and reference implementation.
* We inspect the source data ourselves.
* We profile the data before deciding how to transform it.
* We identify actual inconsistencies rather than assuming them.
* We implement the transformations ourselves in PostgreSQL.
* We validate every transformation.
* We document the reasoning behind every decision.

The objective is therefore:

> **Learn why a warehouse transformation exists, not merely learn what SQL statement produces it.**

---

# 2. The Business Problem

The source environment contains data originating from multiple operational systems.

The two major source domains are:

```text
CRM
└── Customer-facing / sales-oriented information

ERP
└── Internal organizational information
```

The source systems do not provide one clean, integrated dataset.

Instead, information is distributed across:

```text
CRM
├── Customers
├── Products
└── Sales

ERP
├── Customers
├── Locations
└── Product Categories
```

Each source has its own:

* identifiers
* naming conventions
* formats
* missing values
* representations
* business rules
* data-quality problems

The warehouse exists to turn these independent operational datasets into a consistent analytical foundation.

---

# 3. Our Mental Model of Warehousing

The most important conceptual understanding developed during this project is:

> **A data warehouse is not simply a database containing copied data.**

It is a controlled pipeline that:

```text
Extracts information in its source form
              ↓
Preserves it
              ↓
Transforms it into a pipeline-specific representation
              ↓
Integrates information from different systems
              ↓
Produces reusable business facts and dimensions
              ↓
Enables business decisions
```

This gives each layer a different responsibility.

---

# 4. Bronze Layer

## Purpose

Bronze is the **landing zone**.

The principle is:

> Preserve what came from the source.

Bronze should therefore be minimally transformed.

We loaded all six source datasets into PostgreSQL:

| Source | Bronze Table               |   Rows |
| ------ | -------------------------- | -----: |
| CRM    | `bronze.crm_cust_info`     | 18,494 |
| CRM    | `bronze.crm_prd_info`      |    397 |
| CRM    | `bronze.crm_sales_details` | 60,398 |
| ERP    | `bronze.erp_cust_az12`     | 18,484 |
| ERP    | `bronze.erp_loc_a101`      | 18,484 |
| ERP    | `bronze.erp_px_cat_g1v2`   |     37 |

Bronze deliberately retained source problems.

For example:

* duplicate customers
* NULL customer IDs
* blank gender
* invalid dates
* negative prices
* inconsistent country names
* inconsistent gender representations

This is important because **Silver needs evidence of what actually came from the source**.

If we cleaned everything during ingestion, we would lose the ability to distinguish:

```text
SOURCE DATA
      vs
OUR TRANSFORMATION
```

---

# 5. Silver Layer

Silver is where the warehouse begins to establish **trustworthy, standardized data**.

The Silver layer answers questions such as:

* Is this identifier valid?
* Are duplicates removed?
* Are dates actually dates?
* Are different representations of the same concept standardized?
* Can missing values be derived?
* Are calculations internally consistent?
* Can CRM and ERP records be joined?
* Are historical records represented correctly?

Our six Silver tables are:

```text
silver
├── crm_cust_info
├── crm_prd_info
├── crm_sales_details
├── erp_cust_az12
├── erp_loc_a101
└── erp_px_cat_g1v2
```

---

# 6. Evolution So Far

## Phase 0 — PostgreSQL Infrastructure

The project was implemented using PostgreSQL rather than SQL Server.

We created:

```text
datawarehouse
```

with:

```text
bronze
silver
gold
```

schemas.

The Git repository was initialized and the database infrastructure was committed.

---

# Phase 1 — Bronze Ingestion

All six source datasets were loaded without attempting to clean their underlying data.

Result:

```text
CRM Customers       18,494
CRM Products           397
CRM Sales           60,398
ERP Customers       18,484
ERP Locations       18,484
ERP Categories          37
```

The Bronze layer became our source-of-truth landing layer.

---

# 7. Bronze → Silver Discovery

Before transforming Silver, we performed a complete profiling exercise.

This was a deliberate architectural choice.

Instead of:

```text
discover problem
→ fix problem
→ discover next problem
→ fix problem
```

we changed the workflow to:

```text
PROFILE EVERYTHING
       ↓
BUILD ISSUE REGISTER
       ↓
DESIGN TRANSFORMATIONS
       ↓
IMPLEMENT SILVER
       ↓
VALIDATE EVERYTHING
```

This is significantly closer to how a real data engineering workflow should operate.

---

# 8. Table-by-Table Discovery

# 8.1 CRM Customer

## Bronze Discovery

Bronze contained:

```text
Rows                         18,494
Non-null customer IDs        18,490
NULL customer IDs                 4
Distinct non-null IDs        18,484
```

Therefore:

```text
18,490 non-null records
-
18,484 unique customers
=
6 redundant records
```

### Duplicate customers

The duplicate IDs were:

```text
29433 → 2 records
29449 → 2 records
29466 → 3 records
29473 → 2 records
29483 → 2 records
```

The records had different creation dates.

Example:

```text
29466
2026-01-25
2026-01-26
2026-01-27
```

Therefore the correct deduplication rule was:

```sql
ROW_NUMBER()
OVER (
    PARTITION BY cst_id
    ORDER BY cst_create_date DESC
)
```

and retain:

```text
row_num = 1
```

### Why?

The latest record represents the most recent version of the customer's information.

---

## Attribute discovery

### Marital status

Bronze contained:

```text
M       10,013
S        8,474
blank        7
```

### Gender

Bronze contained:

```text
M       7,068
F       6,848
blank   4,578
```

### Names

```text
Missing first names    8
Missing last names     7
```

### Silver solution

```text
NULL customer ID
        ↓
remove

duplicate customer ID
        ↓
retain latest record

blank attributes
        ↓
n/a

text fields
        ↓
TRIM
```

An interesting discovery was that all seven blank marital-status records disappeared naturally after customer filtering and deduplication.

This demonstrated that **the order of transformations matters**.

---

# 8.2 CRM Product

## Bronze Discovery

```text
Rows                 397
Distinct prd_id      397
NULL costs             2
NULL start dates       0
```

The product ID itself was clean.

The problem was historical versioning.

For example:

```text
prd_key = AC-HE-HL-U509-R
```

appeared as:

```text
2011-07-01 → 2007-12-28
2012-07-01 → 2008-12-27
2013-07-01 → NULL
```

The historical end dates occurred before the start dates.

That is impossible as an effective date range.

---

## Why this mattered

Product records represent versions of a product.

We therefore needed:

```text
version 1
version 2
version 3
```

to form continuous historical ranges.

The source's end dates could not be trusted.

---

## Silver solution

Use:

```sql
LEAD(prd_start_dt)
OVER (
    PARTITION BY prd_key
    ORDER BY prd_start_dt
)
```

Then:

```text
next start date
       -
1 day
       =
current end date
```

The final/current version remains:

```text
prd_end_dt = NULL
```

The resulting helmet history became:

```text
2011-07-01 → 2012-06-30
2012-07-01 → 2013-06-30
2013-07-01 → NULL
```

Validation:

```text
prd_end_dt < prd_start_dt
        ↓
0 rows
```

---

# 8.3 CRM Sales Details

This was the most significant Silver cleansing exercise.

Bronze contained:

```text
60,398 transactions
```

## Completeness problems

```text
Missing sales       8
Missing prices      7
```

## Date problems

```text
Zero order dates              17
Garbage date                  1+
Additional out-of-range date   1
```

Silver ultimately produced:

```text
NULL order dates = 19
```

rather than allowing invalid integer dates into the analytical layer.

---

## Financial consistency

We found:

```text
Negative sales       3
Negative prices      5
Zero sales           2
```

We also found:

```text
20 rows
```

where:

```text
sales <> quantity × price
```

---

## Key observation

The underlying relationship was still recoverable:

```text
sales = quantity × price
```

and the anomalous records were consistent with the use of incorrect signs / incomplete values.

Therefore Silver standardized the numeric values and reconciled the derived fields.

---

## Silver solution

Quantities and prices were normalized using:

```sql
ABS(...)
```

Missing sales could be derived from:

```text
quantity × price
```

Missing prices could be derived from:

```text
sales / quantity
```

with:

```sql
NULLIF(quantity, 0)
```

to prevent division-by-zero.

The resulting Silver validation produced:

```text
NULL sales             0
NULL prices            0
Sales mismatches       0
Negative sales         0
Negative prices        0
```

This is an important distinction:

> Bronze preserved the anomaly. Silver produced a mathematically consistent representation.

---

# 8.4 ERP Customer

## Bronze Discovery

```text
Rows                 18,484
Distinct IDs         18,484
```

The identifier itself was unique.

The problems were representation and validity.

---

## Gender

Bronze contained:

```text
Male      8,608
Female    8,391
F             5
M             4
blank      1,476
```

This represents the same concepts using multiple encodings.

---

## Silver solution

```text
M / Male
    ↓
Male

F / Female
    ↓
Female

blank
    ↓
n/a
```

Result:

```text
Missing gender = 1,476
```

The missingness wasn't falsely "fixed".

It was **standardized**.

---

## Birthdates

We discovered:

```text
16 future birthdates
```

Including extreme placeholders such as:

```text
9999-11-20
9999-09-13
2980-03-09
```

and future years such as:

```text
2038
2042
2045
2050
2055
2065
2066
2080
```

The appropriate rule was therefore:

```sql
CASE
    WHEN bdate > CURRENT_DATE
        THEN NULL
    ELSE bdate
END
```

Validation:

```text
Future birthdates = 0
```

---

## Customer key normalization

The ERP system contains identifiers with prefixes such as:

```text
NAS...
AW0...
```

The `NAS` prefix was removed where appropriate so that the identifier can participate in cross-system integration.

The important lesson:

> Different source-system key formats do not necessarily indicate different entities.

---

# 8.5 ERP Location

## Bronze Discovery

```text
Rows                 18,484
Missing countries       337
```

The major issue was inconsistent representation.

### United States

```text
United States    3,391
USA              2,591
US               1,500
```

These all represent:

```text
United States
```

### Germany

```text
Germany          1,214
DE                 566
```

These represent:

```text
Germany
```

---

## Customer ID formatting

ERP:

```text
AW-00011000
```

CRM:

```text
AW00011000
```

The values represent the same identifier but use different formatting.

Silver therefore applies:

```sql
REPLACE(TRIM(cid), '-', '')
```

---

## Silver country solution

```text
US
USA
United States
       ↓
United States

DE
Germany
       ↓
Germany

NULL / blank
       ↓
n/a
```

Validation:

```text
United States    7,482
Germany          1,780
n/a                337
```

---

# 8.6 ERP Product Category

This source taught an equally important lesson:

> **Not every dataset contains a problem that needs fixing.**

Bronze profiling showed:

```text
Rows                   37
Distinct IDs           37
Missing IDs             0
Missing categories      0
Missing subcategories   0
Missing maintenance     0
```

Therefore we did not invent cleansing rules.

The Silver transformation is primarily:

```text
TRIM
+
type consistency
```

Result:

```text
37 rows
37 unique IDs
0 missing values
```

---

# 9. Master Data-Quality Cheat Sheet

This table is the reusable mental model for future warehouse projects.

| Inconsistency                   | Example                               | Why it matters                             | Typical solution                               |
| ------------------------------- | ------------------------------------- | ------------------------------------------ | ---------------------------------------------- |
| NULL primary key                | `cst_id = NULL`                       | Record cannot reliably identify an entity  | Filter/quarantine                              |
| Duplicate entity ID             | `29466` appears 3 times               | Can double-count entities                  | `ROW_NUMBER()` + business rule                 |
| Duplicate latest/oldest records | Multiple customer versions            | Need one authoritative record              | Keep latest by timestamp                       |
| Blank string                    | `' '`                                 | Looks non-null but contains no information | `TRIM()` + normalize                           |
| NULL categorical value          | `gender = NULL`                       | Breaks grouping/analytics                  | `n/a` where appropriate                        |
| Inconsistent category           | `M`, `Male`                           | Same concept represented differently       | Canonical mapping                              |
| Inconsistent country            | `US`, `USA`, `United States`          | Fragmented aggregations                    | Canonical mapping                              |
| Inconsistent code               | `DE`, `Germany`                       | Same entity represented differently        | Canonical mapping                              |
| Formatting mismatch             | `AW-00011000` vs `AW00011000`         | Prevents joins                             | Remove/standardize formatting                  |
| Invalid date                    | `5489`                                | Cannot represent intended calendar date    | Convert invalid value to `NULL`                |
| Zero date placeholder           | `0`                                   | Not a real date                            | `NULL`                                         |
| Future birthdate                | `9999-11-20`                          | Violates business meaning                  | `NULL`                                         |
| End date before start date      | `2011-07-01 → 2007-12-28`             | Impossible temporal range                  | Derive end date using `LEAD()`                 |
| Open-ended current record       | `end_date = NULL`                     | Current record has no known end            | Preserve `NULL`                                |
| Missing derived measure         | `sales = NULL`                        | Prevents analysis                          | Derive from trusted components                 |
| Missing price                   | `price = NULL`                        | Prevents revenue calculations              | Derive from sales / quantity                   |
| Calculation mismatch            | `sales ≠ quantity × price`            | Financial inconsistency                    | Recalculate/reconcile                          |
| Negative numeric value          | `price = -1701`                       | May violate business semantics             | Validate business rule; normalize if justified |
| Zero numeric value              | `sales = 0`                           | May represent error or legitimate value    | Investigate before changing                    |
| Missing descriptive field       | `first_name = NULL`                   | Incomplete dimension attribute             | Preserve NULL / `n/a` depending on semantics   |
| Whitespace                      | `' Male '`                            | Creates false distinct values              | `TRIM()`                                       |
| Case inconsistency              | `male`, `Male`, `MALE`                | Fragments grouping                         | `UPPER()` / `LOWER()` + mapping                |
| Source-specific prefix          | `NAS...`                              | Prevents cross-system integration          | Normalize according to integration rule        |
| Different source keys           | CRM vs ERP identifiers                | Prevents joins                             | Create canonical integration key               |
| Unexpected category             | New/unrecognized code                 | Transformation may silently misclassify    | Profile + explicit mapping                     |
| Missing reference value         | Unknown product category              | Breaks dimensional joins                   | `n/a` / unknown member                         |
| Invalid foreign key             | Sales references nonexistent customer | Creates orphan facts                       | Validate against dimension/master data         |
| Orphan transaction              | Product key absent from product table | Prevents trustworthy joins                 | Investigate / quarantine                       |
| Overlapping historical ranges   | Two versions active simultaneously    | Ambiguous historical state                 | Rebuild effective-date ranges                  |
| Gaps in historical ranges       | No active version for period          | Historical analysis becomes incomplete     | Derive/validate effective ranges               |
| Inconsistent numeric precision  | `10`, `10.0`, `10.00`                 | Can cause representation differences       | Standardize data type                          |
| Integer date                    | `20260127`                            | Difficult to use analytically              | Convert to `DATE`                              |
| Text numeric                    | `'12'`                                | Prevents numerical operations              | Cast to numeric after validation               |
| Placeholder text                | `'Unknown'`, `'N/A'`, `'-'`           | Multiple representations of missingness    | Canonical missing-value representation         |
| Empty string vs NULL            | `''` vs `NULL`                        | Different SQL semantics                    | Normalize both                                 |
| Invalid enum                    | Unexpected gender/category code       | Indicates source quality issue             | Profile and map explicitly                     |
| Duplicate fact                  | Same transaction repeated             | Inflates measures                          | Define fact grain + deduplicate                |

---

# 10. The Three Types of Data Quality Problems

A useful classification emerged from this project.

## A. Structural problems

These concern the shape of the data.

Examples:

```text
duplicate IDs
missing IDs
invalid keys
orphan records
```

Solutions often involve:

```text
deduplication
filtering
key normalization
referential validation
```

---

## B. Semantic problems

The value exists, but its meaning or representation is inconsistent.

Examples:

```text
M vs Male
US vs USA vs United States
DE vs Germany
```

Solutions:

```text
canonical mappings
standardized representations
business definitions
```

---

## C. Validity problems

The value exists but violates the rules of the domain.

Examples:

```text
birthdate in 9999
end date before start date
negative price
sales != quantity × price
```

Solutions require:

```text
business rules
derivation
reconciliation
validation
```

This distinction is extremely useful because it prevents treating every data-quality problem as simply "NULL cleanup".

---

# 11. Bronze vs Silver — The Fundamental Difference

| Bronze                     | Silver                           |
| -------------------------- | -------------------------------- |
| Raw representation         | Trusted representation           |
| Source-oriented            | Pipeline-oriented                |
| Preserve anomalies         | Resolve justified anomalies      |
| Minimal transformation     | Cleansing                        |
| Source formats             | Canonical formats                |
| May contain duplicates     | Entity-level duplicates resolved |
| May contain invalid values | Invalid values handled           |
| Source identifiers         | Integration-friendly identifiers |
| Audit/source reference     | Analytical foundation            |

The key principle is:

> **Bronze tells us what the source said. Silver tells us what we can reasonably trust.**

---

# 12. Why We Profile Before Transforming

The project initially approached Silver table-by-table.

That works for following a tutorial, but it hides an important engineering principle.

A better workflow is:

```text
              SOURCE
                 │
                 ▼
          ┌─────────────┐
          │   BRONZE    │
          └──────┬──────┘
                 │
                 ▼
       ┌───────────────────┐
       │ COMPLETE PROFILING│
       └─────────┬─────────┘
                 │
                 ▼
          ISSUE REGISTER
                 │
                 ▼
      TRANSFORMATION DESIGN
                 │
                 ▼
        SILVER IMPLEMENTATION
                 │
                 ▼
       COMPLETE VALIDATION
```

This prevents repeatedly rebuilding scripts every time a new anomaly appears.

It also separates:

```text
DISCOVERY
```

from:

```text
IMPLEMENTATION
```

which is a much better engineering habit.

---

# 13. Current Project Architecture

```text
sql-data-warehouse-learning/
│
├── datasets/
│   ├── source_crm/
│   └── source_erp/
│
├── scripts/
│   ├── bronze/
│   │   ├── ddl_bronze.sql
│   │   └── load_bronze.sql
│   │
│   └── silver/
│       ├── ddl_silver.sql
│       └── load_silver.sql
│
├── tests/
│   ├── bronze/
│   │   └── validate_bronze.sql
│   │
│   └── silver/
│       └── validate_silver.sql
│
└── learning/
    └── README.md
```

The exact directory structure can evolve, but the conceptual separation should remain:

```text
DDL
LOAD / TRANSFORM
TEST
LEARNING DOCUMENTATION
```

---

# 14. Git Evolution

The project is being developed incrementally rather than as one giant commit.

Current progression:

```text
feat: initialize PostgreSQL data warehouse
              ↓
feat: implement and load bronze layer tables
              ↓
feat: cleanse CRM customer data in silver layer
              ↓
Silver implementation completed
              ↓
NEXT: consolidate Silver implementation commit
```

Each commit represents an architectural milestone rather than an arbitrary collection of files.

---

# 15. Current State

At the end of the Bronze + Silver stages:

```text
                    SOURCE
                      │
            ┌─────────┴─────────┐
            ▼                   ▼
           CRM                 ERP
            │                   │
            └─────────┬─────────┘
                      ▼
                   BRONZE
                      │
             raw source data
                      │
                      ▼
                   SILVER
                      │
        ┌─────────────┼─────────────┐
        │             │             │
     Cleaned      Standardized   Reconciled
        │             │             │
        └─────────────┼─────────────┘
                      ▼
                6 Silver tables
                      │
                      ▼
                   GOLD
                    NEXT
```

Current Silver row counts:

```text
crm_cust_info          18,484
crm_prd_info              397
crm_sales_details      60,398
erp_cust_az12          18,484
erp_loc_a101           18,484
erp_px_cat_g1v2            37
```

All planned Silver validation checks currently pass.

---

# 16. What We Have Actually Learned

The project has already moved beyond learning individual SQL statements.

The major concepts encountered are:

### Data profiling

```sql
COUNT()
COUNT(DISTINCT ...)
MIN()
MAX()
GROUP BY
FILTER
```

### Deduplication

```sql
ROW_NUMBER()
PARTITION BY
ORDER BY
```

### Data standardization

```sql
TRIM()
UPPER()
CASE
```

### Date handling

```sql
TO_DATE()
LEAD()
INTERVAL
```

### Missing-value handling

```sql
NULL
COALESCE()
NULLIF()
CASE
```

### Data reconciliation

```text
sales = quantity × price
```

### Cross-system integration

```text
CRM key
   ↕
ERP key
```

### Historical data modeling

```text
effective start
effective end
current record
```

### Validation

```text
expected row counts
uniqueness
null checks
range checks
business-rule checks
```

---

# 17. The Deeper Lesson

The most important lesson from Bronze and Silver is:

> **Data engineering is largely the discipline of making implicit assumptions explicit.**

For example:

```text
"29466 appears three times."
```

is a data observation.

But:

```text
"Keep the record with the latest creation date."
```

is a business/engineering rule.

Likewise:

```text
"US, USA and United States appear."
```

is an observation.

While:

```text
"All three should become United States."
```

is a semantic decision.

And:

```text
"sales does not equal quantity × price."
```

is an anomaly.

While:

```text
"sales should be reconstructed from quantity × price."
```

is a transformation rule.

A good data engineer constantly moves through:

```text
OBSERVE
   ↓
QUESTION
   ↓
UNDERSTAND
   ↓
DEFINE RULE
   ↓
TRANSFORM
   ↓
VALIDATE
```

That is the real skill this project is teaching.

---

# 18. Master Pipeline Cheat Sheet

When approaching a new source table, ask these questions in order:

```text
1. What is the grain?
   └── What does one row represent?

2. What is the primary/business key?
   └── Is it NULL?
   └── Is it unique?

3. Are there duplicates?
   └── Are they genuine duplicates?
   └── Or historical versions?

4. Are values complete?
   └── NULL?
   └── blank?
   └── placeholder?

5. Are categorical values consistent?
   └── M / Male?
   └── US / USA?

6. Are identifiers consistent?
   └── AW-123 vs AW123?

7. Are dates valid?
   └── zero?
   └── impossible?
   └── future?
   └── end < start?

8. Are numeric values valid?
   └── negative?
   └── zero?
   └── impossible?

9. Can missing values be derived?
   └── sales = qty × price?

10. Can records be integrated with another source?
    └── Are keys compatible?

11. What assumptions are we making?

12. How will we prove the transformation worked?
```

---

# 19. Bronze → Silver Definition

At this stage, our working definition is:

## Bronze

> **Faithful representation of source data.**

## Silver

> **Cleansed, standardized, reconciled and integration-ready representation of source data.**

## Gold

> **Reusable business-facing representation of trusted information, optimized around business questions and decision drivers.**

Gold is therefore not simply "Silver with more columns."

It represents a shift from:

```text
DATA ENGINEERING
```

toward:

```text
BUSINESS MODELING
```

---

# 20. Next Evolution — Gold

The next major stage is Gold.

We will take the trusted Silver data and ask:

```text
What does the business actually want to know?
```

Rather than simply creating another cleaned copy of the tables.

The likely conceptual model becomes:

```text
                 GOLD
                  │
        ┌─────────┴─────────┐
        ▼                   ▼
   DIMENSIONS              FACT
        │                   │
        │                   │
   Customer             Sales
   Product
```

The Silver layer gives us trustworthy building blocks.

Gold will turn those building blocks into:

```text
business entities
        +
business events
        +
business measures
        +
reusable analytical relationships
```

That is the next major architectural transition in the project.

---

# 21. Project Philosophy

This project follows five rules.

### Rule 1 — Never transform blindly

First understand the source.

### Rule 2 — Preserve the source

Bronze should retain what actually arrived.

### Rule 3 — Make transformation decisions explicit

Every cleansing rule should have a reason.

### Rule 4 — Validate assumptions

A successful SQL execution does not mean a successful pipeline.

### Rule 5 — Learn the pattern, not the script

The goal is eventually to look at a completely unfamiliar dataset and know:

```text
How do I profile it?
How do I identify its grain?
How do I detect quality problems?
How do I determine the correct business rule?
How do I transform it?
How do I prove it is correct?
```

---

# 22. Current Milestone

```text
╔══════════════════════════════════════════╗
║        DATA WAREHOUSE LEARNING            ║
╠══════════════════════════════════════════╣
║                                          ║
║  PostgreSQL Infrastructure       ✓       ║
║                                          ║
║  Bronze Ingestion               ✓       ║
║                                          ║
║  Bronze Validation              ✓       ║
║                                          ║
║  Complete Silver Discovery      ✓       ║
║                                          ║
║  Silver Transformation          ✓       ║
║                                          ║
║  Silver Validation              ✓       ║
║                                          ║
║  GOLD MODELING                    →       ║
║                                          ║
║  ANALYTICS                         →       ║
║                                          ║
╚══════════════════════════════════════════╝
```

The project has therefore evolved from:

```text
"Can I load CSV files into PostgreSQL?"
```

to:

```text
"Can I systematically transform multiple messy operational
sources into a trustworthy integrated analytical foundation?"
```

The next question is:

> **What business model should we build on top of that foundation?**

─
