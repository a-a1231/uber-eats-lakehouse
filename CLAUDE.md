# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
pip install -e ".[dev]"                      # pyspark 3.5.x, pytest, ruff (needs Java 17 for local Spark)
ruff check src data_generator tests          # lint (rules E4,E7,E9,F; line length 100)
pytest -q                                    # all tests (pythonpath=src, testpaths=tests)
pytest tests/test_silver_transforms.py::test_name -q   # single test
./scripts/run_local_checks.sh                # compileall (incl. notebooks) + pytest, no workspace needed

databricks bundle validate -t dev
databricks bundle deploy -t dev              # deploys code + job definitions only; does not run anything
databricks bundle run uber_eats_marketplace_bootstrap -t dev   # once: catalog, schemas, volumes, audit/dq tables
./scripts/generate_landing_data.sh && ./scripts/upload_landing_data_to_volume.sh
databricks bundle run uber_eats_marketplace_lakehouse -t dev   # the pipeline
```

## Architecture

Databricks Asset Bundle (`databricks.yml` + `resources/jobs.yml`) running serverless notebooks. No DLT/Lakeflow pipeline, by design (`docs/decisions.md`). Catalog is `ue_marketplace_lakehouse_<env>` with schemas `bronze`, `silver`, `gold`, `dq`, `audit`, `config`.

Pipeline job `uber_eats_marketplace_lakehouse` is a linear task chain, one notebook per task, each taking a `catalog` parameter:
`notebooks/01_bronze` (Auto Loader, 12 `bronze.<feed>_raw` tables) → `02_silver` (dedup + MERGE) → `03_dq` (gate) → `04_gold` (`01` SCD2 dims, then `02` facts) → `06_genie` (views, MV, PII mask). `05_optimization` is a separate, unscheduled maintenance job.

Logic split: notebooks are orchestration and SQL/MERGE glue; testable transformations live in `src/uber_eats_lakehouse/` (`silver_transforms`, `gold_transforms`, `scd2`, `data_quality`) and are imported by notebooks after adding `src` to `sys.path`. Only silver cleaning, `build_fact_order` and the native DQ functions have tests; the notebooks and `scd2.py` do not.

Behaviors that span files and are easy to get wrong:
- **Silver** merges on a per-table key (e.g. `orders` on `event_id`, not `order_id`), reading all of bronze each run.
- **DQ gate runs after silver is merged.** Critical failures raise and skip gold, but bad rows stay in silver and are only copied to `dq.dq_failed_records`. Rules are in `data_quality.py`; `native_quality.py` is a duplicate used only by tests, so keep the two in sync.
- **SCD2** (`scd2.py`, driven by `04_gold/01_build_dimensions_scd2.py`) applies snapshot dates one at a time, advancing `audit.pipeline_watermarks` after each. Never bulk-load snapshots, and never reset the watermark without resetting the dimension table. Late-arriving snapshot dates are skipped.
- **Gold facts** are `CREATE OR REPLACE TABLE` every run and join dimensions on `placed_at BETWEEN valid_from AND valid_to`. `fact_order` must stay one row per `order_id`; the notebook fails on duplicates. Table properties (UniForm etc.) are set only in the maintenance job, so a replace can drop them.
- Bronze infers schema; a new source column fails ingestion until you `ALTER TABLE ... ADD COLUMNS` (see `docs/incidents.md`, `docs/runbook.md`).

## Dev vs prod

Targets in `databricks.yml` differ only by catalog variable and workspace root path (`~/.bundle/.../dev|prod`); same workspace, compute and code. Notebook widgets and the upload script default to the dev catalog, so pass the catalog explicitly for prod.

## CI/CD

`.github/workflows/cicd.yml`: push to `dev` → dev target; push to `main` (or `prod`) → prod target; or manual dispatch. Runs ruff, compileall, pytest, `bundle validate`, then `bundle deploy` using `DATABRICKS_HOST`/`DATABRICKS_TOKEN` secrets. A merge to `main` deploys to prod with no approval gate, but never runs the pipeline.

## Rules

- Never deploy or run against the prod target (`-t prod`, or workflow dispatch with `prod`). Use dev only.
- Never commit to `main`. Work on `dev` and merge to `main` by PR.
- Never print or commit tokens, `.databricks/` or `break_tests/`.
- Run `pytest -q` and `ruff check src data_generator tests` before saying a task is done.
- SQL must use the `{catalog}` variable (the notebook `catalog` widget), never a hard-coded catalog name.

## Docs

`docs/design.md` (layers), `decisions.md`, `runbook.md` (DQ-gate failure handling), `incidents.md`, `numbers.md` (the author's measured timings/costs). `break_tests/` is untracked scratch.
