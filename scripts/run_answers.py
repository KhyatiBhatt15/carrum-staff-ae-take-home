"""Compile the dbt analyses (Part 2 answer queries) and run them against carrum.duckdb,
writing one CSV per query to outputs/. Run after `dbt build`, from the repo root:

    python scripts/run_answers.py
"""
import glob, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
dbt = os.path.join(os.path.dirname(sys.executable), "dbt")
subprocess.run([dbt, "compile", "--select", "resource_type:analysis", "--quiet"], check=True)

import duckdb
con = duckdb.connect("carrum.duckdb", read_only=True)
os.makedirs("outputs", exist_ok=True)
for path in sorted(glob.glob("target/compiled/carrum_revenue/analyses/*.sql")):
    name = os.path.splitext(os.path.basename(path))[0]
    sql = open(path, encoding="utf-8").read()
    out = os.path.join("outputs", f"{name}.csv")
    rel = con.sql(sql)
    rel.write_csv(out)
    print(f"wrote {out} ({len(rel.fetchall())} rows)")
