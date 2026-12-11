-- 1:1 with salesforce_programs.
select
    trim(program_id)                     as program_id,
    trim(account_id)                     as account_id,
    trim(program_name)                   as program_name,
    nullif(trim(service_line), '')       as service_line,
    nullif(trim(tpa_name), '')           as tpa_name,
    {{ parse_flexible_date('go_live_date') }}   as go_live_date,
    {{ parse_flexible_date('term_end_date') }}  as term_end_date
from {{ source('salesforce', 'salesforce_programs') }}
