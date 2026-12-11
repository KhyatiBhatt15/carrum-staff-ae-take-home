-- 1:1 with care_platform_episodes: one row per status-change record, INCLUDING exact
-- duplicate rows (deduplicated in int_episode_events__deduped). Typing and flags only.
with source as (
    select * from {{ source('care_platform', 'care_platform_episodes') }}
)

select
    md5(concat_ws('|',
        coalesce(episode_id, '<null>'), coalesce(member_id, '<null>'), coalesce(fee_id, '<null>'),
        coalesce(procedure_category, '<null>'), coalesce(provider_id, '<null>'),
        coalesce(surgery_date, '<null>'), coalesce(episode_status, '<null>'),
        coalesce(invoice_month, '<null>'), coalesce(record_updated_at, '<null>')
    ))                                                  as episode_event_hash,
    trim(episode_id)                                    as episode_id,
    trim(member_id)                                     as member_id,
    trim(fee_id)                                        as fee_id,
    trim(procedure_category)                            as procedure_category,
    trim(provider_id)                                   as provider_id,
    surgery_date                                        as surgery_date_raw,
    {{ parse_flexible_date('surgery_date') }}           as surgery_date,
    {{ date_format_label('surgery_date') }}             as surgery_date_format,
    upper(trim(episode_status))                         as episode_status,
    invoice_month                                       as invoice_month_raw,
    {{ parse_flexible_month('invoice_month') }}         as invoice_month,
    try_cast(record_updated_at as timestamp)            as record_updated_at,
    try_cast(record_updated_at as timestamp)
        > cast('{{ var("extract_date") }}' as date) + interval 1 day
                                                        as is_after_extract_date,
    (trim(member_id) like 'TEST-%' or trim(provider_id) = 'PRV-TEST')
                                                        as is_test_record
from source
