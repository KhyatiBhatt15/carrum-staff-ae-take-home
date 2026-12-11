-- ERROR. An adjustment whose billing_month cannot be parsed would drop out of every month.
select memo_id, billing_month_raw
from {{ ref('stg_netsuite__billing_adjustments') }}
where billing_month is null
