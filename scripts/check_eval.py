"""Verify that every answerable question in llm/eval_questions.yml still returns its expected
reference value against the built carrum.duckdb. This catches drift between the docs an LLM reads
and the data. Run from the repo root after `dbt build`:

    python scripts/check_eval.py
"""
import os, sys
from decimal import Decimal

import duckdb
import yaml  # installed with dbt-core

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = yaml.safe_load(open(os.path.join(ROOT, "llm", "eval_questions.yml"), encoding="utf-8"))
con = duckdb.connect(os.path.join(ROOT, "carrum.duckdb"), read_only=True)

failures = 0
for q in spec["questions"]:
    if "golden_sql" not in q:
        print(f"{q['id']}  {q['kind']:<12} (graded manually)  {q['question']}")
        continue
    got = con.sql(q["golden_sql"]).fetchone()[0]
    exp = q["expected"]
    if isinstance(exp, (int, float)):
        ok = got is not None and abs(Decimal(str(got)) - Decimal(str(exp))) < Decimal("0.005")
    else:
        ok = str(got) == str(exp)
    failures += not ok
    print(f"{q['id']}  {'PASS' if ok else 'FAIL':<12} got={got!s:<16} expected={exp!s:<16} {q['question']}")

print(f"\n{failures} failure(s)")
sys.exit(1 if failures else 0)
