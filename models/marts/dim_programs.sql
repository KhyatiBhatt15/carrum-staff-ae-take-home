-- Grain: one row per Salesforce program, with its owning account and rolled-up employer.
with programs as (
    select * from {{ ref('stg_salesforce__programs') }}
),

accounts as (
    select * from {{ ref('int_accounts__employer_rollup') }}
)

select
    p.program_id,
    p.program_name,
    p.service_line,
    p.tpa_name,
    p.go_live_date,
    p.term_end_date,
    p.account_id,
    a.account_name,
    a.employer_id,
    a.employer_name
from programs p
left join accounts a on p.account_id = a.account_id
