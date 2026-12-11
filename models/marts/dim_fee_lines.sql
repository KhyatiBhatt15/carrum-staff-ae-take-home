-- Grain: one row per contract fee line (fee_id).
with fees as (
    select * from {{ ref('stg_contracts__fee_schedule') }}
),

programs as (
    select * from {{ ref('dim_programs') }}
)

select
    f.fee_id,
    f.fee_type,
    f.program_id,
    p.program_name,
    p.service_line,
    p.employer_id,
    p.employer_name,
    f.rate,
    f.discount_pct_raw,
    f.discount_rate,
    f.discount_entry_format,
    cast(f.rate - round(f.rate * f.discount_rate, 2) as decimal(18, 2)) as net_rate,
    f.projected_episodes,
    f.effective_start,
    f.effective_end,
    f.effective_days,
    p.go_live_date                              as program_go_live_date,
    f.program_id is not null                    as has_program,
    coalesce(f.effective_start < p.go_live_date, false) as starts_before_program_go_live
from fees f
left join programs p on f.program_id = p.program_id
