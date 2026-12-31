# NYC 311 Data Platform

An end-to-end data platform built on public data: the
[NYC 311 Service Requests](https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2010-to-Present/erm2-nwe9)
dataset (~330k requests per month), from raw ingestion to analytics.

The project grows week by week. Current status: **ingestion and dbt layers
(raw → bronze → silver → gold) running on DuckDB (local) and Snowflake (cloud).**

## Architecture

```
NYC Open Data API (Socrata)
        │  paginated HTTP requests (50k rows/page, stable order by unique_key)
        ▼
data/raw/nyc311/month=YYYY-MM/page_NNNN.json     ← raw: data exactly as received
        │  DuckDB: read_json(union_by_name) → COPY TO parquet
        ▼
data/bronze/nyc311/nyc311_YYYY-MM.parquet        ← bronze: same data, columnar format
        │  dbt: typed dates, normalized text, data quality flag
        ▼
silver_service_requests                          ← silver: clean, one row per request
        │  dbt: star schema
        ▼
fct_service_requests, dim_agency, dim_borough    ← gold: ready for analysis
```

Design choices:

- **Idempotent loads**: re-running a month deletes and rebuilds it, so it never duplicates rows.
  Late-arriving records are picked up on re-runs.
- **Hive-style partitioning** (`month=YYYY-MM`), readable by DuckDB, Spark, Snowflake and Databricks.
- **Raw kept untouched**, so every transformation can be traced back to the source.
- **Parquet** for the bronze layer: one month goes from ~480 MB of JSON to ~35 MB.
- **Natural keys in the gold layer**: agency acronyms and borough names are short, stable and come
  from a single source, so surrogate keys would add cost without benefit (no SCD type 2 here).
- **Flag, don't drop**: bad records stay in the tables and are marked, so totals always match the source.
- **Portable SQL**: date math uses dbt's cross-database macros, so the same models run on DuckDB and Snowflake.

## Tech stack

| Tool | Role |
|---|---|
| Python 3.12 + [uv](https://docs.astral.sh/uv/) | Language and dependency management |
| requests | API ingestion |
| DuckDB | Local analytical engine, JSON → Parquet |
| dbt Core | Transformations, data tests, documentation and lineage |
| Snowflake | Cloud data warehouse, second target for the same dbt models |

## How to run

Requirements: [uv](https://docs.astral.sh/uv/) installed. No API key needed.

```bash
git clone https://github.com/frapha/nyc311-data-platform.git
cd nyc311-data-platform
uv sync
uv run python -m nyc311_data_platform.ingest --month 2026-11
```

Then build the silver and gold tables and run the data tests:

```bash
cd transform
uv run dbt build
```

One test is expected to warn (see the date issue below). The tables are in `data/nyc311.duckdb`.
Example, median time to close a heating complaint by borough:

```sql
SELECT b.borough, count(*) AS requests, round(median(f.resolution_hours), 1) AS median_hours
FROM gold.fct_service_requests f
JOIN gold.dim_borough b ON b.borough = f.borough
WHERE f.complaint_type = 'HEAT/HOT WATER'
GROUP BY ALL
ORDER BY requests DESC;
```

| borough | requests | median_hours |
|---|---|---|
| BRONX | 14,706 | 37.9 |
| BROOKLYN | 12,725 | 57.9 |
| MANHATTAN | 10,602 | 54.2 |
| QUEENS | 6,116 | 52.4 |
| STATEN ISLAND | 373 | 43.8 |

(November 2026, closed requests only for the median.)

To browse the documentation and the lineage graph: `uv run dbt docs generate`, then `uv run dbt docs serve`.

### Running on Snowflake (optional)

The same models and tests run on Snowflake without changes. Results match DuckDB.

1. Run the scripts in `snowflake/` in order (01 to 08). They create the warehouse, a credit limit,
   the database, one least-privilege role per environment, the bronze table, the key-pair logins,
   the dev database and the production service user.
2. Set your user in `transform/profiles.yml` and your account in the terminal:
   `export SNOWFLAKE_ACCOUNT=<organization>-<account>`
3. Build:

```bash
cd transform
uv run dbt build --target snowflake_dev    # test in nyc311_dev first
uv run dbt build --target snowflake_prod   # then update nyc311
```

`nyc311_dev` is a zero-copy clone of `nyc311`: full data, extra storage only for what changes.
Re-running `07_dev_database.sql` refreshes it from production.

Each environment has its own identity, so a wrong `--target` cannot mix them:

| Target | User | Role | Can write to |
|---|---|---|---|
| `snowflake_dev` | the developer | `nyc311_transformer_dev` | `nyc311_dev` only |
| `snowflake_prod` | `nyc311_dbt_prod` (service user, key-pair only) | `nyc311_transformer_prod` | `nyc311` only |

Access controls for the service user:

- **Key rotation without downtime** (`09_key_rotation.sql`): old and new keys overlap until the new
  one is tested, then the old one is removed.
- **Network policy** (`10_network_policy.sql`): the key only works from allowed IP addresses.
- **Audit** (`11_audit.sql`): login attempts, and which user read each table.

Loading the bronze table:

```bash
uv run python -m nyc311_data_platform.load_snowflake --month 2026-11
```

- **Separate load identity** (`16_load_user.sql`): `nyc311_load_prod` can only upload files and insert
  into bronze. It cannot read gold or delete anything, and dbt cannot write to bronze.
- **One folder per month** in the stage, and a row count check against the source file after each load.
- **Safe to re-run**: files already loaded are skipped.
- **Lineage columns** (`17_load_tracking.sql`): `_source_file` and `_loaded_at` on every row. A bronze
  table first loaded by hand with `05_load_bronze.sql` must be emptied before switching to this script.
- **Known limit**: if the city changes a month that is already loaded, the new version is not merged yet.

Cost controls:

- **One warehouse per environment** (`12_dev_warehouse.sql`): dev has its own monthly credit cap and a
  10-minute query timeout, so a bad query cannot slow down or outspend production.
- **Spend by warehouse and user** (`13_cost_monitoring.sql`), including idle time. It exposed an unused
  default warehouse that waited 5 minutes before suspending.
- **Tune before scaling**: a pair-matching query took 18 s on X-Small. A Medium warehouse was 1.8x
  faster but 2.2x more expensive. Replacing the self-join with a window function made it 16x faster
  and cheaper on X-Small, with the same result.

Recovery (`14_recovery.sql`, tested in dev):

- **Dropped table**: restored with `UNDROP`.
- **Rows deleted by mistake**: restored with Time Travel and checked with a full-table hash.
- **Retention by rebuild cost**: bronze is permanent with 7 days of Time Travel. Silver and gold are
  transient, because dbt rebuilds them in seconds.

`15_performance_options.sql` explains why clustering is not worth paying for at this size.

## Findings so far

- **Data quality issue**: the same complaint type arrives with different casing
  (`HEAT/HOT WATER` vs `Heat/Hot Water`), which undercounts it by ~13% in a naive `GROUP BY`.
  Standardized in the silver layer, not in raw/bronze.
- **Requests closed before they were opened**: 418 of 332,615 (0.13%). Most look like timestamp
  precision issues (closing time stored as midnight or without seconds). They are kept, flagged with
  `has_invalid_closed_at`, excluded from resolution time, and tracked by a warning test.
- **Missing fields are omitted, not null**: the API drops empty fields from the JSON, so pages
  can have different columns. Handled with `union_by_name` and a full-scan schema detection.

## Roadmap

- [x] Ingestion: API → raw JSON → bronze Parquet
- [x] dbt models (silver/gold) with data tests
- [x] Snowflake as the cloud warehouse
- [ ] Orchestration with Airflow
- [ ] CI with GitHub Actions
- [ ] Governance, AI layer (RAG, agents, MCP), lakehouse with Databricks and Terraform
