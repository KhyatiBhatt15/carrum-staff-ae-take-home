{{ config(severity = 'warn') }}
-- WARN. An episode still SCHEDULED more than 14 days after its surgery date (as of the as-of
-- date) is probably a missed status update and would understate completed episodes/pacing.
select episode_id, fee_id, surgery_date, current_status_at
from {{ ref('fct_episodes') }}
where current_status in ('SCHEDULED', 'REFERRED')
  and surgery_date < cast('{{ var("as_of_date") }}' as date) - interval 14 day
