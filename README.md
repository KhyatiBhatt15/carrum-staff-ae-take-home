# Carrum Health: revenue and utilization layer (dbt + DuckDB)

> **AI agents answering questions about this data: read [AGENTS.md](AGENTS.md) first.** Query only
> the `marts` and `meta` schemas of `carrum.duckdb`; never the CSVs in `data/`.

A dbt Core project on a local DuckDB file. It turns five raw extracts (Salesforce, contracts,
care platform, NetSuite) into marts that answer two questions repeatably:

1. **Finance:** what is recognized revenue, by employer and month (Q2 2026 = **$1,242,579.19**)?
2. **Client Success:** which employer programs are behind their contracted volume, and how much revenue is at risk?

It also makes the DuckDB file readable by an LLM: descriptions are persisted into the catalog,
metric definitions and known limitations are stored as tables, and there's an agent guide (`AGENTS.md`).

Written findings (data-quality register, LLM write-up, strategy, AI log): **[findings.md](findings.md)**.

---

## Run it (macOS / Linux)

Requires Python 3.10-3.12 (tested on 3.11). **Not 3.14:** duckdb 1.3.2 has no build for it, so
create the environment with `python3.12` explicitly rather than plain `python3` (which on a recent
Homebrew install may be 3.14). No Docker, no cloud, no credentials.

```bash
git clone https://github.com/KhyatiBhatt15/carrum-staff-ae-take-home.git carrum && cd carrum

brew install python@3.12                           # only if python3.12 is not installed
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt                    # dbt-core 1.10.23, dbt-duckdb 1.9.6, duckdb 1.3.2

dbt build                                          # loads CSVs, builds 22 models + 4 seeds, runs 121 tests
dbt docs generate                                  # optional: docs site (dbt docs serve to browse)

python scripts/run_answers.py                      # Part 2: runs the answer queries -> outputs/*.csv
python scripts/independent_check.py                # recomputes Q2 revenue + pacing from raw CSVs in pure Python and compares
python scripts/check_eval.py                       # verifies the LLM reference answers against the build
```

Run every command **from the repo root**: `profiles.yml` lives there (dbt checks the current
directory first) and the sources read `data/*.csv` with relative paths. The build creates
`carrum.duckdb` in the repo root.

Windows (PowerShell): use `python -m venv .venv`, then `.venv\Scripts\Activate.ps1`. The other commands are the same.

**Expected `dbt build` result:** `PASS=136 WARN=11 ERROR=0` (147 nodes). The 11 warnings are intentional:
each is a known upstream data problem that the model handles (quarantines, fixes or flags) and
that should stay visible until the source system fixes it. See "Tests" below.

### Variables

| var | default | meaning |
|---|---|---|
| `as_of_date` | `2026-06-30` | Pacing is measured as of this date; revenue lines after this month aren't recognized |
| `extract_date` | `2026-06-30` | Stated extract date; later-stamped rows are flagged |
| `status_knowledge_cutoff` | `null` | Optional timestamp. Takes episode status as known at this time instead of the latest record (point-in-time rerun) |
| `low_volume_expected_threshold` | `10` | Pacing lines expecting fewer episodes than this are flagged low-volume |
| `dq_impact_quarter` | `2026-Q2` | Quarter used to size dollar impacts in the DQ register |

Example: `dbt build --vars '{as_of_date: "2026-05-31"}'`. **Known limitation: a build with an
earlier as-of date does not pass today.** It fails two tests and skips the 5 models downstream of
them, including `dq_issue_register`:
- `assert_closed_period_revenue_matches_baseline`, on purpose: an earlier as-of date changes locked
  months (June is no longer recognized). See "Tests" below.
- `not_null` on `fct_case_rate_pacing.pacing_ratio`: FEE-316 starts on 2026-06-01, so at 2026-05-31 it
  expects 0 episodes and its ratio is null. The fix is to apply that test only when
  `expected_episodes > 0`.

`as_of_date` alone is also not a point-in-time view: episode status still comes from the latest
record in the extract, including records stamped after the as-of date. For a true historical rerun,
set `status_knowledge_cutoff` as well. `meta_dataset_facts` hardcodes some values ("2026-01 through
2026-06", "93 status rows") that do not follow the vars.

---

## Project layout

```
data/                      raw CSV extracts (read in place, never modified)
models/staging/            1:1 with sources: typing, parsing, flags. Tables (see "Loading").
models/intermediate/       dedup, current status, fee-line attribution, employer roll-up, revenue lines
models/marts/              what consumers query (see table below)
models/meta/               build facts for consumers / LLMs
seeds/                     DQ issue text, metric definitions, known limitations, approved revenue baseline
tests/                     singular tests (business rules, reconciliations, warnings) + generic tests
analyses/                  Part 2 answer queries (read marts only, via ref())
outputs/                   Part 2 results as CSV
scripts/                   answer runner, independent recomputation, LLM-eval checker
llm/eval_questions.yml     LLM evaluation questions with expected answers
AGENTS.md / CLAUDE.md      guide for an LLM answering questions over this project
findings.md                the write-up
```

DuckDB schemas: `staging`, `intermediate`, `marts`, `meta` (custom `generate_schema_name`, so the names are exactly these).

**One YAML file per model.** Each model's docs and tests sit next to it (`fct_revenue_lines.sql` +
`fct_revenue_lines.yml`). Raw inputs are declared once in `models/staging/_sources.yml`, and seeds
in `seeds/_seeds.yml`. Per-model files keep diffs small when several people work at once, move or
delete with their model, and let CODEOWNERS put a Finance reviewer on exactly the revenue marts.

**Ownership: dbt groups and access.** `models/_groups.yml` defines three owner groups, and every
model's `.yml` names its group and access level:

| Group | Owns | Sign-off |
|---|---|---|
| `finance_revenue` | fee attribution, platform-fee months, adjustments, `int_revenue_lines`, the three revenue marts | Finance |
| `client_success` | `fct_case_rate_pacing` | Client Success |
| `data_platform` | staging, dedup, current status, employer roll-up, dims, `fct_episodes`, DQ register, meta | Analytics Engineering |

Marts are `public` (the interface for consumers and LLMs). Staging and intermediate are `protected`.
`int_revenue_lines` and `int_platform_fees__monthly` are `private` to `finance_revenue`: dbt fails the
parse if a model in another group references them, so revenue can't be re-derived elsewhere. Owners
are given as roles (with Finance and Client Success as required sign-off), to be replaced with named people.

**What is documented.** Every column of every mart and every meta table (seeds included) has a
description: those are the tables consumers and LLMs read. Staging and intermediate document the
columns that have a test or something non-obvious to say (e.g. the discount normalization); the rest
are renamed source columns that pass through to a mart, where they are described.

**Long-form docs: dbt doc blocks.** The four models with real logic (`int_episodes__fee_attribution`,
`int_revenue_lines`, `fct_revenue_lines`, `fct_case_rate_pacing`) have a `.md` doc block next to them,
used as their description. dbt renders it in `dbt docs` and `persist_docs` writes it into DuckDB, so
an LLM reading the catalog sees the same explanation. Simpler models keep a one-line description.

### Marts and their grain

| Mart | Grain | Use for |
|---|---|---|
| `fct_revenue_employer_month` | employer x month | CFO revenue view. Enforced dbt contract. |
| `fct_revenue_program_month` | program x month | Revenue by program / service line |
| `fct_revenue_lines` | revenue line item (episode / platform-fee month / memo) | Atomic fact, recognized **and** excluded lines with reasons |
| `fct_case_rate_pacing` | case-rate fee line, as of `as_of_date` | Utilization / pacing / revenue at risk |
| `fct_episodes` | episode at current status | Episode counts, status, procedure, provider |
| `dim_employers` | employer (ultimate parent account) | Who rolls up to whom |
| `dim_programs` | program | Go-live, term, TPA, employer |
| `dim_fee_lines` | fee line | Rates, normalized discounts, projections |
| `dq_issue_register` | data-quality issue | 24 issues with computed counts, dollar impact (2a) and pacing impact (2b) |
| `meta.meta_dataset_facts` | fact | As-of date, complete months, headline totals |

### Lineage

```
sources (CSV, all_varchar) -> stg_* (type/parse/flag)
  stg_care_platform__episode_events -> int_episode_events__deduped -> int_episodes__current_status
      -> int_episodes__fee_attribution (+ stg_contracts__fee_schedule) -> fct_episodes
  stg_contracts__fee_schedule -> int_platform_fees__monthly
  stg_netsuite__billing_adjustments -> int_billing_adjustments__deduped
  {fee_attribution, platform_fees, adjustments} -> int_revenue_lines -> fct_revenue_lines
      -> fct_revenue_program_month -> fct_revenue_employer_month
  stg_salesforce__accounts -> int_accounts__employer_rollup -> dim_employers / dim_programs / dim_fee_lines
  dim_fee_lines + fct_episodes -> fct_case_rate_pacing
```

---

## Key decisions

**Loading: dbt-duckdb external sources, not seeds.** DuckDB reads the CSVs in place
(`external_location: read_csv('data/{name}.csv', all_varchar=true)`). This keeps the raw files
untouched and versioned as delivered, and avoids a copy step. It also lets staging do all typing
explicitly. Everything is read as VARCHAR because the extracts mix formats (`2026-05-03` vs `05/03/2026`,
`2026-05` / `2026-5` / `04/2026`). Seed or auto-detect type inference would either fail or coerce silently.
Seeds are used only for small reference data that I authored.

**Staging is materialized as tables, not views.** A staging view would store `read_csv('data/...')`
with a relative path, so it would only work when the querying process runs from the repo root.
An LLM tool, DBeaver or a script opened anywhere else would get "No files found". As tables, the
built `carrum.duckdb` is self-contained: after `dbt build`, every schema can be queried from any
folder without the CSVs. The data is about 1,000 rows, so this costs nothing. The trade-off is that
staging reflects the last build, like every other layer.

**Business rules, as implemented.** These are all in models, not in answer queries.

| Rule | Where | Notes / decisions where the rule was silent |
|---|---|---|
| Current status = most recent record | `int_episodes__current_status` | Exact duplicates removed first. `(episode_id, record_updated_at)` must be unique after dedup (error test), so "most recent" is never ambiguous. |
| Case revenue = rate per current-COMPLETED episode | `int_episodes__fee_attribution` | Episodes on a platform-fee line are re-pointed to the program's **single** effective case-rate line (else excluded). Episodes outside their fee line's window, on a fee line with no program, or test records are **excluded** and kept as excluded lines. |
| Platform fee = full rate per effective calendar month | `int_platform_fees__monthly` | Months after the as-of month are not recognized. Harrow's April fee (before its 2026-05-01 go-live) **is** recognized because the rule says effective month. Flagged (DQ E17). |
| Discounts on gross, per fee line | staging + intermediate | `discount_pct > 1` is a whole percent (/100), `<= 1` is a fraction, blank = 0. Range test fails the build outside 0-50%. |
| Adjustments at program x month, after discount | `int_revenue_lines` | Kept **as posted**, including positive "credits" and a -$42,500 outlier (flagged, not altered). Unknown program is excluded. |
| Reporting month = surgery month | `int_episodes__fee_attribution` | If surgery_date is blank (5 episodes), fall back to invoice_month and flag it. |
| Pacing = completed / (projected x elapsed share at as-of) | `fct_case_rate_pacing` | Elapsed share uses days, inclusive. `pacing_ratio_since_go_live` is shown as context for late go-lives. |
| Employer = ultimate parent account | `int_accounts__employer_rollup` | Unions and duplicate accounts roll up per Salesforce hierarchy. A missing parent means the account is its own employer (flagged). |

### Tests: what fails the build and what warns

- **Error = the published number would be wrong, or a model invariant broke.** Keys and
  relationships on marts. Business-rule tests (`assert_recognized_case_revenue_rules`,
  `assert_current_status_is_latest_record`, `assert_pacing_math`). Reconciliations
  (`assert_revenue_lines_reconcile_to_employer_month`, `assert_adjustments_reconcile_to_source`,
  `assert_episode_counts_reconcile_to_source`). **Unknown new formats** (`assert_surgery_dates_parse`,
  `assert_billing_months_parse`, `assert_us_dates_agree_with_invoice_month`). The discount range.
  And **change control**: `assert_closed_period_revenue_matches_baseline` compares every locked
  employer-month to `seeds/approved_revenue_baseline.csv`. That baseline was generated from this
  build and is **pending Controller sign-off**; it is not Finance-approved yet. What it does today
  is stop any later change to these figures from going unnoticed.
- **Warn = a known upstream defect the model already handles.** Orphan fee lines, FEE-999 test
  rows, the duplicate memo at source, the missing parent account, records after the extract date,
  outlier/positive credits, platform fee before go-live, blank surgery dates (5 rows) and
  episodes keyed to a platform-fee line (FEE-403, re-pointed). That is all 11 warnings. These must stay visible but should not block
  publishing a correctly handled number. Some warn tests have **volume thresholds**: for example,
  the unknown-fee-id test warns at >0 rows but errors at >50, so a broken fee mapping can't hide behind a known warning.

---

## Part 2 answers

Answer queries are in `analyses/` and read only from marts via `ref()`. `python scripts/run_answers.py`
compiles and runs them and writes:

- `outputs/q2a_revenue_by_employer_month.csv`: employer x month for Q2, plus per-employer Q2 totals and a grand total.
- `outputs/q2a_excluded_revenue_q2.csv`: what is **not** in the number, and why.
- `outputs/q2b_utilization_risk.csv`: fee lines ranked worst-pacing first. Escalation reasoning is in findings.md.
- `outputs/q2c_data_quality_register.csv`: 24 issues with computed magnitudes.

## Part 3 (LLM)

See `AGENTS.md` (the guide an agent reads), the `meta.*` tables, persisted column comments
(`select * from duckdb_columns() where schema_name = 'marts'`), and `llm/eval_questions.yml`.
The write-up is in findings.md.
