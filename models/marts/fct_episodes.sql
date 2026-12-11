-- Grain: one row per care episode (episode_id), at its CURRENT status
-- (most recent status record). Includes excluded/test episodes, flagged, so counts
-- can always be reconciled to the raw extract.
with episodes as (
    select * from {{ ref('int_episodes__fee_attribution') }}
),

programs as (
    select * from {{ ref('dim_programs') }}
)

select
    e.episode_id,
    e.member_id,
    p.employer_id,
    p.employer_name,
    e.program_id,
    p.program_name,
    p.service_line,
    e.fee_id,
    e.source_fee_id,
    e.procedure_category,
    e.provider_id,
    e.surgery_date,
    e.invoice_month,
    e.reporting_month,
    {{ quarter_label('e.reporting_month') }}    as reporting_quarter,
    e.reporting_month_source,
    e.current_status,
    e.current_status_at,
    e.is_completed,
    e.attribution_status,
    e.is_attributable,
    e.is_case_revenue_recognized,
    e.case_rate,
    e.discount_rate,
    e.case_revenue_gross,
    e.case_revenue_discount,
    e.case_revenue_net,
    cast(case when e.is_case_revenue_recognized then e.case_revenue_net else 0 end as decimal(18, 2))
                                                as recognized_case_revenue,
    e.is_test_record,
    e.surgery_date_format,
    e.status_record_count,
    e.exact_duplicate_rows_removed,
    e.was_ever_completed,
    e.is_completed_then_cancelled,
    e.has_record_after_extract_date,
    e.status_history
from episodes e
left join programs p on e.program_id = p.program_id
