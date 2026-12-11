-- ERROR. Every COMPLETED, attributable episode must have a reporting month (surgery_date, or
-- the invoice_month fallback). Otherwise its revenue is in no month at all.
select episode_id
from {{ ref('fct_episodes') }}
where is_completed and is_attributable and reporting_month is null
