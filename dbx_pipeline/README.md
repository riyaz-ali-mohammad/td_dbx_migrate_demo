# dbx_pipeline: completed Teradata to Databricks migration (AML batch)

Runnable completion of the Genie Migrate output in `../migrated_to_dbx_scripts` (left untouched). Source of truth is `../legacy_scripts`.

## Layout

| Path | Content |
|---|---|
| `databricks.yml`, `resources/aml_daily_batch.job.yml` | Bundle with one Lakeflow Job: 8 DDL tasks, 4 loaders, 17 transformation steps in the legacy run order |
| `src/ddl/` | Schemas, 132 tables, 5 `VX_AML` views (idempotent) |
| `src/01_bronze/` | 4 loaders (former MultiLoad) |
| `src/02_silver/`, `src/03_gold/` | 17 SQL scripting notebooks (former BTEQ) |
| `tests/` | Seed loader, SQL runner and reconciliation against `../td_banking_data/expected` |

## Run

```bash
export DATABRICKS_HOST=https://<workspace>  DATABRICKS_TOKEN=<pat>
databricks bundle validate --strict -t dev
databricks bundle deploy -t dev
databricks bundle run aml_daily_batch -t dev
```

Job parameters: `catalog`, `landing_path` (volume folder with the 4 landing files). Each task is a SQL notebook on a serverless SQL warehouse (`warehouse_id` variable).

Test set-up: upload `td_banking_data/landing` and `td_banking_data/seed` to a volume, run `src/ddl/*`, then `tests/load_seed.sql` (`catalog`, `seed_path`) with `tests/run_sql.py`, run the job, then `python tests/reconcile_expected.py`.

## What was changed against the Genie Migrate output

| Area | Genie output | Here |
|---|---|---|
| Names | 5 different forms, incl. literal `<DB_ENV>` | `USE CATALOG IDENTIFIER(:catalog)` + `SCHEMA.TABLE`; one schema per Teradata database |
| Views | Unqualified, same name as base table | `VX_AML.*` in their own schema; `USER` becomes `session_user()` |
| Strings | Mixed `COLLATE` clauses | Schema and temp-table default collation `UTF8_LCASE_RTRIM` (Teradata `NOT CASESPECIFIC`, trailing blanks ignored) |
| Loaders | `COPY INTO` temp table, CSV, relative path | `read_files(format => 'text')` from a volume, positional `substring`, HD/TR split, `ERRLIMIT` as `SIGNAL` |
| `.quit n` checks | 12 of 14 dropped | All restored as `IF ... SIGNAL SQLSTATE '45000'`; the message carries the BTEQ quit code |
| `.GOTO` | Flattened | `SKIP_PTAC`, `SKIP_ALIAS`, `AUTO_CLOSE` are `IF` blocks. `NO_CHG_*` (kycref.40) and `LBL_EMPTY_LOAD` (dailytxn.03) only skipped statistics, so no branch is needed |
| `BT`/`ET` | 2 of 5 not atomic | 5 `BEGIN ATOMIC ... END` blocks; `PARTY`, `ACCT`, `SANC_ENTITY`, `SANC_NAME`, `SANC_NAME_TOKEN` carry `delta.feature.catalogManaged` |
| Delta limits | Not handled | Multi-column `IN` in `DELETE` rewritten as `EXISTS`; `ANALYZE` on temp tables removed |
| Orchestration | None | One job, fail-fast dependencies |

## Verification on the synthetic data (business date 2026-11-25)

All 29 job tasks succeed. Against `td_banking_data/expected`:

| Check | Result |
|---|---|
| File control totals (3 files) | Match, `RECON_STATUS_CD = 'OK'` |
| Duplicates (2 FD, 3 PD) | Match |
| REFSYS rejects (2) | Match |
| KYC DQ plants (101, 102, 104, 106, 109) | Match |
| Alerts (rule, account, party, status) | 24 of 25 match; S17 suppressed with reason `DUPL` |
| Screening hits (transaction, role, group, type) | 7 of 8 match |

Differences that come from the legacy SQL itself (the expected files are an independent Python re-implementation; the legacy SQL is the source of truth):

- **S15 country hit missing** (1 alert, 1 hit): `dailytxn.05` only writes counterparties that have an IBAN or sort code + account number to `DLYTXN_CPTY`; payment `PAY1261125000000019` has neither, so the `CTRY` check in `dailytxn.08` never sees it. Teradata would behave the same. Needs a business decision.
- `HIT_GBP_AMT` / `HIT_CNT` for `TM_RPM01`, `TM_DRM01`, `TM_SAN01`: legacy formulas (for example `SUM (t.GBP_AMT)`, transaction counts) differ from the expected file.
- `MATCH_SCORE`: legacy caps TOKEN at 99 and gives 95 for an 8-character BIC match; `SCREENED_NM` of a BIC hit is the BIC.

## Teradata behaviour that is not reproduced

- Primary keys are informational; SET-table and unique-index enforcement is not enforced by Delta. The scripts keep the legacy de-duplication logic, reruns of the loaders use `INSERT OVERWRITE`.
- `COLLECT STATISTICS` on volatile tables is dropped; on base tables it is `ANALYZE TABLE`.
- `LOCKING ... FOR ACCESS` is dropped (snapshot isolation).
- `VX_AML` views filter on `session_user()`; `DB_REFERENCE.VIEW_ACCESS_CTRL.USER_NM` must hold Databricks user names.
- 8 `TODO: manual review` comments remain; all concern fixed-width `CHAR` padding or `VARCHAR` overflow seen by downstream consumers.

Abort gate check: a REFSYS file with only header and trailer makes `kycref.35` fail with `USER_RAISED_EXCEPTION ... (BTEQ .quit 8): AML_REFSYS_RAW is empty`. The other gates use the same pattern but were not each triggered with bad data.
