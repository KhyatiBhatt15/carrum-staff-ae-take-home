{% docs int_episodes__fee_attribution %}
GRAIN: one row per episode_id, at its current status (from int_episodes__current_status).

What it does: attaches each episode to the contract fee line that prices it, picks its reporting
month, and decides whether its case revenue is recognized. This is where the case-rate business
rule is applied. Owner group: finance_revenue.

Reporting month. The month of surgery_date (business rule). If surgery_date is blank, it falls back
to invoice_month and reporting_month_source = 'invoice_month_fallback' records that.

Fee-line resolution, in order (first match wins; the result is attribution_status):
- excluded_test_record: FEE-999 / PRV-TEST / TEST- members. Not revenue.
- excluded_unknown_fee_line: fee_id not in the contract schedule.
- remapped_from_platform_fee_line: the episode points at a PLATFORM_FEE line (FEE-403). It is
  re-pointed to the program's CASE_RATE line effective on the reporting date, only when exactly one
  such line exists. source_fee_id keeps the original id.
- excluded_platform_fee_line_unresolvable: the same, but zero or several candidate lines.
- excluded_fee_line_without_program: the fee line has no program (FEE-390). There is no customer
  to recognize revenue against.
- excluded_no_reporting_date: neither surgery_date nor invoice_month is usable.
- excluded_outside_fee_window: the reporting date is outside the fee line's effective window
  (for example FEE-316 episodes before its start). Not re-priced onto another line.
- attributed: everything else.

is_case_revenue_recognized = current_status is COMPLETED and attribution_status is attributed or
remapped. Gross, discount and net amounts are filled for every COMPLETED episode, recognized or not,
so excluded revenue can be sized; they are 0 for episodes that are not completed.

Magnitudes for each exclusion are in marts.dq_issue_register. Guarded by
assert_recognized_case_revenue_rules (error) and the accepted_values test on attribution_status.
{% enddocs %}
