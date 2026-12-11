-- Grain: one row per revenue line item (revenue_line_id): one per COMPLETED episode,
-- one per platform-fee line per effective month, one per NetSuite adjustment memo.
-- The atomic revenue fact. Recognized AND excluded lines are both here
-- (is_recognized / exclusion_reason) so every dollar reconciles to source.
with lines as (
    select * from {{ ref('int_revenue_lines') }}
),

programs as (
    select * from {{ ref('dim_programs') }}
)

select
    l.revenue_line_id,
    l.revenue_component,
    l.source_record_id,
    l.fee_id,
    l.source_fee_id,
    l.program_id,
    l.source_program_id,
    p.program_name,
    p.employer_id,
    p.employer_name,
    l.revenue_month,
    {{ quarter_label('l.revenue_month') }}  as revenue_quarter,
    l.gross_amount,
    l.discount_amount,
    l.net_amount,
    l.is_recognized,
    l.exclusion_reason,
    cast(case when l.is_recognized then l.net_amount else 0 end as decimal(18, 2)) as recognized_amount,
    cast(case when l.is_recognized then 0 else l.net_amount end as decimal(18, 2)) as excluded_amount
from lines l
left join programs p on l.program_id = p.program_id
