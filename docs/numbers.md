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

Snapshots double because each day's snapshot is a full copy. That's expected in raw bronze; silver keeps the latest per key, and SCD2 keeps only real changes.

Job runtime (lakehouse job, bronze real, other tasks placeholders): about 2 minutes on serverless.

## P3.3 Silver

_To fill._

## P3.4 Data quality

_To fill._

## P3.5 SCD2 dimensions

_To fill._

## P3.6 Gold facts and aggregates

_To fill._

## P3.7 Views

_To fill._

## P3.8 Optimization (runtime before and after)

_To fill._

## P6 Break and fix (rows quarantined)

_To fill._
