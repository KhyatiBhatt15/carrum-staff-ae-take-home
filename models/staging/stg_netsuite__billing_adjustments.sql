-- 1:1 with netsuite_billing_adjustments (exact duplicate rows are kept here and
-- removed in int_billing_adjustments__deduped). billing_month arrives as
-- YYYY-MM, YYYY-M or MM/YYYY and is normalized to the first day of the month.
with source as (
    select * from {{ source('netsuite', 'netsuite_billing_adjustments') }}
)

select
    md5(concat_ws('|',
        coalesce(memo_id, '<null>'), coalesce(program_id, '<null>'), coalesce(billing_month, '<null>'),
        coalesce(adjustment_usd, '<null>'), coalesce(reason, '<null>'), coalesce(posted_date, '<null>')
    ))                                                  as adjustment_row_hash,
    trim(memo_id)                                       as memo_id,
    nullif(trim(program_id), '')                        as program_id,
    billing_month                                       as billing_month_raw,
    {{ parse_flexible_month('billing_month') }}         as billing_month,
    {{ month_format_label('billing_month') }}           as billing_month_format,
    cast(try_cast(adjustment_usd as double) as decimal(18, 2)) as adjustment_usd,
    lower(trim(reason))                                 as reason,
    {{ parse_flexible_date('posted_date') }}            as posted_date
from source
