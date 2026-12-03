# Decision record

## 1. Auto Loader (incremental files) vs plain batch reads
- **Chose:** Auto Loader with `availableNow` and a checkpoint.
- **Not chosen:** `spark.read` on the whole landing folder every run.
- **Why:** reads only new files, survives reruns (no duplicates), handles new columns (schema evolution, `_rescued_data`).
- **Would change if:** files arrive continuously and need seconds of latency (switch to a streaming trigger), or the source is a database (use CDC instead of files).

## 2. SCD2 with Delta MERGE vs a declarative pipeline (Lakeflow `APPLY CHANGES`)
- **Chose:** my own MERGE, applied one snapshot date at a time with a watermark.
- **Not chosen:** Lakeflow Declarative Pipelines' built-in SCD2.
- **Why:** full control and visibility of the logic; it showed me the real bug (loading all dates at once marked every row as current) and how to fix it.
- **Would change if:** the team standardises on declarative pipelines, or backfills get slow.

## 3. Databricks vs AWS Glue
- **Chose:** Databricks (Unity Catalog, Delta, Auto Loader, Asset Bundles, Genie).
- **Not chosen:** AWS Glue + Athena + Iceberg.
- **Why:** one platform for ingestion, governance (masking, lineage), SQL, AI/BI and CI/CD bundles.
- **Would change if:** the company is all-in on AWS-native services or wants the lowest cost for simple batch jobs.

## Open decisions
- **Orders placed before a customer's first snapshot (no matching customer version):** either backdate each customer's first version, or point those orders to an "unknown customer" row. Leaning to backdate, with a flag column.
- **Full rebuilds:** silver re-reads all of bronze, and gold is rebuilt every run. At scale, make them incremental with Change Data Feed.

## Cost per run (from system.billing.usage, 28 Nov to 1 Dec)
| Run type | Runs | DBUs per run | Approx. cost (~$0.39/DBU, serverless jobs list price) |
|---|---|---|---|
| Daily dev run (new files only) | 18 | 0.2 to 1.0, typical 0.8 | about $0.30 |
| Full 45-day load (dev rebuild / prod first load) | 2 | 3.1 / 3.3 | about $1.25 |
| Prod bootstrap | 1 | 0.14 | about $0.05 |
| **All runs so far** | 22 | about 20 total | about $8 |

Free Edition: $0. A full load costs about 4x a daily run, which is why the pipeline is incremental.
**To cut cost:** make silver and gold incremental (each run still rebuilds them from all the data), use standard instead of performance-optimized serverless for non-urgent jobs, and refresh the materialized view only after the data changes.