-- ERROR. Business rule: an episode's current status is its MOST RECENT record. The status in
-- fct_episodes must come from the record with the max record_updated_at for that episode
-- (within the optional status_knowledge_cutoff).
{% set cutoff = var('status_knowledge_cutoff') %}
with latest as (
    select episode_id, max(record_updated_at) as max_ts
    from {{ ref('stg_care_platform__episode_events') }}
    {% if cutoff %} where record_updated_at <= cast('{{ cutoff }}' as timestamp) {% endif %}
    group by episode_id
)
select e.episode_id, e.current_status_at, l.max_ts
from {{ ref('fct_episodes') }} e
join latest l on e.episode_id = l.episode_id
where e.current_status_at <> l.max_ts
