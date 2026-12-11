-- 2a companion. Revenue items in Q2 2026 that are NOT in the recognized number, and why.
-- Finance should see these next to the headline so the total is defensible.
select
    revenue_component,
    exclusion_reason,
    source_fee_id,
    source_program_id,
    count(*)                 as line_items,
    sum(excluded_amount)     as excluded_net_amount
from {{ ref('fct_revenue_lines') }}
where revenue_quarter = '2026-Q2'
  and not is_recognized
group by all
order by revenue_component, exclusion_reason
