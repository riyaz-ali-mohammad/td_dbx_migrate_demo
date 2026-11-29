# Expected-file differences (resolved)

**Status: resolved.** `reconcile_expected.py` now reports alerts 24 of 24, screening hits 7 of 7 and file control totals 3 of 3, with nothing missing or extra.

The rows below differed while the data generator used other output formulas than the legacy Teradata SQL. `td_banking_data/datagen/generate_aml_data.py` now follows the legacy SQL, and `expected_alerts.csv`, `expected_screening_hits.csv`, `scenario_manifest.csv` and `generation_stats.csv` were regenerated with `--expected-only`; landing and seed files are unchanged. The "Pipeline" columns are the values the expected files now contain.

| Generator formula | Before | Now (legacy SQL) |
|---|---|---|
| `TM_RPM01` amount / count | total credits / 0 | amount moved out within 2 days / transactions in the window |
| `TM_DRM01` count | days since previous activity | transactions on the business date |
| `TM_SAN01` amount / count | 0 / number of hits | GBP value of the hit payments / number of hit payments |
| TOKEN score | up to 100 | capped at 99 |
| BIC hit | counterparty name, score 100 | the BIC as screened value; 100 on full BIC, 95 on 8-character prefix |
| Country hit | every payment, score 100 | only payments with a resolved counterparty, score 80 |

## Alerts (`DB_AML.TM_ALERT`)

| Rule | Account | Expected amount | Pipeline amount | Expected count | Pipeline count |
|---|---|---|---|---|---|
| TM_DRM01 | 99100855359403 | 35500.00 | 35500.00 | 480 | 2 |
| TM_RPM01 | 99100785555285 | 70002.97 | 67000.74 | 0 | 7 |
| TM_RPM01 | 99100855359403 | 18000.00 | 17500.00 | 0 | 2 |
| TM_RPM01 | 99100940091130 | 51947.40 | 53860.94 | 0 | 16 |
| TM_RPM01 | 99101278488718 | 42126.52 | 62248.09 | 0 | 18 |
| TM_SAN01 | 99100341484420 | 0.00 | 9500.00 | 2 | 1 |
| TM_SAN01 | 99100864848745 | 0.00 | 45000.00 | 2 | 1 |
| TM_SAN01 | 99100938984130 | 0.00 | 12000.00 | 1 | 1 |
| TM_SAN01 | 99101288448668 | 0.00 | 187937.36 | 2 | 1 |
| TM_SAN01 | 99101270917200 | 0.00 | no alert | 1 | no alert |

## Screening hits (`DB_AML.SANC_SCREEN_HIT`)

| Transaction | Role | Type | Expected | Pipeline |
|---|---|---|---|---|
| PAY1261125000000017 | BE | TOKEN | score 100 | score 99 |
| PAY1261125000000017 | CP | TOKEN | score 100 | score 99 |
| PAY1261125000000018 | CP | BIC | `Trading House Alferov`, score 100 | `TVDCRUMMXXX`, score 95 |
| PAY1261125000000019 | CP | CTRY | `Taedong Marine Parts Co`, score 100 | no hit |

`PAY1261125000000019` (North Korea) has no IBAN and no sort code + account, so legacy `dailytxn.05` never writes its counterparty and `dailytxn.08` cannot screen it; this also explains the missing `TM_SAN01` alert.
