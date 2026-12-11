{% docs fct_case_rate_pacing %}
Utilization / pacing. GRAIN: one row per CASE_RATE fee line (fee_id), measured as of as_of_date
(dbt var, 2026-06-30). "Under-utilizing", "behind on volume" and "pacing" all mean this table.
Owner group: client_success.

The business rule: pacing compares completed episodes to projected_episodes, pro-rated to the share
of the fee line's effective window elapsed as of the as-of date.
- elapsed_days = days from effective_start through as_of_date, inclusive, clamped to the window.
- elapsed_share = elapsed_days / effective_days.
- expected_episodes = projected_episodes x elapsed_share.
- completed_episodes = episodes currently COMPLETED, priced on this line (after remapping), with a
  reporting date inside the window and on or before the as-of date. Test records and out-of-window
  episodes do not count.
- pacing_ratio = completed_episodes / expected_episodes (1.0 = exactly on projection).
- revenue_at_risk_to_date = max(expected - completed, 0) x net rate. This is the shortfall to date
  if it is never made up. It is not a forecast.
- projected_full_term_* = what the full window yields if the current pace continues (context only).

pacing_status bands: behind < 0.75 <= watch < 0.90 <= on_track; not_started if nothing is expected
yet. is_low_volume flags lines expecting fewer than var low_volume_expected_threshold episodes,
where one episode moves the ratio a lot.

Rank 1 = worst pacing among lines that belong to a program. FEE-390 has no program: its episodes
count toward its own pacing, but it is not ranked because there is nobody to escalate to.
pacing_ratio_since_go_live re-measures from the program's go-live date for lines whose window
started before go-live (Harrow FEE-311). Use it as context, not as the headline ratio.

Guarded by assert_pacing_math (error).
{% enddocs %}
