# dbx_pipeline: completed Teradata to Databricks migration (AML batch)

Runnable completion of the Genie Migrate output in `../migrated_to_dbx_scripts` (left untouched). Source of truth is `../legacy_scripts`.

## Layout

| Path | Content |
|---|---|
| `databricks.yml`, `resources/aml_daily_batch.job.yml` | Bundle with one Lakeflow Job: 8 DDL tasks, 4 loaders, 17 transformation steps in the legacy run order |
| `src/ddl/` | Schemas, 131 tables, 5 `VX_AML` views (idempotent) |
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
| Views | Unqualified, same name as base table | `VX_AML.*` in their own schema |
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
| Daily DQ plants (unknown account, currency, FX rate, country, transaction type, MCC, closed sort code; status change, reversal, back-dated) | Match |
| Alerts (rule, account, party, status) | 24 of 24 match, including amount and count; S17 suppressed with reason `DUPL` |
| Screening hits (transaction, role, screened value, group, regime, type, score) | 7 of 7 match |

The expected files originally differed on 10 alert rows and 4 hit rows because the data generator used other output formulas than the legacy SQL. The generator (`td_banking_data/datagen/generate_aml_data.py`) now follows the legacy SQL and the expected files were regenerated with `--expected-only` (landing and seed data unchanged). History: [tests/expected_differences.md](tests/expected_differences.md).

One legacy behaviour worth a business decision: `dailytxn.05` only writes counterparties that have an IBAN or sort code + account number to `DLYTXN_CPTY`. Payment `PAY1261125000000019` (S15, North Korea) has neither, so the `CTRY` check in `dailytxn.08` never sees it and no hit or alert is raised. Teradata would behave the same.

## Teradata behaviour that is not reproduced

- Primary keys are informational; SET-table and unique-index enforcement is not enforced by Delta. The scripts keep the legacy de-duplication logic, reruns of the loaders use `INSERT OVERWRITE`.
- `COLLECT STATISTICS` on volatile tables is dropped; on base tables it is `ANALYZE TABLE`.
- `LOCKING ... FOR ACCESS` is dropped (snapshot isolation).
- The `USER`-based row filters and PII masks of the `VX_AML` views, and `DB_REFERENCE.VIEW_ACCESS_CTRL`, were removed from the legacy scripts and from this pipeline (demo simplification).
- Fixed-width `CHAR` padding and `VARCHAR` overflow are not reproduced beyond `UTF8_LCASE_RTRIM` comparisons; there are no downstream consumers that depend on them.

## Abort gate tests

Each gate was triggered with bad input and failed with `USER_RAISED_EXCEPTION` (SQLSTATE 45000), which fails the job task and blocks all downstream tasks.

| Bad input | Failing step | Gate |
|---|---|---|
| REFSYS file with header and trailer only | `kycref.35` | `.quit 8`: `AML_REFSYS_RAW` is empty |
| REFSYS file with 251 short records | `kycref.15.LOAD_REFSYS` | `ERRLIMIT 250` exceeded |
| Daily file without header records | `dailytxn.03` | `.quit 11`: no header record |
| Daily file with one detail record removed | `dailytxn.03` | `.quit 12`: counts do not match the trailer |
| Daily file with an unknown currency on 150 of 1,499 transactions | `dailytxn.07` | `.quit 8`: more than 5 percent `ERROR` findings |
| `DLYTXN_LOAD_TMS` empty | `amlmon.15`, `.20`, `.30`, `.40`, `.50` | no business date |
| `TM_RULE_PARAM_SNAPSHOT` empty | `amlmon.20` | `.quit 9`: no rule parameters |
| `RISK_FACTOR_WEIGHT` empty | `amlmon.30` | `.quit 10` |
| `RISK_BAND` empty | `amlmon.30` | `.quit 11` |

Not triggered: the reject limits of the KYCSYS, SANCSYS and daily loaders (same pattern as REFSYS).

## Rerun on the same business date

The job was run twice on the same files. All tables in `DB_ODS`, `DB_AML`, `DB_AML_MI` and `DB_REFERENCE` have identical row counts after the second run, and the alert and screening-hit reconciliation is unchanged. As in the legacy scripts:

- `dailytxn.03` classifies all 1,499 replayed transactions as duplicates (`PD`/`FD` in `HIST_DLYTXN_LOAD_DUP`), so `DLYTXN_LOAD` and the daily staging and `INFO_DLYTXN_ERROR_*` tables are empty after a rerun.
- The append logs with a retention window grow by one run: `INFO_KYC_ERROR_LOG` (90 days), `AML_REFSYS_REJ` (35 days), `HIST_DLYTXN_LOAD_DUP`.
