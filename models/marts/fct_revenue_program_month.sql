-- Grain: one row per program per revenue month (program_id, revenue_month).
-- RECOGNIZED revenue only. Components: case revenue (completed episodes x rate, less
-- discount), platform fees (less discount), NetSuite adjustments (added after discount).
with lines as (
    select * from {{ ref('fct_revenue_lines') }}
    where is_recognized
)

select
    program_id,
    any_value(program_name)                                                         as program_name,
    any_value(employer_id)                                                          as employer_id,
    any_value(employer_name)                                                        as employer_name,
    revenue_month,
    {{ quarter_label('revenue_month') }}                                            as revenue_quarter,
    cast(count(*) filter (where revenue_component = 'case_rate') as integer)        as completed_episodes,
    cast(coalesce(sum(gross_amount)    filter (where revenue_component = 'case_rate'), 0) as decimal(18, 2))    as case_revenue_gross,
    cast(coalesce(sum(discount_amount) filter (where revenue_component = 'case_rate'), 0) as decimal(18, 2))    as case_revenue_discount,
    cast(coalesce(sum(net_amount)      filter (where revenue_component = 'case_rate'), 0) as decimal(18, 2))    as case_revenue_net,
    cast(coalesce(sum(gross_amount)    filter (where revenue_component = 'platform_fee'), 0) as decimal(18, 2)) as platform_fee_gross,
    cast(coalesce(sum(discount_amount) filter (where revenue_component = 'platform_fee'), 0) as decimal(18, 2)) as platform_fee_discount,
    cast(coalesce(sum(net_amount)      filter (where revenue_component = 'platform_fee'), 0) as decimal(18, 2)) as platform_fee_net,
    cast(coalesce(sum(net_amount)      filter (where revenue_component = 'adjustment'), 0) as decimal(18, 2))   as adjustments,
    cast(sum(net_amount) as decimal(18, 2))                                         as total_recognized_revenue
from lines
group by program_id, revenue_month
