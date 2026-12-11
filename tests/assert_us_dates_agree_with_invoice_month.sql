-- ERROR. We parse slash dates as MM/DD/YYYY (not DD/MM). This holds only while every such
-- COMPLETED row's month agrees with invoice_month (allowing the month-end +1 pattern).
select episode_id, surgery_date_raw, surgery_date, invoice_month
from {{ ref('stg_care_platform__episode_events') }}
where surgery_date_format = 'us_mdy'
  and invoice_month is not null
  and invoice_month not in (date_trunc('month', surgery_date), date_trunc('month', surgery_date) + interval 1 month)
