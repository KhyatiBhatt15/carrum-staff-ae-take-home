{{ config(severity = 'warn') }}
-- WARN. A memo whose reason says "credit" should reduce revenue. Positive ones are kept as
-- posted and surfaced here (dq_issue_register E22 sizes the effect of a sign error).
select memo_id, program_id, billing_month, adjustment_usd, reason
from {{ ref('int_billing_adjustments__deduped') }}
where is_positive_credit
