## Cost per run (from system.billing.usage, 28 Nov to 1 Dec)
| Run type | Runs | DBUs per run | Approx. cost (~$0.39/DBU, serverless jobs list price) |
|---|---|---|---|
| Daily dev run (new files only) | 18 | 0.2 to 1.0, typical 0.8 | about $0.30 |
| Full 45-day load (dev rebuild / prod first load) | 2 | 3.1 / 3.3 | about $1.25 |
| Prod bootstrap | 1 | 0.14 | about $0.05 |
| **All runs so far** | 22 | about 20 total | about $8 |

Free Edition: $0. A full load costs about 4x a daily run, which is why the pipeline is incremental.
**To cut cost:** make silver and gold incremental (each run still rebuilds them from all the data), use standard instead of performance-optimized serverless for non-urgent jobs, and refresh the materialized view only after the data changes.