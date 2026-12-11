-- ERROR. The employer roll-up walks the Salesforce hierarchy top-down from the roots, so an
-- account caught in a parent loop (A -> B -> A) is never reached and would silently disappear,
-- taking its programs' revenue with it. Every staging account must appear in the roll-up.
select s.account_id
from {{ ref('stg_salesforce__accounts') }} s
left join {{ ref('int_accounts__employer_rollup') }} r on s.account_id = r.account_id
where r.account_id is null
