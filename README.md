# Uber Eats Marketplace Lakehouse (Databricks)

I built this to learn how a real data team takes messy daily files and turns them into numbers the business can trust. Every day, 12 raw feeds (orders, payments, deliveries, customers, restaurants...) land as files. The pipeline picks up only the new ones, cleans them, blocks bad data before it reaches reports, keeps the full history of customers and restaurants, and builds a star schema that ops and finance can query, or just ask in plain English through Genie. It deploys to dev and prod with GitHub Actions.


## Architecture
```mermaid
flowchart LR
  A[Landing files<br/>12 daily feeds] --> B[Bronze<br/>Auto Loader]
  B --> C[Silver<br/>MERGE, dedup]
  C --> D{DQ gate}
  D -- critical fail --> Q[Quarantine<br/>dq.dq_failed_records]
  D -- pass --> E[Gold<br/>SCD2 dims + facts]
  E --> F[Views, MV, Genie<br/>PII masked]
```

## Highlights
- **Incremental and safe to rerun:** Auto Loader checkpoints, Delta MERGE and an SCD2 watermark mean a retry never double-counts.
- **SCD2 history:** 4 dimensions (customer, merchant, courier, menu item) with point-in-time joins from facts. I found and fixed a bulk-load bug by applying snapshots one date at a time.
- **Data-quality gate:** critical rules stop the job before gold; failing rows are quarantined.
- **Governance:** column masking on PII (`is_account_group_member`), a PII-free view for analysts, Unity Catalog.
- **Performance:** liquid clustering declared in the CREATE statements, OPTIMIZE maintenance job (VACUUM run manually), a materialized view for daily revenue by city.
- **CI/CD:** GitHub Actions runs ruff + unit tests + `bundle validate`, then deploys with Databricks Asset Bundles (`dev` branch → dev, `main` → prod).

## Numbers
| | |
|---|---|
| Daily run | 3 to 5 min, ~0.8 DBU (~$0.30) |
| Full 45-day load | ~27 min, ~3.3 DBU (~$1.25) |
| Tests | 10 unit tests (pytest, local Spark) |

Details: [numbers](docs/numbers.md) · [design](docs/design.md) · [decisions](docs/decisions.md) · [runbook](docs/runbook.md) · [incidents](docs/incidents.md)

## Repo layout
```
notebooks/   00_setup → 01_bronze → 02_silver → 03_dq → 04_gold → 05_optimization → 06_genie
src/         reusable logic (SCD2, silver/gold transforms, data quality), unit-tested
tests/       pytest tests
resources/   job definitions (bootstrap, lakehouse, gold maintenance)
scripts/     generate test data, upload to the landing volume, local checks
.github/     CI/CD workflow
```

## Run it
```bash
# 1. Install and log in
python -m venv .venv && source .venv/bin/activate && pip install -e ".[dev]"
databricks auth login --host <your-workspace-url>

# 2. Deploy and create catalog, schemas, volumes
databricks bundle deploy -t dev
databricks bundle run uber_eats_marketplace_bootstrap -t dev

# 3. Generate and upload data, then run the pipeline
./scripts/generate_landing_data.sh
./scripts/upload_landing_data_to_volume.sh
databricks bundle run uber_eats_marketplace_lakehouse -t dev

# 4. Tests
pytest -q
```

## What I'd do next
- Make silver and gold incremental with Change Data Feed instead of full rebuilds.
- Decide how to handle orders placed before a customer's first snapshot (23% of orders).


## How AI was used
I used Claude as a tutor while building this: it explained concepts and gave me steps, and I ran, checked and debugged everything myself. For the last feature I used Claude Code as a coding agent, with guardrails in the repo:
- **`CLAUDE.md`**: the rules for the agent (dev only, never commit to main, no secrets, tests and ruff must pass, no hard-coded catalog).
- **`.claude/agents/reviewer.md`**: a read-only reviewer sub-agent that checks every change and reports HIGH / MEDIUM / LOW findings.
- **`.claude/hooks/`**: scripts that block any prod-target command or commit to main, and run the tests before the agent can say it's done.
- **`.claude/skills/data-quality-check`**: a read-only data-quality checklist.

**Flow for `agg_city_cuisine_daily_revenue`:** plan mode → I approved the plan (including the decision to count only delivered orders) → the agent wrote the code and 3 unit tests → the reviewer found no blocking issues → I committed, deployed to dev, ran the pipeline and checked the table myself.