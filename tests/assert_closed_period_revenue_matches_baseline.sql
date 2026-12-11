-- ERROR. Change control for locked periods. Recognized revenue per employer-month for every
-- month listed in seeds/approved_revenue_baseline.csv must match the locked figure. The baseline
-- was generated from this build and is pending Controller sign-off (not yet Finance-approved).
-- If a logic change moves a closed number, this fails; the PR must update the baseline seed
-- (visible to the reviewer and Finance) to pass. The number cannot change silently.
select b.employer_id, b.revenue_month, b.approved_total_recognized_revenue,
       m.total_recognized_revenue as current_total
from {{ ref('approved_revenue_baseline') }} b
left join {{ ref('fct_revenue_employer_month') }} m
  on b.employer_id = m.employer_id and b.revenue_month = m.revenue_month
where m.total_recognized_revenue is null
   or abs(m.total_recognized_revenue - b.approved_total_recognized_revenue) > 0.005
