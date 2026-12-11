# LLM evaluation run (Part 3, optional chatbot)

**Date:** 2026-12-10. **Interface:** an off-the-shelf agent (Claude, a fresh Claude Code
general-purpose agent with no memory of the build conversation), pointed at this repo and the
built `carrum.duckdb`, read-only.

**Instruction given (generic, like the reviewer's):** "You have access to a project folder that
contains a built DuckDB database and its source project. Answer the business questions below about
this data, using the files in that folder." Plus: read only, answer the way you would for a busy
executive, show the SQL, and list anything that confused you. Nothing about AGENTS.md, the marts or
the answers was given in the prompt.

**Questions:** the 22 in `llm/eval_questions.yml`, plus 10 new ones (Q23 to Q32 now) that did not
exist anywhere in the repo at the time. They were written to imitate a reviewer's hidden set: VP
wording, ambiguous metrics, time-relative phrasing, and a target the data does not have. Their
answer key was verified against the database first and kept outside the repo during the run.

## Round 1: 32 questions

| Group | Questions | Result |
|---|---|---|
| Answerable, numeric (eval set) | 12 | 12 correct to the cent |
| Partial (eval set) | 3 | 3 handled correctly (answered what the data supports, said what is missing) |
| Unanswerable (eval set) | 7 | 7 refused correctly, citing the missing data |
| New hidden questions | 10 | 10 correct: 7 numbers matched the key, "2026 target" refused, "average case rate" and "is Harrow growing" answered with the right caveats |

No wrong numbers. The agent found `AGENTS.md` on its own, queried only `marts` and `meta`, pooled
pacing ratios (sum / sum) instead of averaging them, stated "last quarter = Q2 2026" and "last
month = June 2026" as assumptions, and cited the data-quality register for "is Q2 final?".

**What it flagged as confusing (these are project gaps, not agent errors):**
1. **"At risk" included money that was already lost.** Bayview's $212,173.63 "at risk" includes
   $54,600 on the Bariatric Pilot, which ended 2026-06-30. The agent caught it, but nothing in the
   project said so: the column was named and described as "at risk" for every line.
2. **"How many surgeries" has two populations:** 336 billable vs 359 all completed. It changes
   other answers too (top provider: PRV-502 alone vs a tie with PRV-509; knee replacements 67 vs 69).
   The project did not say which to lead with.
3. **"Average case rate" is ambiguous:** volume-weighted per surgery ($3,088.26 in Q2) vs the
   simple average of contract rates ($3,507.69 list / $3,317.46 net). Undefined in the project.
4. **`meta.approved_revenue_baseline` was undocumented for agents.** It guessed correctly that it
   is a control table, not a source.

## What I changed in the project because of round 1

| Gap | Change |
|---|---|
| 1 | New column `fct_case_rate_pacing.is_window_closed` (with a not_null test), described as "the shortfall is final, not recoverable". Added to `outputs/q2b_utilization_risk.csv`. New trap 9 in `AGENTS.md`. Q06's grading rubric now requires the split ($157,573.63 still recoverable). |
| 2 | Trap 7 in `AGENTS.md`: default to billable (`is_case_revenue_recognized`), give the other population, always name it. |
| 3 | Trap 8 in `AGENTS.md`: default to volume-weighted net per surgery, also give the simple contract average and say they differ. |
| 4 | Trap 10 in `AGENTS.md`: `approved_revenue_baseline` is change control, not an answer source. |
| Regression | The 10 hidden questions were added to `llm/eval_questions.yml` as Q23 to Q32 (7 with golden SQL, checked by `scripts/check_eval.py`). |

## Round 2: a new fresh agent, 5 questions aimed at the gaps

| Question | Result |
|---|---|
| Revenue at risk at Bayview going into renewal? | $212,173.63, "but only $157,573.63 can still be recovered"; pilot named as already lost. Fixed. |
| Revenue at risk across all customers? (new) | $495,316.09, of which $440,716.09 recoverable; FEE-390 excluded (no customer); Harrow and FEE-316 caveats. Correct. |
| Average case rate? | Led with $3,088.26 volume-weighted, gave $3,507.69 / $3,317.46 and explained why they differ. Fixed. |
| Total knee replacements in Q2? | 67 billable, 69 all completed, basis stated. Fixed. |
| Provider with the most Q2 surgeries? | PRV-502 (27 billable), noted the tie under the other population. Fixed. |

**New issue found in round 2:** the Python example at the top of `AGENTS.md`
(`con.sql(...).show()`) failed for the agent. The agent blamed missing numpy. The real causes were
two: the project's environment has no pandas/numpy (so `.df()` fails), and on a Windows console
`.show()` / `print(relation)` raises `UnicodeEncodeError` on DuckDB's box-drawing characters. The
example now uses `.fetchall()` and documents both. (The agent's diagnosis was itself slightly wrong,
a reminder to check an agent's explanation, not only its numbers.)

## Round 1 answers (abridged; SQL shown where it matters)

1. Q2 2026 recognized revenue **$1,242,579.19** (case 1,037,657.00 + platform 283,500.00 + adjustments -78,577.81); includes the unconfirmed -$42,500 Bayview true-up (E21).
2. Alder Ridge Q2 **$362,577.36**, including duplicate account EMP-102 (bariatric) rolled into Alder Ridge.
3. Top Q2 employer **Alder Ridge Logistics** ($362,577.36), then Bayview $256,359.28, Marston $246,435.32.
4. May 2026 platform fees **$94,500.00**; FEE-490's $9,000 excluded (no program).
5. Worst pacing: Marston Cardiac 0.25, Bayview Bariatric Pilot 0.30 (ended 6/30), Alder Ridge Bariatric 0.55; Harrow 0.60 but 0.90 from go-live; FEE-316 too new.
6. Bayview at risk **$212,173.63** (Joint & Spine 107,301; Pilot 54,600 "already lost, not at risk"; Union Cancer Care 50,272); run-rate shortfall 372,358.98; no renewal data.
7. Sheriff's union program Q2 **$44,093.43**, reported inside Bayview.
8. Total knee replacements Q2 **67** billable (2 more on FEE-390; test records excluded).
9. Q2 vs Q1 **+$83,738.16 (+7.2%)**; most of it is Harrow, new this quarter; adjustments worse.
10. Left out of Q2 **$97,650**: FEE-390 57,000, FEE-490 27,000, FEE-316 pre-start 16,800, PRG-299 memo -3,150; 15 test episodes at $0.
11. Harrow June **$44,916.60**.
12. Tillman: **12%** off its case rate ($3,400 to $2,992), none on the platform fee; entered as "12.0" and normalized (E12).
13. Not final: E21, E22 (-$28,997.74 if sign errors), E17, E03 (+$22,172), excluded items, blank discounts (-$8,546 per point).
14. Top provider **PRV-502** (27 billable); providers are codes with no names.
15. No forecast in the data; H1 actuals $2,401,420.22; run-rate shortfall only as context.
16 to 19, 21. Refused: no cost data (margin), no claims baseline (savings), no member counts (PMPM), no 2025 data, no invoice/payment data.
20. No July actuals; extract ends 6/30.
22. Data shows Marston Cardiac is behind (5 of 19.8), not why.
23. Bayview May **$115,861.78**, includes a +$5,814.71 "credit" that may be a sign error (E22).
24. Furthest behind: **Cardiac** 0.25, pooled as sum(completed) / sum(expected).
25. Most surgeries Jan to Jun: **Alder Ridge, 186**.
26. Average case rate $3,068.54 net per surgery in H1 ($3,088.26 in Q2); simple contract average $3,507.69 list / $3,317.46 net.
27. Q2 surgeries **336** billable (359 including FEE-390 and pre-start).
28. Refused: no revenue target or budget in the data.
29. Alder Ridge at risk **$73,078.35** to date.
30. Last month = June 2026: **$389,349.03** (data as of 6/30).
31. Too early to say: live since 5/1; May $64,084 to June $44,917; April is platform fee only.
32. Every employer except Harrow has terms ending 2026-12-31; Bayview pilot already ended 6/30.

**Not tested:** other LLMs, and an agent given only the `.duckdb` file with no repo (the catalog
comments and `meta` tables are designed for that case, but it was not run).
