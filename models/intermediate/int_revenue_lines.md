{% docs int_revenue_lines %}
GRAIN: one row per revenue line item (revenue_line_id). Three components are stacked:
- case_rate: one row per COMPLETED episode (from int_episodes__fee_attribution).
- platform_fee: one row per platform-fee line per effective calendar month (from int_platform_fees__monthly).
- adjustment: one row per deduplicated NetSuite memo (from int_billing_adjustments__deduped).

What it does: puts every dollar that could be revenue into one list and marks each line
is_recognized true or false. When false, exclusion_reason says why. Nothing is dropped, so
recognized plus excluded always reconciles back to the sources. Owner group: finance_revenue.
Access is private: only revenue models may build on it, so the revenue definition lives in one place.

Exclusion reasons:
- any excluded attribution_status from int_episodes__fee_attribution (case lines);
- excluded_fee_line_without_program: platform fee on a line with no program (FEE-490);
- excluded_unknown_program: memo for a program not in Salesforce (PRG-299);
- excluded_unparseable_billing_month: memo month could not be parsed;
- not_yet_earned_after_as_of_date: the line's month is after the as-of month (var as_of_date).
  Platform-fee contract months from July 2026 on exist in the contract but are not actuals yet.

Adjustments are kept exactly as posted, with no discount and no sign changes: NetSuite is the system
of record. Guarded by assert_revenue_lines_reconcile_to_employer_month and
assert_adjustments_reconcile_to_source (both error).
{% enddocs %}
