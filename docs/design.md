# Uber Eats Marketplace Lakehouse: One-Page Design

## 1. Problem
Uber Eats ops and finance need one trusted place to answer daily questions: revenue by city and restaurant, delivery times, cancellations and refunds, courier activity, and repeat customers. Today the data arrives as separate daily files from many systems. Nothing is joined, history is lost when a customer or restaurant changes, and bad records slip into reports.

**Goal:** a daily, incremental pipeline that turns raw files into a clean, history-aware star schema, with quality checks, PII protection and plain-English questions through Genie.

## 2. Sources (12 daily feeds, one folder per feed, partitioned by `batch_date=`)
- **Snapshots (state, for dimensions):** `customer_snapshots`, `merchant_snapshots`, `courier_snapshots`, `menu_item_snapshots` (JSON)
- **Events (what happened, for facts):** `orders`, `order_events`, `order_items`, `refunds`, `ratings`, `courier_locations`, `support_tickets` (JSON), `payments` (CSV)

## 3. Layers (Unity Catalog: `ue_marketplace_lakehouse_<env>`)
| Layer | What | Tables |
|---|---|---|
| Landing | Raw files exactly as received | volume `bronze.landing_volume/<feed>/batch_date=…` |
| Bronze | Files → tables, as-is, plus `_ingest_ts` and `_rescued_data` | `bronze.<feed>_raw` (12) |
| Silver | Typed, cleaned, deduplicated, latest state per key | `silver.<feed>` |
| DQ | Rule results and quarantined rows | `dq.dq_run_summary`, `dq.dq_rule_results`, `dq.dq_failed_records` |
| Gold | Star schema | SCD2 `dim_customer`, `dim_merchant`, `dim_courier`, `dim_menu_item`; `fact_order` (1 row per order) + 6 supporting facts; `agg_merchant_daily_performance`, `agg_city_hourly_marketplace_health` |
| Serving | Saved queries, no data copied, no PII | Genie views, DQ views |

## 4. Incremental and idempotent loads
- **Bronze:** Auto Loader (`cloudFiles`, `trigger(availableNow=True)`) reads only files it has not seen. The checkpoint in `checkpoint_volume` records processed files. Schema evolution adds new columns; unexpected values land in `_rescued_data`.
- **Silver:** Delta `MERGE` on the business key, keeping the latest record per key (`ROW_NUMBER`), with null-safe matching (`<=>`). Re-running the same batch updates the same rows and creates no duplicates.
- **Gold SCD2:** `MERGE` with a `hash_diff` of tracked columns. A change closes the old row (`valid_to`, `is_current = false`) and inserts a new version. A watermark in `audit.pipeline_watermarks` plus the per-date fix (`apply_scd2`) keeps history correct when several days load at once.
- **Idempotent = safe to re-run:** checkpoints + MERGE + watermarks mean a retry never double-counts.

## 5. Quality checks
- Rules run on silver before gold, for example: required keys (orders, payments), unique `event_id`, valid time sequence, non-negative amounts, valid currency, positive quantities, known merchant (all **critical**), and late delivery (**warning**).
- Failing rows are copied to `dq.dq_failed_records` (quarantine) with rule, run ID and the raw record.
- **Gate:** any critical failure stops the job before gold builds, so a bad batch never reaches reports. Warnings are logged only.

## 6. Deployment
- **Databricks Asset Bundle** (`databricks.yml`, `resources/jobs.yml`): 3 jobs. Bootstrap (catalog, schemas, volumes); lakehouse (bronze → silver → DQ → dimensions → facts → Genie views, chained with `depends_on`); gold maintenance (clustering, OPTIMIZE, VACUUM).
- **Targets:** `dev` (development mode, user-prefixed jobs, `_dev` catalog) and `prod` (`_prod` catalog). The same code is deployed with different settings.
- **Git flow:** work on `dev` → GitHub Actions runs unit tests → merge to `main` → Actions deploys with `-t prod`. Tokens are kept in GitHub secrets.

## 7. Rough cost
- **Here:** $0 (Databricks Free Edition, serverless).
- **At company scale, the drivers:**
  - Serverless compute minutes per daily run: small, because loads are incremental.
  - Cloud storage: about $20 per TB per month, with raw files kept 30–90 days under a lifecycle policy.
  - OPTIMIZE and clustering jobs: a small cost that reduces query cost.
- **Main levers:** incremental loads instead of full reloads, aggregates for heavy reports, and auto-stopping compute.
