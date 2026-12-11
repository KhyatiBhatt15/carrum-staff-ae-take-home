-- ERROR. Business rule: case revenue is recognized only for episodes whose CURRENT status is
-- COMPLETED, priced on a CASE_RATE line that belongs to a program, with the reporting date
-- inside the line's effective window, at exactly rate x (1 - discount).
select e.episode_id, e.current_status, e.fee_id, f.fee_type, e.recognized_case_revenue
from {{ ref('fct_episodes') }} e
left join {{ ref('dim_fee_lines') }} f on e.fee_id = f.fee_id
where e.recognized_case_revenue <> 0
  and (
        e.current_status <> 'COMPLETED'
     or e.is_test_record
     or f.fee_type is distinct from 'CASE_RATE'
     or f.program_id is null
     or e.reporting_month is null
     or coalesce(e.surgery_date, e.reporting_month) not between f.effective_start and f.effective_end
     or abs(e.recognized_case_revenue - (f.rate - round(f.rate * f.discount_rate, 2))) > 0.005
  )
