-- 2c. Data quality register: every issue found, with computed counts, dollar impact (2a) and pacing impact (2b).
select
    issue_code,
    source_system,
    issue,
    detection,
    records_affected,
    q2_revenue_impact_usd,
    impact_basis,
    pacing_impact,
    treatment,
    affects,
    dbt_test,
    test_severity,
    fix_belongs
from {{ ref('dq_issue_register') }}
order by issue_code
