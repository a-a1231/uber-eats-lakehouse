---
name: data-quality-check
description: Use when asked to check data quality, validate a table, or run DQ checks on a Databricks table; writes read-only check SQL and reports pass/warn/fail.
---

# Data quality check

Read-only checks for one Databricks table (catalog.schema.table).

## Rules
- Only SELECT queries. Never INSERT, UPDATE, DELETE, MERGE, DROP, ALTER, CREATE or OPTIMIZE.
- Never invent column names. If unknown, ask the user to run `DESCRIBE TABLE <table>;` first.
- No `SELECT *`. Show counts, never raw PII.

## Inputs
1. Table name (required).
2. Key column(s) that must be unique.
3. Optional: timestamp column (freshness), amount columns (must not be negative), parent table + key (orphans).

## Checks (one UNION ALL query, columns check_name, result)
1. Row count.
2. Nulls in key columns.
3. Duplicate keys (GROUP BY keys HAVING COUNT(*) > 1).
4. Freshness: MAX(ts) and hours since.
5. Negative amounts.
6. Orphans: LEFT ANTI JOIN to the parent.

## Report
| Check | Result | Status | What it means |
- FAIL: 0 rows, any null key, any duplicate key, any negative amount, freshness > 72 h.
- WARN: freshness > 24 h, any orphans.
End with an overall PASS / WARN / FAIL and one read-only follow-up query (LIMIT 20) per WARN or FAIL.