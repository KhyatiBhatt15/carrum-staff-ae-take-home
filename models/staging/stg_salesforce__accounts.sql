-- 1:1 with salesforce_accounts. Trims, normalizes blanks to null.
select
    trim(account_id)                                   as account_id,
    trim(account_name)                                 as account_name,
    lower(regexp_replace(trim(account_name), '\s+', ' ', 'g')) as account_name_normalized,
    nullif(trim(parent_account_id), '')                as parent_account_id,
    nullif(trim(industry), '')                         as industry,
    nullif(trim(funding_type), '')                     as funding_type
from {{ source('salesforce', 'salesforce_accounts') }}
