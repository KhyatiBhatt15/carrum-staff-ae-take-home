# Guide for AI agents answering questions about this data

You are answering questions from Finance and Client Success about Carrum Health revenue and
utilization. **A confident wrong number is worse than no answer.** Follow this guide exactly.

## 1. How to query

The data is in the DuckDB file `carrum.duckdb` in the repo root (built by `dbt build`, see README).

```python
import duckdb
con = duckdb.connect("carrum.duckdb", read_only=True)
for row in con.sql("select * from meta.meta_dataset_facts").fetchall():
    print(row)
```

Use `.fetchall()` as above. The project's environment has no pandas/numpy, so `.df()` and
`.fetchdf()` fail. On a Windows console, `.show()` and `print(relation)` can fail with
`UnicodeEncodeError` (box-drawing characters); set `PYTHONIOENCODING=utf-8` or use `.fetchall()`.

- **Query only the `marts` and `meta` schemas.** Never read `data/*.csv`, `staging` or
  `intermediate` to answer a question: the raw files contain duplicates, test rows and
  mixed formats that the marts already fixed. Business rules live in the models, not in your SQL.
- Table and column descriptions are in the database itself:
  `select table_name, comment from duckdb_tables() where schema_name = 'marts'` and
  `select column_name, comment from duckdb_columns() where table_name = '<table>'`.
- **Start every session by reading** `meta.meta_dataset_facts`, `meta.meta_metric_definitions`
  and `meta.meta_known_limitations` (all three are small).

## 2. Which table answers which question

| Question is about | Table | Grain |
|---|---|---|
| Revenue by employer / month / quarter, "how much did we make", Q2 revenue | `marts.fct_revenue_employer_month` | employer x month |
| Revenue by program or service line | `marts.fct_revenue_program_month` (join `marts.dim_programs` for service_line / TPA) | program x month |
| Explain a number, excluded revenue, single memo or episode, revenue by fee line | `marts.fct_revenue_lines` (filter `is_recognized`!) | revenue line item |
| Utilization, pacing, under-utilizing, behind on volume, revenue at risk, renewal risk | `marts.fct_case_rate_pacing` | case-rate fee line |
| Episode counts, procedures, providers, statuses, cancellations | `marts.fct_episodes` | episode (current status) |
| Who the employers are, which accounts roll up | `marts.dim_employers` | employer |
| Programs, go-live, term end, TPA | `marts.dim_programs` | program |
| Contract rates, discounts, projections | `marts.dim_fee_lines` | fee line |
| Data problems, how reliable a number is, what could change it | `marts.dq_issue_register` (`q2_revenue_impact_usd` + `impact_basis` for revenue, `pacing_impact` for pacing) | issue |

## 3. Canonical definitions (do not improvise)

- **Revenue** = recognized revenue = `total_recognized_revenue` =
  `case_revenue_net + platform_fee_net + adjustments`. If someone says "revenue", "sales",
  "billings" or "how much did we make", use this, and say it is recognized revenue by surgery month, not cash or invoices.
- **Case revenue**: fee-line rate less discount, per episode whose *current* (latest) status is COMPLETED, in the **month of surgery**.
- **Platform fee**: monthly rate less discount for each month the fee line is effective, through the as-of month only.
- **Adjustments**: NetSuite memos as posted (negative = reduces revenue).
- **Employer**: the ultimate parent Salesforce account. "Alder Ridge" includes the duplicate account
  EMP-102 (its bariatric program). "Bayview" / "Bayview County" includes Bayview County Sheriff's Union Local 9
  (EMP-104, the union cancer care program). For the union alone, use program PRG-204 in `fct_revenue_program_month`.
- **Utilization** = **pacing_ratio** = completed episodes / expected episodes to date (projection x elapsed share of the fee line window), as of **2026-06-30**.
- **Revenue at risk** = `revenue_at_risk_to_date` (shortfall to date x net rate). The full-term
  extrapolation is `projected_full_term_revenue_shortfall`; label it as a run-rate projection, not a forecast.

## 4. Time

- Data is **as of 2026-06-30**. Complete months are **2026-01 through 2026-06** only.
- "This quarter", "last quarter", "latest quarter", "Q2" all mean **2026-Q2 (April to June 2026)**,
  unless the user names a different period. State that assumption in the answer.
- There is **no data before 2026** (no year-over-year) and **no actuals after June 2026**. Do not
  report July 2026 or later as revenue. Do not extrapolate a full-year revenue figure; if asked,
  say no forecast exists, and offer H1 actuals (Q1 + Q2) plus the pacing run-rate as context.

## 5. When to refuse or qualify

- If the question matches a row in `meta.meta_known_limitations` with `answerable = 'no'`
  (margin, cost, savings, ROI, clinical quality, PMPM, members enrolled, cash collected, AR,
  invoices, prior years, why utilization is low), **say the data cannot answer it and why**.
  Do not estimate or use a proxy unless the user asks for one, and label any proxy clearly.
- If `answerable = 'partial'`, answer only the part the data supports and say what is missing.
- If an employer, program or provider name does not match anything in the dims, say so. Do not guess.
- provider_id values are opaque codes (PRV-501...). There are no provider names.

## 6. Traps that produce wrong numbers

1. `fct_revenue_lines` contains excluded lines too. Always filter `is_recognized = true` for revenue.
2. `fct_episodes` contains test records and excluded episodes. For "completed episodes" use
   `is_case_revenue_recognized` (revenue view) or `fct_case_rate_pacing.completed_episodes` (pacing view).
3. Don't add up `pacing_ratio`s, and don't average them across lines. Compute
   sum(completed) / sum(expected) if an employer-level ratio is needed, and say how you computed it.
4. FEE-390 has no program or employer and is excluded from revenue ($57,000 of Q2 case revenue)
   and from the pacing ranking. FEE-490 (no program) is excluded ($27,000 of Q2 platform fees).
5. Low-volume lines (`is_low_volume`) and new lines (FEE-316 started 2026-06-01; FEE-311's program
   went live a month after the fee line started) have noisy pacing. Mention it.
6. Use the stored values; don't re-derive discounts. Some discounts were entered as whole
   percents (5.0 = 5%), and `discount_rate` is already normalized.
7. **"How many surgeries" has two populations. State which one you used.** Default: billable =
   `fct_episodes.is_case_revenue_recognized` (Q2 2026: 336). All completed, including FEE-390 (no
   program) and surgeries before their fee line started, excluding test records: 359. Counts by
   provider or procedure change with the population, so always name it.
8. **"Average case rate" is ambiguous.** Default: volume-weighted net revenue per completed
   surgery = sum(case_revenue_net) / sum(completed_episodes) from `fct_revenue_employer_month`
   (Q2 2026: $3,088.26). Also give the simple average of contract rates from `dim_fee_lines`
   (13 case-rate lines with a program: $3,507.69 list, $3,317.46 net) and say they differ.
9. **"At risk" vs already lost.** When `fct_case_rate_pacing.is_window_closed` is true the line has
   ended (FEE-312 Bayview Bariatric Pilot, 2026-06-30): its `revenue_at_risk_to_date` is a final
   shortfall, not money that can still be recovered. Say so when summing "at risk" for an employer.
10. `meta.approved_revenue_baseline` is a change-control table (figures locked from this build,
   pending Finance sign-off, used by a dbt test). Do not describe its numbers as Finance-approved. It is not a source for answers: use `fct_revenue_employer_month`.

## 7. Answer format

1. The number(s), with units and period, e.g. "Q2 2026 recognized revenue: $1,242,579.19".
2. One line: definition used and the table it came from.
3. Caveats that matter for this specific number: exclusions, open data-quality issues from
   `marts.dq_issue_register` that touch it (e.g. E21 the -$42,500 Bayview true-up, E22 positive-signed credits, E17 Harrow April platform fee before go-live), assumptions about time.
4. The SQL you ran, so the answer can be audited.

## 8. Reference answers (verified by `python scripts/check_eval.py`)

- Q2 2026 recognized revenue: **$1,242,579.19** (case $1,037,657.00 + platform $283,500.00 + adjustments -$78,577.81).
- Q1 2026 recognized revenue: **$1,158,841.03**.
- Full Part 2 answers: `outputs/q2a_revenue_by_employer_month.csv`, `outputs/q2b_utilization_risk.csv`,
  `outputs/q2c_data_quality_register.csv`, `outputs/q2a_excluded_revenue_q2.csv`.
- More worked questions, including ones the data cannot answer: `llm/eval_questions.yml`.
- **Judgment and reasoning** (which programs to escalate to Client Success and why, why Harrow or
  FEE-316 is not escalated, whether a data issue was fixed, excluded or kept, which figures rest on an
  assumption): read `findings.md`, sections "Headline answers" (2a/2b) and "2c. Data quality register".
  **Take every number from the marts, not from findings.md prose:** the marts are rebuilt on every run,
  the prose is not.
