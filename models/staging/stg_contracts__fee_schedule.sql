-- 1:1 with contract_fee_schedule.
-- discount_pct was hand-entered over several years in two conventions:
--   fractions (0.10 = 10%) and whole percents (5.0 = 5%, 12.0 = 12%).
-- Rule: a value > 1 is a whole percent and is divided by 100; a value <= 1 is a fraction.
-- No value in (0.5, 1] exists, so the rule is unambiguous on this data; the
-- discount_rate range test fails the build if a value lands outside [0, 0.5].
-- A blank discount_pct means "no discount" (0).
with source as (
    select * from {{ source('contracts', 'contract_fee_schedule') }}
),

typed as (
    select
        trim(fee_id)                                  as fee_id,
        nullif(trim(program_id), '')                  as program_id,
        upper(trim(fee_type))                         as fee_type,
        cast(try_cast(rate as double) as decimal(18, 2))            as rate,
        cast(round(try_cast(projected_episodes as double)) as integer) as projected_episodes,
        try_cast(discount_pct as double)              as discount_pct_raw,
        {{ parse_flexible_date('effective_start') }}  as effective_start,
        {{ parse_flexible_date('effective_end') }}    as effective_end
    from source
)

select
    fee_id,
    program_id,
    fee_type,
    rate,
    projected_episodes,
    discount_pct_raw,
    cast(case
        when discount_pct_raw is null then 0
        when discount_pct_raw > 1 then discount_pct_raw / 100.0
        else discount_pct_raw
    end as decimal(9, 6))                             as discount_rate,
    case
        when discount_pct_raw is null then 'blank_treated_as_zero'
        when discount_pct_raw > 1 then 'whole_percent_divided_by_100'
        else 'fraction'
    end                                               as discount_entry_format,
    effective_start,
    effective_end,
    datediff('day', effective_start, effective_end) + 1 as effective_days
from typed
