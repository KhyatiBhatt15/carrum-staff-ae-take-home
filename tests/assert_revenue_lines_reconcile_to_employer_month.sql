-- ERROR. Reconciliation: recognized revenue in the atomic fact (fct_revenue_lines) must equal
-- the employer-month mart, per month and component. A difference means revenue was lost or
-- duplicated by a join or roll-up (e.g. a program with no employer).
with lines as (
    select revenue_month,
           sum(recognized_amount) filter (where revenue_component = 'case_rate')    as case_net,
           sum(recognized_amount) filter (where revenue_component = 'platform_fee') as platform_net,
           sum(recognized_amount) filter (where revenue_component = 'adjustment')   as adjustments,
           sum(recognized_amount)                                                   as total
    from {{ ref('fct_revenue_lines') }}
    where is_recognized
    group by revenue_month
),
mart as (
    select revenue_month,
           sum(case_revenue_net) as case_net, sum(platform_fee_net) as platform_net,
           sum(adjustments) as adjustments, sum(total_recognized_revenue) as total
    from {{ ref('fct_revenue_employer_month') }}
    group by revenue_month
)
select coalesce(l.revenue_month, m.revenue_month) as revenue_month,
       l.total as lines_total, m.total as mart_total
from lines l
full outer join mart m on l.revenue_month = m.revenue_month
where abs(coalesce(l.case_net, 0)     - coalesce(m.case_net, 0))     > 0.005
   or abs(coalesce(l.platform_net, 0) - coalesce(m.platform_net, 0)) > 0.005
   or abs(coalesce(l.adjustments, 0)  - coalesce(m.adjustments, 0))  > 0.005
   or abs(coalesce(l.total, 0)        - coalesce(m.total, 0))        > 0.005
   or (select count(*) from {{ ref('fct_revenue_lines') }} where is_recognized and employer_id is null) > 0
