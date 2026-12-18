# NYC 311 Data Platform

An end-to-end data platform built on public data: the
[NYC 311 Service Requests](https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2010-to-Present/erm2-nwe9)
dataset (~330k requests per month), from raw ingestion to analytics.

The project grows week by week. Current status: **ingestion layer (raw → bronze) done.**

## Architecture

```
NYC Open Data API (Socrata)
        │  paginated HTTP requests (50k rows/page, stable order by unique_key)
        ▼
data/raw/nyc311/month=YYYY-MM/page_NNNN.json     ← raw: data exactly as received
        │  DuckDB: read_json(union_by_name) → COPY TO parquet
        ▼
data/bronze/nyc311/nyc311_YYYY-MM.parquet        ← bronze: same data, columnar format
```

Design choices:

- **Idempotent loads**: re-running a month deletes and rebuilds it, so it never duplicates rows.
  Late-arriving records are picked up on re-runs.
- **Hive-style partitioning** (`month=YYYY-MM`), readable by DuckDB, Spark, Snowflake and Databricks.
- **Raw kept untouched**, so every transformation can be traced back to the source.
- **Parquet** for the bronze layer: one month goes from ~480 MB of JSON to ~35 MB.

## Tech stack

| Tool | Role |
|---|---|
| Python 3.12 + [uv](https://docs.astral.sh/uv/) | Language and dependency management |
| requests | API ingestion |
| DuckDB | Local analytical engine, JSON → Parquet |
| dbt (next) | Transformations and data tests |

## How to run

Requirements: [uv](https://docs.astral.sh/uv/) installed. No API key needed.

```bash
git clone https://github.com/frapha/nyc311-data-platform.git
cd nyc311-data-platform
uv sync
uv run python -m nyc311_data_platform.ingest --month 2026-11
```

Then query the result with DuckDB:

```sql
SELECT borough, count(*) AS requests
FROM 'data/bronze/nyc311/nyc311_2026-11.parquet'
GROUP BY borough
ORDER BY requests DESC;
```

## Findings so far

- **Data quality issue**: the same complaint type arrives with different casing
  (`HEAT/HOT WATER` vs `Heat/Hot Water`), which undercounts it by ~13% in a naive `GROUP BY`.
  This will be standardized in the silver layer (dbt), not in raw/bronze.
- **Missing fields are omitted, not null**: the API drops empty fields from the JSON, so pages
  can have different columns. Handled with `union_by_name` and a full-scan schema detection.

## Roadmap

- [x] Ingestion: API → raw JSON → bronze Parquet
- [ ] dbt models (silver/gold) with data tests
- [ ] Snowflake as the cloud warehouse
- [ ] Orchestration with Airflow
- [ ] CI with GitHub Actions
- [ ] Governance, AI layer (RAG, agents, MCP), lakehouse with Databricks and Terraform
