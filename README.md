## Revenue SQL Pipeline (Snowflake Medallion Architecture)

This project implements a small, end-to-end **medallion architecture** on **Snowflake** for a revenue use case, using:

- **Bronze**: raw ingestion tables from CSV
- **Silver**: business-modelled layer using a light **Data Vault** pattern
- **Gold**: **One Big Table (OBT)** optimized for analytics and BI

All transformations are expressed as SQL under the `sql/` folder and orchestrated via a YAML job config and an Airflow DAG.

---

### Architecture Overview

- **Bronze (raw)**  
  - Schemas/tables:
    - `bronze.product_bronze` – raw product master data from CSV
    - `bronze.sales_bronze` – raw sales line data from CSV
  - Characteristics:
    - Minimal transformation; types aligned with Snowflake (`NUMBER`, `TIMESTAMP_NTZ`, `VARCHAR`)
    - Loaded via `COPY INTO` from a Snowflake **stage** and **file format**

- **Silver (business / Data Vault)**  
  - Schemas/tables:
    - Hubs: `silver.h_product`, `silver.h_sales_order`
    - Link: `silver.l_product_sales`
    - Satellites: `silver.s_product`, `silver.s_sales`
  - Characteristics:
    - Hash keys built with `MD5_HEX(...)` for stable, engine-agnostic keys
    - Satellites are **insert-only**, with `hashdiff` change detection and effective timestamps
    - This layer cleans and structures the data, but keeps it close to the raw grain

- **Gold (analytics / One Big Table)**  
  - Table: `gold.revenue_obt`
    - Grain: **(order_id, sku_id)** – one row per order line
    - Columns:
      - Keys: `order_id`, `sku_id`
      - Metrics: `units`, `price`, `revenue`
      - Attributes: `sku_description`, dates, audit timestamps
  - View: `gold.v_revenue_obt_powerbi`
    - Thin view over `gold.revenue_obt` for BI tools (e.g. Power BI, dashboards)
  - Loads:
    - **Full**: rebuilds `gold.revenue_obt` from scratch
    - **Incremental**: `MERGE`-based upsert on `(order_id, sku_id)` using source insert timestamps as watermarks

This **one big table paradigm** in the gold layer simplifies reporting: most queries can hit a single, denormalized table instead of joining multiple facts/dimensions.

---

### Snowflake Setup

1. **Create database and schemas**
   - Database: value from `job.engine.database` in `conf/revenue_sql_job.yaml`
   - Schemas (if not already present):
     - `bronze`
     - `silver`
     - `gold`

2. **Stage and file format for CSV loads**
   - Create a **stage** that contains your CSV files:
     - `product_sample.csv`
     - `sales_sample.csv`
   - Create a **file format** for CSV (e.g. `MY_CSV_FF`)
   - Configure both in `conf/revenue_sql_job.yaml`:
     - `job.engine.stage` – e.g. `@MY_STAGE/revenue_sql_pipeline`
     - `job.engine.file_format` – e.g. `MY_CSV_FF`

3. **Snowflake connection**
   - Fill in these fields under `job.engine` in `conf/revenue_sql_job.yaml`:
     - `account`, `user`, `password`, `role`, `warehouse`, `database`, `schema`

---

### SQL Layout

- `sql/bronze/ddl` – create raw tables in `bronze` schema  
- `sql/bronze/dml` – `COPY INTO` to load CSVs into bronze tables  
- `sql/silver/ddl` – create hubs, link, and satellites in `silver`  
- `sql/silver/dml` – incremental loads into hubs/links/satellites using `MD5_HEX` and timestamps  
- `sql/gold/ddl` – create `gold.revenue_obt` OBT table  
- `sql/gold/dml` – full and incremental loads of the OBT from bronze/silver  
- `sql/gold/vdl` – BI-facing views (currently `v_revenue_obt_powerbi`)  

---

### Orchestration: Job Config and DAG

- **Job config**: `conf/revenue_sql_job.yaml`
  - Describes:
    - Engine configuration for Snowflake
    - Base SQL path (`sql/`)
    - Ordered **steps** (bronze DDL/DML → silver DDL/DML → gold DDL/DML → views)
  - The job runner reads this file and executes each SQL file in order.

- **Python job runner**: `jobs/revenue_sql_job.py`
  - Responsibilities:
    - Parse `revenue_sql_job.yaml`
    - Render simple variables in SQL (e.g. `{{ stage }}`, `{{ file_format }}`)
    - Connect to Snowflake using `snowflake-connector-python`
    - Execute each SQL statement in sequence
  - Gold loading mode:
    - `--gold-mode full` – run the full OBT load
    - `--gold-mode incremental` (default) – run the incremental OBT `MERGE`

- **Airflow DAG**: `dags/dag_revenue_sql.py`
  - DAG id: `dag_revenue_sql`
  - Single `PythonOperator` task:
    - Calls `jobs/revenue_sql_job.py` as a subprocess
  - Environment variables (optional overrides):
    - `REVENUE_SQL_PROJECT_ROOT`
    - `REVENUE_SQL_JOB_CONFIG`
    - `REVENUE_SQL_GOLD_MODE` (`full` or `incremental`)

---

### Running the Pipeline (Locally / From Airflow)

1. **Install dependencies**

```bash
pip install snowflake-connector-python pyyaml
```

2. **Set up `conf/revenue_sql_job.yaml`** with your Snowflake account, stage, and file format.

3. **Run locally (CLI)**

```bash
python jobs/revenue_sql_job.py \
  --config conf/revenue_sql_job.yaml \
  --project-root . \
  --gold-mode full
```

4. **Run from Airflow**
   - Deploy `dags/dag_revenue_sql.py` and the project to the Airflow environment
   - Configure Snowflake credentials via:
     - environment variables, or
     - secure config/secret mechanism (depending on your deployment)
   - Trigger `dag_revenue_sql` in the Airflow UI or via API

---

### Extending the Model

- Add more attributes to the gold OBT (`gold.revenue_obt`) by:
  - Extending satellites in silver (e.g. additional product/sales fields)
  - Joining them into the gold full/incremental load SQL
- Introduce more gold-level derived tables or views (e.g. daily revenue, cohort tables) on top of `gold.revenue_obt` without changing the ingestion logic.


