# Runbook: data-quality gate failure

**Most likely failure:** the job `uber-eats-marketplace-lakehouse` fails at task `enforce_silver_dq`.

**Alert:** the job run turns red; the error says "Critical data quality rules failed: <rule names>". Downstream gold tasks are skipped, so dashboards keep yesterday's numbers.

**First 3 checks**
1. Read the error: which rules failed.
2. Look at the bad rows: `dq.dq_failed_records` for the latest `run_id` (or the view `dq.vw_failed_record_analysis`).
3. Find the source file: `_source_file` and `batch_date` on those rows in bronze.

**Fix**
- If the source sent bad data: ask the source team to correct and resend; remove the bad rows from bronze and silver (by event_id or source file).
- If a rule is wrong: change the rule in code, test, commit, push (CI deploys).

**Rerun safely**
- Rerun the job. Auto Loader's checkpoint skips files already loaded, silver MERGE and the SCD2 bookmark prevent duplicates, gold is rebuilt.
- Check: row counts per layer and `dq.dq_run_summary` status = passed.

**Who to tell:** the source team (bad data), the dashboard owners (numbers delayed until the rerun), and post the outcome in the team channel.

**Known limitations:** late-arriving snapshot dates are skipped by the SCD2 bookmark; resetting the bookmark without the table breaks history; NULL keys in snapshot tables have no DQ rule yet; silver and gold are full rebuilds (not incremental).