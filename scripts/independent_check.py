"""Independent re-computation of Q2 2026 recognized revenue and pacing, straight from the raw
CSVs with the Python standard library only (no DuckDB, no dbt code reused). It mirrors the
documented business rules and decisions so that a mistake in the SQL would show as a mismatch.

Usage:  python scripts/independent_check.py            (compares to carrum.duckdb if present)
"""
import csv, datetime as dt, os, sys
from collections import defaultdict
from decimal import Decimal, ROUND_HALF_UP

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = lambda name: list(csv.DictReader(open(os.path.join(ROOT, "data", name), encoding="utf-8")))
Q2 = {(2026, 4), (2026, 5), (2026, 6)}
AS_OF = dt.date(2026, 6, 30)
c2 = lambda x: Decimal(x).quantize(Decimal("0.01"), ROUND_HALF_UP)

def pdate(s):
    s = (s or "").strip()
    for fmt in ("%Y-%m-%d", "%m/%d/%Y"):
        try: return dt.datetime.strptime(s, fmt).date()
        except ValueError: pass
    return None

def pmonth(s):
    s = (s or "").strip()
    if "/" in s: m, y = s.split("/")
    elif "-" in s: y, m = s.split("-")
    else: return None
    return (int(y), int(m))

accounts = {r["account_id"]: r for r in D("salesforce_accounts.csv")}
def employer(acct):
    seen = 0
    while seen < 10:
        p = accounts[acct]["parent_account_id"].strip()
        if not p or p == acct or p not in accounts: return acct
        acct, seen = p, seen + 1
    return acct
programs = {r["program_id"]: r for r in D("salesforce_programs.csv")}
fees = {}
for r in D("contract_fee_schedule.csv"):
    raw = r["discount_pct"].strip()
    d = Decimal(raw) if raw else Decimal(0)
    if d > 1: d = d / 100
    rate = c2(r["rate"])
    fees[r["fee_id"]] = dict(r, rate=rate, disc=d, net=rate - c2(rate * d),
                             start=pdate(r["effective_start"]), end=pdate(r["effective_end"]))

# current status = latest record per episode (exact duplicates are harmless here)
latest = {}
for r in D("care_platform_episodes.csv"):
    ts = r["record_updated_at"]
    if r["episode_id"] not in latest or ts > latest[r["episode_id"]]["record_updated_at"]:
        latest[r["episode_id"]] = r

rev = defaultdict(lambda: Decimal(0))      # (employer, (y,m)) -> amount
completed_by_fee = defaultdict(int)
for e in latest.values():
    if e["episode_status"] != "COMPLETED": continue
    if e["member_id"].startswith("TEST-") or e["provider_id"] == "PRV-TEST": continue
    f = fees.get(e["fee_id"])
    if not f: continue
    sd = pdate(e["surgery_date"])
    rd = sd or (dt.date(*pmonth(e["invoice_month"]), 1) if e["invoice_month"] else None)
    if f["fee_type"] == "PLATFORM_FEE":   # re-point to the program's single case-rate line
        cands = [g for g in fees.values() if g["program_id"] == f["program_id"]
                 and g["fee_type"] == "CASE_RATE" and g["start"] <= rd <= g["end"]]
        if len(cands) != 1: continue
        f = cands[0]
    if not (f["start"] <= rd <= f["end"]): continue
    if rd <= AS_OF: completed_by_fee[f["fee_id"]] += 1
    if not f["program_id"]: continue
    emp = employer(programs[f["program_id"]]["account_id"])
    rev[(emp, (rd.year, rd.month))] += f["net"]

for f in fees.values():
    if f["fee_type"] != "PLATFORM_FEE" or not f["program_id"]: continue
    emp = employer(programs[f["program_id"]]["account_id"])
    y, m = f["start"].year, f["start"].month
    while (y, m) <= (f["end"].year, f["end"].month):
        rev[(emp, (y, m))] += f["net"]
        y, m = (y + 1, 1) if m == 12 else (y, m + 1)

seen_rows = set()
for r in D("netsuite_billing_adjustments.csv"):
    key = tuple(r.values())
    if key in seen_rows: continue
    seen_rows.add(key)
    if r["program_id"] not in programs: continue
    emp = employer(programs[r["program_id"]]["account_id"])
    rev[(emp, pmonth(r["billing_month"]))] += c2(r["adjustment_usd"])

q2 = {k: v for k, v in rev.items() if k[1] in Q2}
total = sum(q2.values())
print(f"Independent Q2 2026 recognized revenue: {total:,.2f}")

pacing = {}
for f in fees.values():
    if f["fee_type"] != "CASE_RATE": continue
    days = (f["end"] - f["start"]).days + 1
    el = max(0, min(days, (AS_OF - f["start"]).days + 1))
    exp = float(f["projected_episodes"]) * el / days
    pacing[f["fee_id"]] = round(completed_by_fee[f["fee_id"]] / exp, 4) if exp else None

db = os.path.join(ROOT, "carrum.duckdb")
if not os.path.exists(db):
    sys.exit(0)
import duckdb
con = duckdb.connect(db, read_only=True)
bad = 0
for row in con.sql("""select employer_id, year(revenue_month) y, month(revenue_month) m, total_recognized_revenue t
                      from marts.fct_revenue_employer_month where revenue_quarter = '2026-Q2'""").fetchall():
    emp, y, m, t = row
    mine = rev.get((emp, (y, m)), Decimal(0))
    if abs(mine - t) > Decimal("0.005"):
        bad += 1; print(f"MISMATCH revenue {emp} {y}-{m:02d}: python {mine} vs dbt {t}")
for fee_id, ratio in con.sql("select fee_id, pacing_ratio from marts.fct_case_rate_pacing").fetchall():
    if pacing.get(fee_id) is None or abs(pacing[fee_id] - ratio) > 0.0001:
        bad += 1; print(f"MISMATCH pacing {fee_id}: python {pacing.get(fee_id)} vs dbt {ratio}")
dbt_total = con.sql("select sum(total_recognized_revenue) from marts.fct_revenue_employer_month where revenue_quarter='2026-Q2'").fetchone()[0]
print(f"dbt Q2 2026 recognized revenue:         {dbt_total:,.2f}")
print("RESULT:", "MATCH" if bad == 0 and abs(dbt_total - total) < Decimal("0.005") else f"{bad} MISMATCHES")
sys.exit(1 if bad else 0)
