{{ config(severity = 'warn') }}
-- WARN. Adjustments larger than 5x the median absolute memo. Included as posted (the GL is
-- the system of record) but should be confirmed by Finance before close.
with a as (select * from {{ ref('int_billing_adjustments__deduped') }})
select memo_id, program_id, billing_month, adjustment_usd, reason
from a
where abs(adjustment_usd) > 5 * (select median(abs(adjustment_usd)) from a)
