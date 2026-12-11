-- ERROR. Pacing rule: expected = projected_episodes x elapsed_days / effective_days, with
-- elapsed share in [0, 1]; ratio = completed / expected; revenue at risk is never negative.
select *
from {{ ref('fct_case_rate_pacing') }}
where elapsed_share < 0 or elapsed_share > 1
   or abs(expected_episodes - projected_episodes * elapsed_days / effective_days::double) > 0.01
   or (expected_episodes > 0 and abs(pacing_ratio - completed_episodes / expected_episodes) > 0.001)
   or revenue_at_risk_to_date < 0
   or as_of_date <> cast('{{ var("as_of_date") }}' as date)
