-- Grain: one row per distinct episode status record.
-- Removes exact duplicate rows (every column identical) from the care platform log.
select
    * ,
    count(*) over (partition by episode_event_hash) as source_row_count
from {{ ref('stg_care_platform__episode_events') }}
qualify row_number() over (partition by episode_event_hash order by episode_event_hash) = 1
