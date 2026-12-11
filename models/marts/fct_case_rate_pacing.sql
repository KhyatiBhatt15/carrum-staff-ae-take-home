-- Grain: one row per CASE_RATE fee line (fee_id), measured as of var('as_of_date').
-- Business rule: pacing = completed episodes / (projected_episodes x share of the fee
-- line's effective window elapsed as of the as-of date).
--   elapsed_days  = days from effective_start through as_of_date (inclusive), clamped to [0, effective_days]
--   completed     = episodes currently COMPLETED, priced on this line (after remapping), with
--                   reporting date inside the window and on/before the as-of date. Test records
--                   and out-of-window episodes do not count. Episodes on a fee line with no
--                   program DO count toward that line's pacing (the line is real; the customer
--                   is unknown), but such lines are not ranked: there is no one to escalate to.
--   revenue_at_risk_to_date = max(expected - completed, 0) x net rate: revenue not earned
--                   to date versus projection, if the shortfall is never made up.
with fee_lines as (
    select * from {{ ref('dim_fee_lines') }}
    where fee_type = 'CASE_RATE'
),

episodes as (
    select * from {{ ref('fct_episodes') }}
),

completed as (
    select
        fee_id,
        count(*) as completed_episodes
    from episodes
    where is_completed
      and attribution_status in ('attributed', 'remapped_from_platform_fee_line', 'excluded_fee_line_without_program')
      and coalesce(surgery_date, reporting_month) <= {{ as_of_date() }}
    group by fee_id
),

windowed as (
    select
        f.*,
        {{ as_of_date() }}                                                 as as_of_date,
        greatest(0, least(f.effective_days,
            datediff('day', f.effective_start, {{ as_of_date() }}) + 1))   as elapsed_days,
        -- context: days in window during which the program was actually live
        greatest(0, least(f.effective_days,
            datediff('day', greatest(f.effective_start, coalesce(f.program_go_live_date, f.effective_start)),
                     {{ as_of_date() }}) + 1))                             as live_days_in_window,
        coalesce(c.completed_episodes, 0)                                  as completed_episodes
    from fee_lines f
    left join completed c on f.fee_id = c.fee_id
),

measured as (
    select
        *,
        elapsed_days / effective_days::double                              as elapsed_share,
        projected_episodes * elapsed_days / effective_days::double         as expected_episodes,
        projected_episodes * live_days_in_window / effective_days::double  as expected_episodes_since_go_live
    from windowed
)

select
    fee_id,
    program_id,
    program_name,
    service_line,
    employer_id,
    employer_name,
    has_program,
    as_of_date,
    effective_start,
    effective_end,
    effective_days,
    elapsed_days,
    round(elapsed_share, 4)                                                as elapsed_share,
    rate,
    discount_rate,
    net_rate,
    projected_episodes,
    completed_episodes,
    round(expected_episodes, 2)                                            as expected_episodes,
    round(expected_episodes - completed_episodes, 2)                       as episode_shortfall,
    case when expected_episodes > 0
         then round(completed_episodes / expected_episodes, 4) end         as pacing_ratio,
    cast(round(greatest(expected_episodes - completed_episodes, 0) * net_rate, 2) as decimal(18, 2))
                                                                           as revenue_at_risk_to_date,
    -- Run-rate view: if the line keeps its current pace for the rest of its window.
    case when elapsed_share > 0
         then round(completed_episodes / elapsed_share, 1) end             as projected_full_term_episodes_at_current_pace,
    cast(case when elapsed_share > 0
         then round(greatest(projected_episodes - completed_episodes / elapsed_share, 0) * net_rate, 2)
         end as decimal(18, 2))                                            as projected_full_term_revenue_shortfall,
    program_go_live_date,
    starts_before_program_go_live,
    round(expected_episodes_since_go_live, 2)                              as expected_episodes_since_go_live,
    case when expected_episodes_since_go_live > 0
         then round(completed_episodes / expected_episodes_since_go_live, 4) end as pacing_ratio_since_go_live,
    expected_episodes < {{ var('low_volume_expected_threshold') }}         as is_low_volume,
    -- Window over by the as-of date: the shortfall is final (already lost), not recoverable.
    effective_end <= as_of_date                                            as is_window_closed,
    case
        when expected_episodes <= 0 then 'not_started'
        when completed_episodes / expected_episodes < 0.75 then 'behind'
        when completed_episodes / expected_episodes < 0.90 then 'watch'
        else 'on_track'
    end                                                                    as pacing_status,
    case when has_program and expected_episodes > 0 then
        rank() over (
            order by case when has_program and expected_episodes > 0
                          then completed_episodes / expected_episodes end asc nulls last
        )
    end                                                                    as pacing_rank_worst_first
from measured
