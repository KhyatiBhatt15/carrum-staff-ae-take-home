-- Grain: one row per episode_id.
-- Business rule: the current status of an episode is its most recent record
-- (max record_updated_at). Optional var status_knowledge_cutoff restricts the log to
-- records known at a point in time (used to size the "records after extract date" issue).
-- No tie-break is needed: (episode_id, record_updated_at) is unique in
-- int_episode_events__deduped, enforced by an error-level test there. Two different records for
-- one episode at the same moment fail the build before this model runs, so "most recent record"
-- is never ambiguous. Do not relax that test without adding a tie-break here.
{% set cutoff = var('status_knowledge_cutoff') %}

with events as (
    select *
    from {{ ref('int_episode_events__deduped') }}
    {% if cutoff %}
    where record_updated_at <= cast('{{ cutoff }}' as timestamp)
    {% endif %}
),

ranked as (
    select
        *,
        row_number() over (
            partition by episode_id
            order by record_updated_at desc
        ) as recency_rank
    from events
),

history as (
    select
        episode_id,
        count(*)                                               as status_record_count,
        sum(source_row_count) - count(*)                       as exact_duplicate_rows_removed,
        min(record_updated_at)                                 as first_record_at,
        bool_or(episode_status = 'COMPLETED')                  as was_ever_completed,
        max(case when episode_status = 'COMPLETED' then record_updated_at end) as last_completed_record_at,
        bool_or(is_after_extract_date)                         as has_record_after_extract_date,
        string_agg(episode_status, ' > ' order by record_updated_at) as status_history
    from events
    group by episode_id
)

select
    r.episode_id,
    r.member_id,
    r.fee_id,
    r.procedure_category,
    r.provider_id,
    r.surgery_date,
    r.surgery_date_raw,
    r.surgery_date_format,
    r.invoice_month,
    r.episode_status                                   as current_status,
    r.record_updated_at                                as current_status_at,
    r.is_test_record,
    h.status_record_count,
    h.exact_duplicate_rows_removed,
    h.first_record_at,
    h.was_ever_completed,
    h.last_completed_record_at,
    (h.was_ever_completed and r.episode_status = 'CANCELLED') as is_completed_then_cancelled,
    h.has_record_after_extract_date,
    h.status_history
from ranked r
join history h on r.episode_id = h.episode_id
where r.recency_rank = 1
