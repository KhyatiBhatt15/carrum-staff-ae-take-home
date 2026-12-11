-- Grain: one row per memo_id.
-- Removes exact duplicate NetSuite rows (same memo, program, month, amount, reason,
-- posted date: CM-10491 appears twice). Amounts are kept exactly as posted in the GL,
-- including positive-signed "credits" (flagged, not flipped: the ledger is the system of
-- record and a sign change is Finance's call, not the model's).
select
    *,
    count(*) over (partition by adjustment_row_hash)   as source_row_count,
    (reason like '%credit%' and adjustment_usd > 0)     as is_positive_credit
from {{ ref('stg_netsuite__billing_adjustments') }}
qualify row_number() over (partition by adjustment_row_hash order by adjustment_row_hash) = 1
