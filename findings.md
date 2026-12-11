# Findings

All numbers below are produced by the build (`dbt build`, then `python scripts/run_answers.py`).
Data is as of **2026-06-30**. Money is USD.

## Headline answers

**2a. Q2 2026 recognized revenue: $1,242,579.19.** That's case revenue $1,037,657.00
(336 completed episodes, net of $50,143 discounts) + platform fees $283,500.00 + adjustments
-$78,577.81. Full table: `outputs/q2a_revenue_by_employer_month.csv`.

| Employer (rolled up) | Apr | May | Jun | **Q2** |
|---|---:|---:|---:|---:|
| Alder Ridge Logistics (incl. EMP-102) | 99,803.25 | 158,040.00 | 104,734.11 | **362,577.36** |
| Bayview County Employees Trust (incl. union EMP-104) | 85,447.18 | 115,861.78 | 55,050.32 | **256,359.28** |
| Marston Grocery Co. | 90,188.14 | 62,547.18 | 93,700.00 | **246,435.32** |
| Tillman Aerospace | 56,888.00 | 38,936.00 | 41,928.00 | **137,752.00** |
| Harrow Hospitality Group | 12,500.00 | 64,084.16 | 44,916.60 | **121,500.76** |
| Riverbend Unified School District | 30,560.63 | 38,373.84 | 49,020.00 | **117,954.47** |
| **Total** | 375,387.20 | 477,842.96 | 389,349.03 | **1,242,579.19** |

**Not in the number** (`outputs/q2a_excluded_revenue_q2.csv`), totaling $97,650 net:
- $57,000 of case revenue on FEE-390, a fee line with no program.
- $27,000 of platform fees on FEE-490, also no program.
- $16,800 for four May spine surgeries on FEE-316, which only became effective on 2026-06-01.
- A -$3,150 memo booked to a program that doesn't exist (PRG-299).
- 15 test episodes, which carry no price.

Finance should see this list next to the headline. Three judgment calls could still move the
number, and Finance has to make them: the -$42,500 Bayview true-up (E21), two positive-signed
"credits" (E22, -$28,997.74 if they're sign errors), and Harrow's April platform fee recognized
before go-live (E17, $12,500).

**2b. Utilization risk** (`outputs/q2b_utilization_risk.csv`). Lines are ranked by `pacing_ratio`
because that's the business rule. Escalation is a different question: I weight dollars at risk,
how much volume backs the ratio, whether the shortfall is still recoverable, and the recent trend.

| Rank | Fee line | Employer / program | Completed / expected | Pacing | Revenue at risk to date |
|---:|---|---|---:|---:|---:|
| 1 | FEE-307 | Marston Cardiac | 5 / 19.8 | 0.25 | $67,650 |
| 2 | FEE-312 | Bayview Bariatric Pilot (ended 6/30) | 9 / 30.0 | 0.30 | $54,600 |
| 3 | FEE-303 | Alder Ridge Bariatric | 19 / 34.7 | 0.55 | $41,795 |
| 4 | FEE-311 | Harrow MSK (went live 5/1) | 24 / 39.9 | 0.60 (0.90 since go-live) | $52,438 |
| 5 | FEE-305 | Bayview Union Cancer Care | 19 / 29.8 | 0.64 | $50,272 |
| 6 | FEE-316 | Riverbend MSK spine (started 6/1) | 4 / 5.6 | 0.71 (low volume) | $6,751 |
| 7 | FEE-310 | Riverbend Bariatric | 18 / 24.8 | 0.73 | $14,676 |
| 8 | FEE-304 | Bayview Joint & Spine | 113 / 148.8 | 0.76 | **$107,301** |

**What I would escalate to Client Success, in priority order:**
1. **Marston Cardiac (FEE-307).** It has the worst ratio (5 of 19.8 expected), and the trend is worse
   than the ratio: the last completed surgery was on 17 February. There were none from March to June,
   one cancellation in March, and the next two are scheduled for late July. Marston's MSK line runs at
   1.20, so members do use Carrum there. That may point to a cardiac referral-pathway problem rather
   than employer disengagement (the data shows *that* it's behind, not *why*). CS should check this well
   before the 12/31 term end.
2. **Bayview County: account-level review.** A $212,174 shortfall to date, of which **$157,574 is still
   recoverable** (the Bariatric pilot ended on 6/30, so its $54,600 is already lost; see 4c). The case
   is weaker than the total suggests:
   - FEE-304 Joint & Spine ($107k of the recoverable amount) is on watch at 0.76, not behind. It matters
     because it's the biggest contract and the largest dollar gap.
   - FEE-305 Union Cancer Care (0.64, $50k) belongs to the Sheriff's union. Whether the union is billed
     under Bayview is unconfirmed (E15), so CS may need to talk to the union separately.
   - The Bariatric pilot finished at 9 of 30 projected episodes. That number is final and should inform
     any decision on extending it.
3. **Alder Ridge Bariatric (FEE-303),** and bariatric as a service line. Every bariatric line is behind
   (0.30, 0.55, 0.73), and Alder Ridge's completions fell across Q2 (6, 2, then 1). Five of the eight
   ortho lines pace at about 0.83 or better. CS should hear this as a service-line pattern, not only
   as one employer's problem.

**What I would not escalate:**
- **Harrow FEE-311.** By the rule it paces at 0.60, but the fee line started 4/1 and the program went live 5/1. Since go-live it's at 0.90. That's a contract-data issue: Finance and Contracts should fix the window or projection.
- **FEE-316.** It's one month old and expected 5.6 episodes.
- **FEE-390.** It has no program, so there's no one to escalate to. This is a data fix for Contracts.

The ratio ranking and the trend both point to Marston Cardiac first. Bayview has the most dollars at
stake, but most of them sit on a line that is only on watch. The pacing mart measures cumulative
pacing only. A recent-completions column (for example, the last 90 days) would make a stall like
Marston's visible without a separate query.

---

## 2c. Data quality register

Computed live in `marts.dq_issue_register` (text from `seeds/dq_issue_catalog.csv`). Full detail,
including detection method and fix location, is in `outputs/q2c_data_quality_register.csv`.
**"Q2 impact" is the change in the Q2 recognized total if the issue were handled the naive way,
unless the row says otherwise.** The effect on 2b (pacing) is in the second table below and in the
register's `pacing_impact` column.
| # | Issue | Records | Q2 impact (USD) | Treatment | Test (severity) | Real fix |
|---|---|---:|---:|---|---|---|
| E01 | Exact duplicate rows in episode status log | 22 rows | **+62,331** overstatement if duplicate COMPLETED rows billed | Deduped | unique hash / episode; source reconciliation (error) | Upstream extract |
| E02 | COMPLETED then CANCELLED reversals | 14 episodes | **+43,436** overstatement if "ever completed" used | Latest status wins | `assert_current_status_is_latest_record` (error) | Model rule. Finance must check whether reversed episodes were already invoiced |
| E03 | Rows stamped after the 6/30 extract date (to mid-Aug) | 93 rows | **+22,172** vs status known at 6/30 | Kept (rule: latest record). Point-in-time var available | warn | Upstream: confirm true extract time |
| E04 | Test episodes (TEST-*, PRV-TEST, FEE-999) | 15 episodes | $0 (no price), but +15 fake completions | Excluded | relationships, warn >0 / error >50 | Upstream filter |
| E05 | Episodes keyed to a platform-fee line (FEE-403) | 7 | **+20,300** recognized via re-point to FEE-306 (naive join would bill $30k platform rate each) | Re-pointed only if exactly one candidate line | warn | Upstream mapping |
| E06 | Case-rate line with no program (FEE-390) | 45 episodes | **57,000** excluded | Excluded, kept as excluded lines | not_null (warn) | Contracts must link it |
| E07 | Platform-fee line with no program (FEE-490) | 1 line | **27,000** excluded | Excluded | not_null (warn) | Contracts |
| E08 | Surgeries before fee line start (FEE-316, May) | 4 | **16,800** excluded | Excluded, not re-priced (FEE-309 doesn't cover spine) | rule test (error on recognized) | Contracts: amendment date? |
| E09 | surgery_date in MM/DD/YYYY | 9 rows | up to **22,735** would drop out of Q2 or land in the wrong month under a strict ISO parse | Parsed. M/D proven by invoice_month | parse + agreement tests (error) | Upstream ISO |
| E10 | Blank surgery_date on COMPLETED | 5 | **16,100** placed by invoice_month; without the fallback it would have no month | Fallback, flagged | warn + reporting-month test (error) | Upstream required field |
| E11 | invoice_month differs from surgery month | 18 | **+6,772** if invoice month used for Q2 | Surgery month (rule) | quantified only | Model rule |
| E12 | discount_pct mixed scale (5.0, 12.0 vs 0.10) | 2 lines | **-13,908** discount after normalizing. Literal reading = negative revenue | >1 means percent | range 0-0.5 (error) | Contracting tool validation |
| E13 | Blank discount on 13 lines | 13 | $0 by assumption. Sensitivity: **-8,546** for each percentage point of real discount | Blank = 0% | none | Confirm with Contracts |
| E14 | Duplicate account EMP-102 "alder ridge logistics " | 1 | **18,154** would show as a second employer (total unchanged) | Rolled up to EMP-101 | one row per employer name (error) | Merge in Salesforce |
| E15 | Union EMP-104 child of Bayview | 1 | **44,093** reported under Bayview (total unchanged) | Rolled up (decision) | none | Confirm billing entity |
| E16 | Parent EMP-150 missing (Harrow) | 1 | **121,501** would drop out of the total under an inner join (as built, total unchanged) | Self as employer, flagged | relationships (warn) | Salesforce |
| E17 | Fee lines start before go-live (PRG-210) | 2 lines | **12,500** April platform fee recognized | Kept per rule, flagged | warn | Finance decision |
| E18 | Duplicate memo CM-10491 | 1 | **-5,039** double count avoided | Deduped | unique (warn on source, error after dedup) | NetSuite extract |
| E19 | billing_month formats 2026-5, 04/2026 | 2 | **-14,531** would drop out of Q2 | Parsed | parse test (error) | NetSuite export |
| E20 | Memo on unknown program PRG-299 | 1 | **-3,150** excluded | Excluded | relationships (warn) | Finance re-post |
| E21 | Outlier true-up CM-10777 -42,500 (~10x median) | 1 | **-42,500** included | Kept as posted | outlier (warn) | Finance confirm. Possible decimal shift: a -$4,250 entry would add $38,250 back |
| E22 | Positive-signed "performance guarantee credits" | 2 | **-28,997.74** if they're sign errors | Kept as posted | warn | Finance confirm |
| E23 | Concurrent case-rate lines per program | 2 programs | $0 today | Informational | none | Master procedure-to-line mapping |
| E24 | Fee `rate` has no unit; platform-fee rates read as **monthly** | 6 platform lines | **-259,875** if they were annual | Assumed monthly (brief wording, plausibility) | none (not testable from the data) | Contracts: add a billing-frequency field |

**How the issues move 2b (pacing, as of 2026-06-30).** Issues not listed do not change completed
counts or pacing ratios.

| # | Effect on pacing |
|---|---|
| E01 | Counting duplicate rows would add **22 phantom completions** across 10 case-rate lines. Pacing counts distinct episodes, so no effect as built |
| E02 | Using "ever completed" would add **14 completions** across 7 lines (FEE-301, 302, 304, 306, 308, 309, 311) |
| E03 | **15** completions counted in pacing exist only in records after the extract date; **7** episodes completed at the extract date were later reversed |
| E04 | None: FEE-999 has no fee line. The 15 fake completions would only inflate episode totals |
| E05 | FEE-306 pacing **1.20** with the 7 re-pointed episodes, **1.14** without them (on track either way) |
| E06 | FEE-390 paces at **0.98** (39 of 39.7), not ranked. Counting only attributable episodes would show 0 completed and rank it **worst of all lines** (see 4c) |
| E08 | FEE-316 pacing **0.71** (4 of 5.61) without its 4 pre-start surgeries; counted, **1.43**. It flips from behind to ahead, which is why it is not escalated (low volume) |
| E09 | **9** completions in pacing depend on parsing MM/DD/YYYY dates |
| E10 | **5** completions in pacing are dated by the invoice_month fallback; without it they drop out |
| E12 | FEE-303 and FEE-308 read literally (500%, 1200%) would have negative net rates, turning revenue at risk of **$41,795** and **$45,659** into **-$175,952** and **-$570,724**. Ratios are unaffected |
| E13 | Ratios unaffected. Revenue at risk on the 8 blank-discount case-rate lines ($277,277) falls 1% per point of real discount |
| E17 | FEE-311 (Harrow) pacing **0.60** over the full window vs **0.90** since go-live. Ranked #4, not escalated for this reason |

Also checked and found clean: no stale SCHEDULED episodes with past surgery dates; no status-timestamp
conflicts (now an error-level key test on `(episode_id, record_updated_at)`); no attribute drift within an episode (same member/fee/date/procedure on every row); one
episode per member; every COMPLETED row has an invoice_month and no non-completed row has one.

**About E24 (the largest figure in the register, and an assumption rather than a defect).** The fee
schedule's `rate` has no unit. I read it as per completed episode for CASE_RATE lines and per calendar
month for PLATFORM_FEE lines, because the brief describes "a monthly platform fee" and says the rate is
recognized in full for each effective month. A sanity check agrees: as monthly amounts, platform fees are
$283,500 of Q2 (23%); as annual amounts they would be about $23,600, roughly the case revenue from seven
or eight surgeries. It is the one assumption that could move Q2 by more than any data defect.

---

## Part 3. Making the pipeline LLM-ready

**What I changed and why.** The LLM only knows what it can read, so the work went into making the
project self-describing and hard to misuse, not into new infrastructure.
1. **Semantics in the database, not only in YAML.** `persist_docs` writes every mart and every mart
   column description into DuckDB comments: 168 of 168 mart columns are documented. An agent given only
   the .duckdb file can run `duckdb_columns()` and read grain and definitions.
2. **Metric definitions and limits as data.** `meta.meta_metric_definitions` gives the canonical
   definition and exact column for each metric. `meta.meta_known_limitations` lists 13 question topics
   the data can't answer (margin, savings, PMPM, cash, prior years, "why") or can only partly answer.
   `meta.meta_dataset_facts` gives the as-of date, which months are complete, and headline totals.
3. **Answers that can be reached with one filter.** Every question in Part 2 is a `where` on one mart.
   Recognized and excluded revenue live in the same fact, with an explicit `exclusion_reason`.
4. **A modeling fix found by thinking like the LLM.** The employer-month mart first contained platform
   fees for July 2026 to March 2027, because those contract months are "effective". "What's 2026 revenue
   so far?" would have summed future months. Lines after the as-of month are now
   `not_yet_earned_after_as_of_date`, and the marts stop at June.
5. **`AGENTS.md` (+ `CLAUDE.md` pointer).** A routing table from question to table, canonical
   definitions, time defaults ("last quarter" = Q2 2026, stated), refusal rules, ten named traps
   (for example, averaging pacing ratios, or summing lines without `is_recognized`), and an answer format
   that requires showing the SQL and caveats.

**How I checked it.**
- `llm/eval_questions.yml` has 32 questions: 19 answerable with golden SQL and expected values, 5 partial, 8 unanswerable.
  They include VP-style wording such as "How much did we make from Alder Ridge last quarter?" and "What was revenue last month?".
  `scripts/check_eval.py` re-runs every golden query against the build (19/19 pass), so the reference
  answers in the docs can't drift from the data.
- **I ran an off-the-shelf agent against it** (a fresh Claude agent with no memory of the build, a generic
  instruction, read-only access to the repo and `carrum.duckdb`). Transcript: `llm/eval_run_transcript.md`.
  - Round 1, 32 questions (the 22 then in the eval set, plus 10 new ones it could not find in the repo; those 10 are now Q23 to Q32): **every number
    correct and every unanswerable question refused.**
  - What it got stuck on, and what I changed: Bayview's "at risk" included $54,600 on a pilot that had
    already ended (new `is_window_closed` flag and an AGENTS.md rule); "how many surgeries" and "average
    case rate" each had two defensible answers (defaults defined in AGENTS.md); an undocumented control table.
  - Round 2, a new fresh agent on 5 questions aimed at those gaps: all answered with the new distinctions.
    It also exposed a broken Python example in AGENTS.md (`.show()` fails on a Windows console and pandas
    isn't installed), now fixed. The 10 new questions are in the eval set as regression checks.
  - Not tested: other models, and an agent given only the `.duckdb` file.

**Before Finance relies on an LLM for a number** I would want:
- A graded run of the eval set on the production model with 100% on answerable numbers and refusal on every unanswerable one, repeated to check consistency.
- Every answer shows its SQL and cites a mart, with the number re-executed deterministically, not generated.
- Closed-period numbers signed off by the Controller and locked by the baseline test (the test exists; today's baseline is generated from this build and is still pending sign-off), so the LLM and the dashboard read the same approved figure.
- An owner for `AGENTS.md` and the meta tables in code review.
- **On real PHI:** member_id and episode-level rows must not reach a third-party model. Expose only
  aggregated marts (or a de-identified view) through a governed endpoint with a BAA-covered model,
  log queries, and keep `fct_episodes` out of the LLM's reach.

---

## 4a. Analytics engineering strategy (three weeks in, these five sources)

**First three things, in order.**
1. **A reconciled revenue fact with exclusions, signed off by Finance.** That's `fct_revenue_lines` plus
   the employer-month mart and the excluded list, walked through with the Controller line by line.
   This unblocks the Q2 close conversation and makes every later number traceable to a source record.
2. **An upstream fix list with owners, driven by the DQ register.** Contracts links FEE-390/490 and
   confirms FEE-316's start date. Salesforce merges EMP-102, fixes EMP-108's parent, and maintains an ultimate-parent field on Account, so the employer hierarchy is resolved once at the source for every team and `int_accounts__employer_rollup` (today a top-down recursive walk) becomes a column read. NetSuite
   confirms CM-10777 and the sign of two credits. The care platform drops test tenants and confirms its extract clock.
   This unblocks removing exclusions, which is $97,650 of Q2 today, plus about $84,000 of judgment calls (E17 $12,500, E21 $42,500, E22 $28,998).
3. **Pacing as a monthly CS artifact, with projections owned.** Projections are the denominator of every
   utilization claim. Today they're a single number per line with no go-live adjustment. Agree how a
   late go-live is handled (Harrow) and who updates projections. This unblocks renewal prep with numbers CS will defend.

**One canonical metric: recognized revenue.** Recognized revenue for a month is: the sum, over
episodes whose latest status is COMPLETED and whose surgery occurred in that month, of the episode's
contracted case rate less the line's discount; plus the monthly platform fee less discount for each
fee line effective that month; plus NetSuite adjustments posted to that program and billing month.
The Controller owns it and must sign off. RevOps/Client Success must agree on the employer roll-up
(is the union its own client?). It lives in **one place**: `int_revenue_lines` and
`fct_revenue_employer_month` (with an enforced contract), described in `meta_metric_definitions`. A
dashboard or LLM reads the mart, never re-derives it.

**So four analysts can't silently change the revenue number:**
- **CI on every PR:** `dbt build` against the committed extracts (or a fixed fixture), with slim CI (`state:modified+`) to keep it fast.
- **Closed-period baseline test** (mechanism built here; today's baseline is generated from this build and still needs Controller sign-off). Changing a locked number requires editing `approved_revenue_baseline.csv` in the same PR, so the diff shows dollars, not just SQL.
- **CODEOWNERS:** `int_revenue_lines`, the revenue marts, the baseline seed and `meta_metric_definitions` need an analytics-engineering owner plus a Finance reviewer. Because every model has its own `.yml`, the rule can name exactly those files (e.g. `models/marts/fct_revenue_*`). Ownership is also declared in dbt itself (built): models belong to `finance_revenue`, `client_success` or `data_platform` groups, and the revenue internals are `private`, so dbt refuses to build any model outside the revenue group that references them.
- **Enforced model contracts** on revenue marts (built on the employer-month mart), plus model versions for breaking changes.
- **Reconciliation tests as errors,** not warnings (built). Warnings only for known, handled upstream defects, with volume thresholds so they can't absorb a new failure.
- A short **PR template**: what number moves, by how much, why, and which DQ issue it closes.

**What I would not build in the first quarter.**
- A revenue forecast or ML utilization predictor. There's six months of data and no history.
- A real-time or incremental pipeline. Monthly close doesn't need it, and the data fits in memory.
- A self-serve semantic layer or BI rollout before Finance has signed off on the definitions.
- A savings/ROI model. There's no claims data, and someone will ask.

---

## 4b. AI usage log

- **Claude Code (Claude Opus 5.5), in the desktop app,** did the whole build in one working session.
  - Read the brief.
  - Profiled the CSVs with ad-hoc DuckDB queries.
  - Designed and wrote the dbt project (staging, intermediate, marts, tests, seeds, macros).
  - Wrote the analyses and scripts.
- **How the output was validated:**
  - Independent recomputation of Q2 revenue and every pacing ratio in plain Python from the raw CSVs (`scripts/independent_check.py`). It matches to the cent on all 18 employer-months and all 14 lines.
  - Eyeballing ranked outputs.
  - `scripts/check_eval.py` for the LLM reference answers.

**My review (days 2-4).** I read every model in dependency order (staging, then intermediate, then marts) and had Claude explain each one, questioning anything I didn't agree with. Changes that came from that review:
- Opened `carrum.duckdb` in DBeaver; the staging views failed outside the repo folder. **Switched staging to tables** so the file is self-contained.
- Split the shared YAML into **one file per model**, and added **dbt groups and access levels** for ownership (private revenue internals), plus doc blocks for the four complex models.
- Questioned the row hash and asked what makes a status record unique. Added an **error-level key test on `(episode_id, record_updated_at)`** and removed the now-redundant tie-break.
- Rejected the bottom-up recursive employer roll-up and had it **rewritten top-down** (Oracle CONNECT BY style), with a coverage test.
- Removed fee columns from `dim_programs`; they belong in `dim_fee_lines`.
- Asked where "monthly" platform fee came from. The data has no unit, so the **assumption is now documented** with the $259,875 at stake.
- Checked 2c against the brief's "be specific about magnitude" and added **2b (pacing) impacts** to every issue.
- Ran a **fresh Claude agent** against the project with 32 questions, then fixed the gaps it found.

Every change was verified with a full `dbt build`, the independent Python recompute and the eval check.

## 4c. One catch

**What the AI produced:** `fct_case_rate_pacing` reported **Bayview: $212,173.63 revenue at risk**. Every
line's shortfall was labelled "at risk", including FEE-312, the Bayview Bariatric Pilot, which **ended on 2026-06-30**. Its $54,600 shortfall can't be recovered; it's already lost. The build was green and the arithmetic was right; the label was wrong.

**How it was noticed:** while testing Part 3. I ran a fresh Claude agent against the repo with 32 questions and a generic instruction. Asked about Bayview's revenue at risk, it gave the right total, but flagged that the pilot had already ended and that nothing in the project said so. The pipeline was presenting lost money as recoverable, and Client Success would act on that number at renewal.

**What I changed:**
- Added `is_window_closed` to `fct_case_rate_pacing` (and the 2b output): when true, the shortfall is final, not at risk.
- Added a rule to AGENTS.md, and tightened the eval rubric for the Bayview question to require the split: **$157,573.63 still recoverable**, $54,600 lost.
- Re-ran a new fresh agent on the gap questions: it now answers "$212,173.63, but only $157,573.63 can still be recovered".

**A second example, from the build:** the first version of the pacing model counted only *billable*
surgeries, so FEE-390 (a fee line with no program) showed **0 of 39.7 expected and ranked worst of all lines**, with no employer attached. The build was green. It was caught by reading the ranked output: the raw data had 39 completed surgeries. Pacing now counts every real case-rate line (FEE-390 paces at 0.98), lines with no program are left out of the ranking, and an independent Python check recomputes every pacing ratio from the raw CSVs.

**The common lesson:** in both cases the build passed and the numbers were internally consistent. The error was in what the number *meant*. I check AI output by asking whether each answer makes business sense, then turn the check into a column, a test or a rule so it can't come back.

---

## What I would do with more time

- Run the eval set repeatedly, on more than one model and with an agent given only the .duckdb file (no repo), to measure consistency, not just one-run accuracy.
- Add a `status_knowledge_cutoff` snapshot comparison as a standing report (what changed in closed months since last close).
- Model fee-line amendments explicitly (FEE-309 to FEE-316): a procedure-to-fee-line mapping seed, so out-of-window episodes can be re-priced with a rule Finance approves instead of being excluded.
- Use dbt unit tests (dbt 1.8+) for the discount-normalization and month-parsing macros with edge cases (1.0, 0.5, 13/2026).
- Add source freshness on `record_updated_at`, plus a CI workflow file.