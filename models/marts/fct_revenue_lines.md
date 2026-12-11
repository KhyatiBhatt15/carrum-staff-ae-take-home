{% docs fct_revenue_lines %}
Atomic revenue fact. GRAIN: one row per revenue line item (revenue_line_id): one per COMPLETED
episode ('case_rate'), one per platform-fee line per effective month ('platform_fee', including
future contract months), one per NetSuite memo ('adjustment'). Owner group: finance_revenue.

Contains recognized AND excluded lines. Use it to explain a number, to list excluded revenue
(is_recognized = false, see exclusion_reason), or for any cut not in the aggregate marts (by fee
line, by memo, by reason). For revenue totals by employer or month, use fct_revenue_employer_month
or fct_revenue_program_month, which are built from this table.

recognized_amount is net_amount when the line is recognized, else 0; excluded_amount is the
opposite. Summing recognized_amount for a quarter gives the same total as
fct_revenue_employer_month. Employer and program names come from dim_programs, so a line with no
known program has null employer columns; source_program_id and source_fee_id keep the raw ids.

Built from int_revenue_lines; see that model for the exclusion rules.
{% enddocs %}
