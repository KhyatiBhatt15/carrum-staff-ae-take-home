-- Grain: one row per employer per revenue month (employer_id, revenue_month).
-- RECOGNIZED revenue only, rolled up from all programs of all Salesforce accounts that
-- belong to the employer (ultimate parent). This is the CFO-level revenue table.
with program_month as (
    select * from {{ ref('fct_revenue_program_month') }}
)

select
    cast(employer_id as varchar)                              as employer_id,
    cast(any_value(employer_name) as varchar)                 as employer_name,
    cast(revenue_month as date)                               as revenue_month,
    cast({{ quarter_label('revenue_month') }} as varchar)     as revenue_quarter,
    cast(count(distinct program_id) as integer)               as program_count,
    cast(sum(completed_episodes) as integer)                  as completed_episodes,
    cast(sum(case_revenue_gross) as decimal(18, 2))           as case_revenue_gross,
    cast(sum(case_revenue_discount) as decimal(18, 2))        as case_revenue_discount,
    cast(sum(case_revenue_net) as decimal(18, 2))             as case_revenue_net,
    cast(sum(platform_fee_gross) as decimal(18, 2))           as platform_fee_gross,
    cast(sum(platform_fee_discount) as decimal(18, 2))        as platform_fee_discount,
    cast(sum(platform_fee_net) as decimal(18, 2))             as platform_fee_net,
    cast(sum(adjustments) as decimal(18, 2))                  as adjustments,
    cast(sum(total_recognized_revenue) as decimal(18, 2))     as total_recognized_revenue
from program_month
group by employer_id, revenue_month
