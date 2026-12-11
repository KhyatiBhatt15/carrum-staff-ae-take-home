-- Grain: one row per fact (fact_key). Key facts about this build that every answer should cite:
-- as-of date, extract date, data coverage, totals. Read this first.
with ep as (select * from {{ ref('fct_episodes') }}),
     rev as (select * from {{ ref('fct_revenue_employer_month') }})
select 'as_of_date' as fact_key, '{{ var("as_of_date") }}' as fact_value,
       'Pacing / elapsed-contract measurements are as of this date (dbt var as_of_date).' as note
union all select 'extract_date', '{{ var("extract_date") }}',
       'Care platform extract date. 93 status rows are stamped after it (dq_issue_register E03).'
union all select 'status_knowledge_cutoff', coalesce({{ "'" ~ var("status_knowledge_cutoff") ~ "'" if var("status_knowledge_cutoff") else "null" }}, 'none (latest record wins)'),
       'If set, episode status is taken as known at this timestamp.'
union all select 'surgery_date_min', (select min(surgery_date)::varchar from ep), 'Earliest surgery date in the extract.'
union all select 'surgery_date_max', (select max(surgery_date)::varchar from ep), 'Latest surgery date (future dates are SCHEDULED only).'
union all select 'complete_revenue_months', '2026-01 through 2026-06',
       'Months with complete actuals. July 2026 onward is incomplete: do not report it as actual revenue.'
union all select 'episodes_total', (select count(*)::varchar from ep), 'Distinct episodes in the extract (including test and excluded).'
union all select 'employers_total', (select count(*)::varchar from {{ ref('dim_employers') }}), 'Employers after rolling accounts up to the ultimate parent.'
union all select 'q2_2026_total_recognized_revenue',
       (select sum(total_recognized_revenue)::varchar from rev where revenue_quarter = '2026-Q2'),
       'Q2 2026 (Apr-Jun) recognized revenue, all employers. Source: marts.fct_revenue_employer_month.'
union all select 'currency', 'USD', 'All amounts are US dollars, rounded to cents.'
union all select 'built_at', strftime(now(), '%Y-%m-%d %H:%M:%S'), 'When dbt built this table.'
