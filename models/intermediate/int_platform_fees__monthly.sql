-- Grain: one row per PLATFORM_FEE line per calendar month it is effective.
-- Business rule: the full monthly rate is recognized for each calendar month the fee
-- line is effective (any day of the month in the window counts as the full month;
-- every line in this extract starts on the 1st and ends on a month-end, so no
-- partial months actually occur). Not a function of episodes. Discount applies.
with fee_lines as (
    select * from {{ ref('stg_contracts__fee_schedule') }}
    where fee_type = 'PLATFORM_FEE'
),

months as (
    select
        f.*,
        cast(m.revenue_month as date) as revenue_month
    from fee_lines f
    cross join lateral (
        select unnest(generate_series(
            date_trunc('month', f.effective_start)::timestamp,
            date_trunc('month', f.effective_end)::timestamp,
            interval 1 month
        )) as revenue_month
    ) m
)

select
    fee_id || ':' || strftime(revenue_month, '%Y-%m')   as platform_fee_month_id,
    fee_id,
    program_id,
    revenue_month,
    rate                                                as platform_fee_gross,
    cast(round(rate * discount_rate, 2) as decimal(18, 2)) as platform_fee_discount,
    cast(rate - round(rate * discount_rate, 2) as decimal(18, 2)) as platform_fee_net,
    discount_rate,
    effective_start,
    effective_end
from months
