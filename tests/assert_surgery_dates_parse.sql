-- ERROR. A surgery_date in a format we do not recognize would silently move revenue out of
-- its month. Known formats (ISO, MM/DD/YYYY) are handled; anything new must fail the build.
select episode_id, surgery_date_raw
from {{ ref('stg_care_platform__episode_events') }}
where surgery_date_format = 'unparseable'
