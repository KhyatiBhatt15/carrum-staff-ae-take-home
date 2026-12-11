-- Grain: one row per employer (ultimate parent account). This is the "one employer = one line"
-- entity Finance reports on.
with rollup as (
    select * from {{ ref('int_accounts__employer_rollup') }}
)

select
    employer_id,
    any_value(employer_name)                                   as employer_name,
    any_value(employer_industry)                               as industry,
    any_value(employer_funding_type)                           as funding_type,
    count(*)                                                   as salesforce_account_count,
    string_agg(account_id, ', ' order by account_id)           as salesforce_account_ids,
    string_agg(account_name, ' | ' order by account_id)        as salesforce_account_names,
    bool_or(has_orphan_parent_reference)                       as has_orphan_parent_reference,
    bool_or(is_name_duplicate_of_employer)                     as has_duplicate_named_account
from rollup
group by employer_id
