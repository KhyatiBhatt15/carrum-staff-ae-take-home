-- 2b. Case-rate fee lines pacing worst against projection as of 2026-06-30.
-- Pacing math lives in marts.fct_case_rate_pacing. Lines without a program (FEE-390) are
-- listed last and unranked: there is no employer to escalate to.
select
    pacing_rank_worst_first          as rank_worst_first,
    fee_id,
    employer_name,
    program_name,
    service_line,
    as_of_date,
    projected_episodes,
    round(elapsed_share, 3)          as elapsed_share,
    completed_episodes,
    expected_episodes,
    episode_shortfall,
    pacing_ratio,
    pacing_status,
    net_rate,
    revenue_at_risk_to_date,
    projected_full_term_revenue_shortfall,
    pacing_ratio_since_go_live,
    is_low_volume,
    is_window_closed,
    effective_end
from {{ ref('fct_case_rate_pacing') }}
order by pacing_rank_worst_first nulls last, fee_id
