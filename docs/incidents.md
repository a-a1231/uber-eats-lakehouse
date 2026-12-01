# Incident write-ups

## 1. New source column broke bronze ingestion (caused in a break-and-fix test)

**What happened:** orders for 2026-09-16 arrived with a new field, tip_amount. The bronze Auto Loader task failed with UNKNOWN_FIELD_EXCEPTION, then DELTA_METADATA_MISMATCH ("use ALTER TABLE").
**Impact:** the whole job stopped at bronze; silver and gold were not refreshed (dashboards showed the previous day). No bad data reached gold.
**How found:** the failed task's error named the new field and its type (tip_amount DOUBLE).
**Fix:** ALTER TABLE bronze.orders_raw ADD COLUMNS (tip_amount DOUBLE), then reran the job: all tasks green. Silver ignored the new column because it selects named columns.
**Prevention:** an alert on schema drift (_rescued_data or new fields), and a data contract with the source team so schema changes are announced first.

## 2. SCD2 dimensions marked every snapshot row as current (real bug)

**What happened:** loading all 45 snapshot dates in one MERGE inserted every row as current: 38,250 rows, 9,070 customers with more than one current row.
**How found:** checking one customer's history and counting customers with more than one current row.
**Fix:** apply SCD2 one snapshot date at a time with a bookmark (watermark): 10,766 versions, exactly 1 current per customer.
**Prevention:** SCD2 checks in data quality (one current row per key, no overlapping dates) and a unit test for the SCD2 logic.

## 3. Real schema change on day 12 (app_version, order_surface)

**What happened / fix:** the same failure as incident 1, on real data. Fixed with ALTER TABLE ... ADD COLUMNS and a rerun.