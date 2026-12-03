# Numbers

Counts recorded after each part. Compare across layers to catch lost or duplicated rows.

## P3.1 Generated data and landing (day 1, batch_date=2026-08-01)

Generator settings: 45 days from 2026-08-01, 1,200 orders per day, seed 20260819, defect rate 0.0. 54,000 orders in total. Only day 1 is uploaded to `bronze.landing_volume` so far.

| Feed | Type | Day 1 records |
|---|---|---|
| orders | event | 1,200 |
| order_events | event | 5,861 |
| order_items | event | 2,432 |
| payments (CSV) | event | 1,200 |
| refunds | event | 111 |
| ratings | event | 460 |
| support_tickets | event | 82 |
| courier_locations | event | 5,038 |
| customer_snapshots | snapshot | 850 |
| courier_snapshots | snapshot | 420 |
| menu_item_snapshots | snapshot | 180 |
| merchant_snapshots | snapshot | 60 |
| **Total** | | **17,894** |

What the numbers say:
- About 4.9 status events per order (5,861 / 1,200).
- About 2 dishes per order (2,432 / 1,200).
- One payment per order.
- About 9% of orders ask for a refund (111).
- About 38% leave a rating (460).
- About 4 GPS pings per order (5,038).

## P3.2 Bronze (after day 1 + day 2)

Auto Loader with a checkpoint per feed. Run 1 loaded day 1; run 2 loaded only day 2. Proof: `bronze.orders_raw` grouped by `batch_date` gives 2026-08-01 = 1,200 and 2026-08-02 = 1,200 (2,400 total, not 3,600). Every bronze count equals the sum of the day 1 and day 2 file counts, so nothing was lost or duplicated.

| Table | Day 1 | Day 2 | Bronze total |
|---|---|---|---|
| orders_raw | 1,200 | 1,200 | 2,400 |
| order_events_raw | 5,861 | 5,887 | 11,748 |
| order_items_raw | 2,432 | 2,356 | 4,788 |
| payments_raw | 1,200 | 1,200 | 2,400 |
| refunds_raw | 111 | 89 | 200 |
| ratings_raw | 460 | 445 | 905 |
| support_tickets_raw | 82 | 51 | 133 |
| courier_locations_raw | 5,038 | 5,132 | 10,170 |
| customer_snapshots_raw | 850 | 850 | 1,700 |
| courier_snapshots_raw | 420 | 420 | 840 |
| menu_item_snapshots_raw | 180 | 180 | 360 |
| merchant_snapshots_raw | 60 | 60 | 120 |
| **Total** | **17,894** | **17,870** | **35,764** |

Snapshots double because each day's snapshot is a full copy. That's expected in raw bronze; silver keeps one row per key per day, and SCD2 keeps only real changes.

Job runtime (lakehouse job, bronze real, other tasks placeholders): about 2 minutes on serverless.

## P3.3 Silver (after day 1 + day 2)

Clean, typed, deduplicated, written with Delta MERGE (update if the key exists, insert if new).

| Silver table | Key | Rows | Bronze rows |
|---|---|---|---|
| orders | event_id | 2,400 | 2,400 |
| order_status_events | event_id | 11,748 | 11,748 |
| order_items | order_id + line_number | 4,788 | 4,788 |
| payments | payment_id | 2,400 | 2,400 |
| refunds | refund_id | 200 | 200 |
| ratings | rating_id | 905 | 905 |
| support_tickets | ticket_id | 133 | 133 |
| courier_locations | courier_id + order_id + event_ts | 10,170 | 10,170 |
| customer_changes | customer_id + effective_from_ts | 1,700 | 1,700 |
| courier_changes | courier_id + effective_from_ts | 840 | 840 |
| menu_item_changes | menu_item_id + effective_from_ts | 360 | 360 |
| merchant_changes | merchant_id + effective_from_ts | 120 | 120 |

- Silver = bronze in every table: the generated data (defect rate 0) has no duplicates.
- First MERGE into `silver.orders` (Delta history version 1): 2,400 source rows, 2,400 inserted, 0 updated.
- Idempotency proof: re-ran the job with no new data, and `silver.orders` stayed at 2,400 (the MERGE updated the existing rows instead of adding new ones).
- Job runtime with bronze + silver real: about 2–3 minutes on serverless.

## P3.4 Data quality (silver, days 1–2)

DQ notebook run (`dq_scope = silver`): 9 rules, 8 critical + 1 warning.

| Rule | Severity | Failed rows | Status |
|---|---|---|---|
| orders_required_keys | critical | 0 | passed |
| orders_unique_event_id | critical | 0 | passed |
| orders_valid_time_sequence | critical | 0 | passed |
| payments_required_keys | critical | 0 | passed |
| payments_non_negative_amount | critical | 0 | passed |
| payments_valid_currency | critical | 0 | passed |
| order_items_positive_quantity | critical | 0 | passed |
| orders_known_merchant | critical | 0 | passed |
| orders_late_delivery_warning | warning | 993 | failed (warning only) |

- Run summary: 9 rules, 1 failed, 0 critical failed, status **passed**, so the job continued to gold.
- Quarantine (`dq.dq_failed_records`): 993 rows, all late-delivery warnings (993 of 2,400 orders, 41%, delivered more than 10 minutes after the estimate).
- Manual health check on `silver.payments`: 2,400 rows, 0 null keys, 0 duplicates, 0 negative amounts, 0 orphan payments. Freshness: 140 hours since the last load (expected, no new days loaded since 22 Nov).

## P3.5 SCD2 dimensions (45 days, 2026-08-01 to 2026-09-14)

Source: `silver.customer_changes` = 38,250 snapshot rows (850 customers per day x 45 days), 9,813 distinct customers.

**First version (all snapshot dates in one MERGE):**

| Check | Result |
|---|---|
| dim_customer rows | 38,250 |
| current rows | 38,250 (every row current) |
| customers with more than 1 current row | 9,070 |
| c_0009511 | 7 rows, all current |

**Fixed version (one snapshot date at a time, watermark in `audit.pipeline_watermarks`):**

| Dimension | Rows (versions) | Current rows |
|---|---|---|
| dim_customer | 10,766 | 9,813 |
| dim_merchant | 124 | 60 |
| dim_courier | 2,711 | 2,500 |
| dim_menu_item | 282 | 180 |

- Customers with more than 1 current row: 0
- c_0009511: 3 versions (blue Aug 1 to Sep 9, gold Sep 10 to Sep 12, blue from Sep 13, current)
- Real customer changes captured: 10,766 - 9,813 = 953
- Watermark for all 4 dimensions: 2026-09-14

**Data-quality-check skill on gold.dim_customer: PASS**
- 10,766 rows; 0 null / 0 duplicate customer_sk; 0 orphans vs silver.customer_changes
- 9,813 current rows: exactly 1 per customer, all with valid_to = 9999-12-31; 953 closed versions
- 0 rows with valid_from after valid_to; overlapping versions: <result>
- updated_at = last SCD2 run (2026-11-28 22:24), not the change date; use max(valid_from) for that

0 (PASS); all 953 version changes close exactly 1 microsecond before the next starts (facts join with BETWEEN)

## P3.6 Gold facts and aggregates

| Check | Result |
|---|---|
| fact_order rows | 54,000 (= silver orders) |
| orders with no customer version (customer_sk NULL) | 12,584 (23%), placed before the customer's first snapshot |
| orders with no merchant version | 0 |
| orders with no courier version | 5,893 (11%) |
| delivered within SLA | 25,339 (47%) |

Job run: all 6 tasks succeeded in about 4 minutes (SCD2 had 0 new dates).

**Data-quality-check skill on gold.fact_order: PASS**
- 54,000 rows; 0 null / 0 duplicate order_id; 0 negative amounts (6 columns); 0 orphans vs silver.orders
- Latest placed_at 2026-09-14 20:59:55 (freshness informational: generated data, loaded by hand)
- Amounts add up (total = subtotal - discount + fees + tax): PASS, 0 rows with a NULL amount, 0 totals off by more than 0.01, largest difference 0.00

**Data-quality-check skill on gold.fact_payment: PASS**
- 54,000 rows; 0 null / 0 duplicate payment_id; 0 orphans vs silver.payments and vs fact_order
- 0 negative amounts (6 columns); every total = subtotal - discount + fees + tax (largest difference 0.00)
- Exactly 1 payment per order (0 orders with none, 0 with more than one); all 6 amounts match the order (0 mismatches)
- Latest authorized_at 2026-09-14 21:00:45 (informational)

## P3.7 Views

- 5 views published: 3 in gold (executive summary, delivery SLA, merchant profitability), 2 in dq (failed records, rule trends)
- vw_marketplace_executive_summary: 225 rows (45 days x 5 cities), sum(orders) = 54,000
- Genie space on the 3 gold views
- Q1 "Total orders and gross bookings by city": matched fact_order exactly (nyc 10,877, aus 10,830, sea 10,802, sfo 10,760, chi 10,731; chi highest bookings $855.6K)
- Q3 "Which city has the lowest on-time delivery rate overall?": Genie = chi 42.7%, my check on fact_order = 0.4268 (matched). Best: aus 51.0%.

## P3.8 Optimization (runtime before and after)

Maintenance job `uber_eats_marketplace_gold_maintenance`: CLUSTER BY + OPTIMIZE on 4 gold tables.

| fact_order | Before | After |
|---|---|---|
| numFiles | 1 | 1 |
| sizeInBytes | 2,564,696 | 2,564,696 |
| clusteringColumns | [] | order_date, city_id, merchant_id |
| Query (chi, 2026-09-01) | 2.872 s | 0.286 s (mostly warm cache; table was already 1 file) |
| Result | 252 orders, $20,786.83 | same |

Note: fact_order is rebuilt with CREATE OR REPLACE every pipeline run, so the clustering rule should live in the CREATE statement (checked in P6.1).

## P4.1 Column masking (gold.dim_customer)

- Rule: SQL function gold.mask_pii shows real values only to the pii_reader group, else ***MASKED***
- Applied with ALTER TABLE ... ALTER COLUMN email_hash / phone_hash SET MASK (in the views notebook, uses {catalog} for dev and prod)
- Test outside pii_reader: email_hash and phone_hash = ***MASKED*** on the table itself (first_name unchanged)
- Test inside pii_reader: real sha256_ values shown
- Free Edition: pii_reader is a workspace group, so the rule checks is_account_group_member OR is_member
- Also: gold.vw_customer_safe view leaves out first_name, last_name, email_hash, phone_hash

## P4.2 Materialized view

- gold.mv_daily_revenue_by_city: orders and revenue per day per city, SCHEDULE EVERY 1 DAY, also rebuilt at the end of every pipeline run
- Check: 225 rows (45 days x 5 cities), 54,000 orders (matches fact_order)
- Query time, result cache off: plain view 0.903 s cold / 0.059 s warm vs materialized view 0.175 s cold / 0.044 s warm (about 5x faster cold; small at 54K rows, grows with volume)

## P5 Tests and CI/CD

- Unit tests: 7 passing locally (pytest, about 9 s) and in GitHub Actions
- CI/CD (GitHub Actions): push to dev = lint, compile, 7 tests, bundle validate, then deploy to dev (about 2 min)
- Pull request #1 dev -> main (24 commits, 35 files), merged; push to main = same checks, then deploy to prod
- Prod: bootstrap job created ue_marketplace_lakehouse_prod; 45 days uploaded; prod pipeline run 27 min 26 s, all 6 tasks green
- Prod matches dev: fact_order 54,000; dim_customer 10,766 rows, 9,813 current, 0 customers with more than 1 current; materialized view 225 rows

## P6 Break and fix (rows quarantined)

All tests in dev only.

| Case | What failed | How found | Fix |
|---|---|---|---|
| 1. Bad data (null key, delivered before placed, unknown merchant) | DQ gate stopped the job on 3 critical rules; gold untouched | Error names the rules; dq_failed_records shows the rows | Deleted the 3 rows from bronze and silver, reran green |
| 2. Same load twice (Sep 14 orders resent) | Nothing: bronze 54,000 -> 55,200, silver and gold stayed 54,000 | Row counts per layer before/after | None needed: silver MERGE is idempotent |
| 3. Changed source column (new tip_amount) | Bronze ingest: UNKNOWN_FIELD_EXCEPTION, then DELTA_METADATA_MISMATCH | Error names the new field and type | ALTER TABLE bronze.orders_raw ADD COLUMNS (tip_amount DOUBLE), reran green |
| 4. Removed permission (expired deploy token) | Written up, not run | CI fails at bundle validate with an auth error | New token, gh secret set, revoke old, rerun |

- Rows quarantined in case 1: 3 (1 per critical rule)
- Extra finding: pipeline reruns wiped liquid clustering on 4 gold tables (CREATE OR REPLACE makes a new table). Fixed by declaring CLUSTER BY in the CREATE statements.


## P7.3 Job runtime and cost (system.lakeflow.job_run_timeline + system.billing.usage)

| Run type | Minutes | DBUs | Approx. cost |
|---|---|---|---|
| Daily dev run (full pipeline, ~10 tasks) | 3 to 4.5 | ~0.8 | ~$0.30 |
| Full 45-day load (dev / prod) | 26.2 / 27.4 | 3.1 / 3.3 | ~$1.25 |
| Gold maintenance (CLUSTER BY + OPTIMIZE) | 1.2 | 0.25 | ~$0.10 |

- 26 runs since 18 Nov: 22 succeeded and 4 failed (break tests where the DQ gate stopped the run on purpose, plus one SQL syntax error, since fixed).
- **Before vs after OPTIMIZE:** daily runs took ~4.3 min before and 3.0 to 4.3 min after, so no real change. The data is small (fact_order is 2.5 MB in 1 file), so runtime is mostly compute start-up and task overhead. Clustering matters on large tables with many files.
- A full load is about 7x slower than a daily run, mostly because SCD2 applies 45 snapshot dates one at a time. This is why the pipeline loads incrementally.