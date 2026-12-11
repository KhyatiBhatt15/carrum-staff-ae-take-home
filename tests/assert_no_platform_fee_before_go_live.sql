{{ config(severity = 'warn') }}
-- WARN. Platform fee recognized for a month before the program went live. Allowed by the
-- platform-fee rule (recognized for every effective month) but needs Finance confirmation.
select l.revenue_line_id, l.program_id, l.revenue_month, p.go_live_date, l.recognized_amount
from {{ ref('fct_revenue_lines') }} l
join {{ ref('dim_programs') }} p on l.program_id = p.program_id
where l.revenue_component = 'platform_fee' and l.is_recognized
  and l.revenue_month < date_trunc('month', p.go_live_date)
