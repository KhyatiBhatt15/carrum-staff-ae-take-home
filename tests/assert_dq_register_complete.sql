-- ERROR. Every catalogued data-quality issue must have computed metrics.
select issue_code from {{ ref('dq_issue_register') }}
where records_affected is null or q2_revenue_impact_usd is null
