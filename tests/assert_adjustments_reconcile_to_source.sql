-- ERROR. Every distinct NetSuite memo row must land in fct_revenue_lines exactly once, either
-- recognized or excluded, and the dollars must tie out to the deduplicated source.
with src as (
    select count(*) as n, sum(adjustment_usd) as amt
    from (select distinct * exclude (adjustment_row_hash) from {{ ref('stg_netsuite__billing_adjustments') }})
),
fct as (
    select count(*) as n, sum(net_amount) as amt
    from {{ ref('fct_revenue_lines') }}
    where revenue_component = 'adjustment'
)
select src.n as source_rows, fct.n as fact_rows, src.amt as source_amount, fct.amt as fact_amount
from src, fct
where src.n <> fct.n or abs(src.amt - fct.amt) > 0.005
