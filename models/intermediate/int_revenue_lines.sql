-- Grain: one row per revenue line item:
--   * one per COMPLETED episode (case rate),
--   * one per platform-fee line per effective month,
--   * one per (deduplicated) NetSuite adjustment memo.
-- Every line carries is_recognized and, when false, an exclusion_reason, so recognized
-- revenue + excluded revenue always reconciles back to the sources.
-- Lines for months AFTER the as-of month are not recognized ('not_yet_earned_after_as_of_date'):
-- platform-fee contract months from July 2026 on exist in the contract but are not actuals.
{% set as_of_month = "date_trunc('month', " ~ as_of_date() ~ ")" %}
with programs as (
    select program_id from {{ ref('stg_salesforce__programs') }}
),

case_lines as (
    select
        'case_rate:' || episode_id                  as revenue_line_id,
        'case_rate'                                 as revenue_component,
        episode_id                                  as source_record_id,
        fee_id,
        source_fee_id,
        program_id,
        program_id                                  as source_program_id,
        reporting_month                             as revenue_month,
        case_revenue_gross                          as gross_amount,
        case_revenue_discount                       as discount_amount,
        case_revenue_net                            as net_amount,
        is_case_revenue_recognized and reporting_month <= {{ as_of_month }} as is_recognized,
        case
            when not is_case_revenue_recognized then attribution_status
            when reporting_month > {{ as_of_month }} then 'not_yet_earned_after_as_of_date'
        end                                         as exclusion_reason
    from {{ ref('int_episodes__fee_attribution') }}
    where is_completed
),

platform_lines as (
    select
        'platform_fee:' || platform_fee_month_id    as revenue_line_id,
        'platform_fee'                              as revenue_component,
        platform_fee_month_id                       as source_record_id,
        fee_id,
        fee_id                                      as source_fee_id,
        program_id,
        program_id                                  as source_program_id,
        revenue_month,
        platform_fee_gross                          as gross_amount,
        platform_fee_discount                       as discount_amount,
        platform_fee_net                            as net_amount,
        program_id is not null and revenue_month <= {{ as_of_month }} as is_recognized,
        case
            when program_id is null then 'excluded_fee_line_without_program'
            when revenue_month > {{ as_of_month }} then 'not_yet_earned_after_as_of_date'
        end                                         as exclusion_reason
    from {{ ref('int_platform_fees__monthly') }}
),

adjustment_lines as (
    select
        'adjustment:' || a.memo_id                  as revenue_line_id,
        'adjustment'                                as revenue_component,
        a.memo_id                                   as source_record_id,
        cast(null as varchar)                       as fee_id,
        cast(null as varchar)                       as source_fee_id,
        case when p.program_id is not null then a.program_id end as program_id,
        a.program_id                                as source_program_id,
        a.billing_month                             as revenue_month,
        a.adjustment_usd                            as gross_amount,
        cast(0 as decimal(18, 2))                   as discount_amount,
        a.adjustment_usd                            as net_amount,
        (p.program_id is not null and a.billing_month is not null
            and a.billing_month <= {{ as_of_month }})  as is_recognized,
        case
            when p.program_id is null then 'excluded_unknown_program'
            when a.billing_month is null then 'excluded_unparseable_billing_month'
            when a.billing_month > {{ as_of_month }} then 'not_yet_earned_after_as_of_date'
        end                                         as exclusion_reason
    from {{ ref('int_billing_adjustments__deduped') }} a
    left join programs p on a.program_id = p.program_id
)

select * from case_lines
union all
select * from platform_lines
union all
select * from adjustment_lines
