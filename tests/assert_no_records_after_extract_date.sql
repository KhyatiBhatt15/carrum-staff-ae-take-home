{{ config(severity = 'warn') }}
-- WARN. Status records stamped after the stated extract date. Handled (latest record wins,
-- per the business rule; impact sized in dq_issue_register E03) but upstream must explain it.
select episode_id, episode_status, record_updated_at
from {{ ref('stg_care_platform__episode_events') }}
where is_after_extract_date
