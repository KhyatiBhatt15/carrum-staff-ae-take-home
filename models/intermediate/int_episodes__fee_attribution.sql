-- Grain: one row per episode_id.
-- Attaches each episode (at its current status) to the contract fee line that prices it,
-- decides its reporting month, and decides whether its case revenue is recognized.
--
-- Decisions (see findings.md for magnitudes):
--   reporting_month   = month of surgery_date (business rule). If surgery_date is missing,
--                       fall back to invoice_month (agrees with the surgery month on 97% of
--                       completed episodes; mismatches are month-end surgeries only) and flag it.
--   PLATFORM_FEE id   = an episode keyed to a platform-fee line (FEE-403) is re-pointed to
--                       the program's CASE_RATE line effective on the surgery date, ONLY when
--                       exactly one such line exists. Otherwise it is excluded.
--   Outside window    = surgery before/after the fee line's effective window -> excluded
--                       (the contract term did not exist yet; not re-priced to another line).
--   No program        = fee line with blank program_id (FEE-390) -> excluded: no customer.
--   Unknown fee / test = FEE-999 / PRV-TEST / TEST- members -> excluded.
with episodes as (
    select * from {{ ref('int_episodes__current_status') }}
),

fee_lines as (
    select * from {{ ref('stg_contracts__fee_schedule') }}
),

with_source_line as (
    select
        e.*,
        coalesce(e.surgery_date, e.invoice_month)       as reporting_date,
        case
            when e.surgery_date is not null then 'surgery_date'
            when e.invoice_month is not null then 'invoice_month_fallback'
            else 'none'
        end                                             as reporting_month_source,
        f.fee_type                                      as source_fee_type,
        f.program_id                                    as source_fee_program_id
    from episodes e
    left join fee_lines f on e.fee_id = f.fee_id
),

remap_candidates as (
    select
        s.episode_id,
        c.fee_id                                        as candidate_fee_id,
        count(*) over (partition by s.episode_id)       as candidate_count
    from with_source_line s
    join fee_lines c
      on c.program_id = s.source_fee_program_id
     and c.fee_type = 'CASE_RATE'
     and s.reporting_date between c.effective_start and c.effective_end
    where s.source_fee_type = 'PLATFORM_FEE'
),

resolved as (
    select
        s.*,
        case
            when s.source_fee_type = 'PLATFORM_FEE' then rc.candidate_fee_id
            else s.fee_id
        end                                             as resolved_fee_id
    from with_source_line s
    left join remap_candidates rc
      on s.episode_id = rc.episode_id and rc.candidate_count = 1
),

priced as (
    select
        r.*,
        f.program_id,
        f.rate                                          as case_rate,
        f.discount_rate,
        f.effective_start                               as fee_effective_start,
        f.effective_end                                 as fee_effective_end,
        case
            when r.is_test_record                       then 'excluded_test_record'
            when r.source_fee_type is null              then 'excluded_unknown_fee_line'
            when r.source_fee_type = 'PLATFORM_FEE' and r.resolved_fee_id is null
                                                        then 'excluded_platform_fee_line_unresolvable'
            when f.program_id is null                   then 'excluded_fee_line_without_program'
            when r.reporting_date is null               then 'excluded_no_reporting_date'
            when r.reporting_date not between f.effective_start and f.effective_end
                                                        then 'excluded_outside_fee_window'
            when r.source_fee_type = 'PLATFORM_FEE'     then 'remapped_from_platform_fee_line'
            else 'attributed'
        end                                             as attribution_status
    from resolved r
    left join fee_lines f on r.resolved_fee_id = f.fee_id
)

select
    episode_id,
    member_id,
    fee_id                                              as source_fee_id,
    resolved_fee_id                                     as fee_id,
    program_id,
    procedure_category,
    provider_id,
    surgery_date,
    surgery_date_raw,
    surgery_date_format,
    invoice_month,
    cast(date_trunc('month', reporting_date) as date)   as reporting_month,
    reporting_month_source,
    current_status,
    current_status_at,
    current_status = 'COMPLETED'                        as is_completed,
    attribution_status,
    attribution_status in ('attributed', 'remapped_from_platform_fee_line')
                                                        as is_attributable,
    (current_status = 'COMPLETED'
        and attribution_status in ('attributed', 'remapped_from_platform_fee_line'))
                                                        as is_case_revenue_recognized,
    case_rate,
    discount_rate,
    fee_effective_start,
    fee_effective_end,
    -- Amounts at stake for a COMPLETED episode, whether or not recognized
    -- (so excluded revenue can be sized). Zero for non-completed episodes.
    cast(case when current_status = 'COMPLETED' then case_rate else 0 end as decimal(18, 2))
                                                        as case_revenue_gross,
    cast(case when current_status = 'COMPLETED' then round(case_rate * discount_rate, 2) else 0 end as decimal(18, 2))
                                                        as case_revenue_discount,
    cast(case when current_status = 'COMPLETED' then case_rate - round(case_rate * discount_rate, 2) else 0 end as decimal(18, 2))
                                                        as case_revenue_net,
    is_test_record,
    status_record_count,
    exact_duplicate_rows_removed,
    was_ever_completed,
    is_completed_then_cancelled,
    has_record_after_extract_date,
    status_history
from priced
