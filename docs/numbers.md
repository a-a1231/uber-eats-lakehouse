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

## P3.2 Bronze

_To fill._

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
