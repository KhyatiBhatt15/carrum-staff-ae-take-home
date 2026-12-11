-- 2a. Recognized revenue by employer and month, Q2 2026 (April-June).
-- One row per employer per month, plus a Q2 total row per employer and a grand total.
-- Reads only marts. All business rules live in the models.
with q2 as (
    select *
    from {{ ref('fct_revenue_employer_month') }}
    where revenue_quarter = '2026-Q2'
),

monthly as (
    select
        employer_name,
        employer_id,
        strftime(revenue_month, '%Y-%m')  as period,
        1                                 as sort_order,
        completed_episodes,
        case_revenue_gross,
        case_revenue_discount,
        case_revenue_net,
        platform_fee_net,
        adjustments,
        total_recognized_revenue
    from q2
),

employer_quarter as (
    select
        employer_name,
        employer_id,
        'Q2 2026 total'                   as period,
        2                                 as sort_order,
        sum(completed_episodes),
        sum(case_revenue_gross),
        sum(case_revenue_discount),
        sum(case_revenue_net),
        sum(platform_fee_net),
        sum(adjustments),
        sum(total_recognized_revenue)
    from q2
    group by employer_name, employer_id
),

grand_total as (
    select
        'ALL EMPLOYERS'                   as employer_name,
        null                              as employer_id,
        'Q2 2026 total'                   as period,
        3                                 as sort_order,
        sum(completed_episodes),
        sum(case_revenue_gross),
        sum(case_revenue_discount),
        sum(case_revenue_net),
        sum(platform_fee_net),
        sum(adjustments),
        sum(total_recognized_revenue)
    from q2
)

select
    employer_name, employer_id, period, completed_episodes,
    case_revenue_gross, case_revenue_discount, case_revenue_net,
    platform_fee_net, adjustments, total_recognized_revenue
from (
    select * from monthly
    union all select * from employer_quarter
    union all select * from grand_total
)
order by sort_order = 3, employer_name, sort_order, period
