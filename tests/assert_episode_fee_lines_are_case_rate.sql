{{ config(severity = 'warn') }}
-- WARN. Episodes keyed to a non-CASE_RATE fee line (re-pointed in the model when unambiguous).
select e.episode_id, e.source_fee_id, e.fee_id, e.attribution_status
from {{ ref('fct_episodes') }} e
join {{ ref('dim_fee_lines') }} f on e.source_fee_id = f.fee_id
where f.fee_type <> 'CASE_RATE'
