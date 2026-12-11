-- ERROR. Every distinct episode_id in the raw extract appears exactly once in fct_episodes
-- (no episode silently dropped by a join or filter). In point-in-time mode
-- (var status_knowledge_cutoff set), only episodes with a record known by the cutoff count.
{% set cutoff = var('status_knowledge_cutoff') %}
with src as (
    select count(distinct episode_id) as n
    from {{ ref('stg_care_platform__episode_events') }}
    {% if cutoff %} where record_updated_at <= cast('{{ cutoff }}' as timestamp) {% endif %}
),
fct as (select count(*) as n, count(distinct episode_id) as nd from {{ ref('fct_episodes') }})
select src.n as source_episodes, fct.n as fact_rows, fct.nd as fact_distinct
from src, fct
where src.n <> fct.n or fct.n <> fct.nd
