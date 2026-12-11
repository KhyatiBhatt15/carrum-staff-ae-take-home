-- Grain: one row per known data-quality issue (issue_code).
-- Descriptive text comes from seeds/dq_issue_catalog.csv; the counts and dollar magnitudes
-- are COMPUTED here from the models, so they stay true if the extract changes.
-- q2_revenue_impact_usd is always measured on the quarter in var('dq_impact_quarter')
-- and its meaning is stated per row in impact_basis (sign convention: the amount by which
-- the recognized revenue total would CHANGE if the issue were handled the naive way,
-- unless the basis says otherwise). pacing_impact gives the 2b magnitude (pacing counts and ratios).
{% set q = var('dq_impact_quarter', '2026-Q2') %}

with
stg_ev   as (select * from {{ ref('stg_care_platform__episode_events') }}),
ev       as (select * from {{ ref('int_episode_events__deduped') }}),
ep       as (select *, case_rate - round(case_rate * discount_rate, 2) as net_rate
             from {{ ref('fct_episodes') }}),
lines    as (select * from {{ ref('fct_revenue_lines') }}),
fees     as (select * from {{ ref('dim_fee_lines') }}),
progs    as (select * from {{ ref('dim_programs') }}),
accts    as (select * from {{ ref('int_accounts__employer_rollup') }}),
stg_adj  as (select * from {{ ref('stg_netsuite__billing_adjustments') }}),
adj      as (select *, {{ quarter_label('billing_month') }} as billing_quarter
             from {{ ref('int_billing_adjustments__deduped') }}),
prog_q_rev as (
    select program_id, sum(recognized_amount) as rev
    from lines where revenue_quarter = '{{ q }}' group by program_id
),
status_at_extract as (
    select episode_id, episode_status
    from ev
    where record_updated_at < cast('{{ var("extract_date") }}' as date) + interval 1 day
    qualify row_number() over (partition by episode_id order by record_updated_at desc) = 1
),
-- Episodes exactly as fct_case_rate_pacing counts them (same filter as its "completed" CTE).
pace_ep as (
    select * from ep
    where is_completed
      and attribution_status in ('attributed', 'remapped_from_platform_fee_line', 'excluded_fee_line_without_program')
      and coalesce(surgery_date, reporting_month) <= {{ as_of_date() }}
),
pc as (select * from {{ ref('fct_case_rate_pacing') }}),

-- 2b magnitude: how each issue moves pacing (completed counts, ratios, revenue at risk).
-- Text is built from live numbers, so it stays true if the extract changes. Issues not listed
-- here do not change pacing (see the coalesce in the final select).
pacing_effects as (
    select 'E01' as issue_code,
        'Counting duplicate rows would add ' || coalesce(sum(d.source_row_count - 1), 0)::varchar
        || ' phantom completed episodes across ' || count(distinct p.fee_id)::varchar
        || ' case-rate lines, overstating their pacing ratios. As built, pacing counts distinct episodes: no effect.' as pacing_impact
    from ev d join pace_ep p on d.episode_id = p.episode_id
    where d.source_row_count > 1 and d.episode_status = 'COMPLETED'

    union all select 'E02',
        'Using "ever completed" would add ' || count(*)::varchar || ' completed episodes to pacing across '
        || count(distinct fee_id)::varchar || ' lines (' || coalesce(string_agg(distinct fee_id, ', ' order by fee_id), 'none')
        || '). As built, they count as not completed.'
    from ep
    where is_completed_then_cancelled
      and attribution_status in ('attributed', 'remapped_from_platform_fee_line', 'excluded_fee_line_without_program')
      and coalesce(surgery_date, reporting_month) <= {{ as_of_date() }}

    union all select 'E03',
        count(*) filter (where s.episode_status is distinct from 'COMPLETED')::varchar
        || ' completed episodes counted in pacing became COMPLETED only in records after the extract date, and '
        || (select count(*) from ep e join status_at_extract s2 on e.episode_id = s2.episode_id
             where s2.episode_status = 'COMPLETED' and not e.is_completed
               and e.attribution_status in ('attributed', 'remapped_from_platform_fee_line', 'excluded_fee_line_without_program')
               and coalesce(e.surgery_date, e.reporting_month) <= {{ as_of_date() }})::varchar
        || ' completed at the extract date were later reversed. Pacing uses the latest record (business rule).'
    from pace_ep p left join status_at_extract s on p.episode_id = s.episode_id

    union all select 'E04',
        'None as built: FEE-999 is not in the fee schedule, so there is no pacing line. The '
        || count(*) filter (where is_completed)::varchar || ' fake completions would only inflate episode totals.'
    from ep where is_test_record

    union all select 'E05',
        string_agg(pc.fee_id || ' pacing ' || printf('%.2f', pc.pacing_ratio) || ' with the ' || r.n::varchar
            || ' re-pointed episodes vs ' || printf('%.2f', (pc.completed_episodes - r.n) / pc.expected_episodes)
            || ' without them.', ' ')
    from (select fee_id, count(*) as n from pace_ep
           where attribution_status = 'remapped_from_platform_fee_line' group by fee_id) r
    join pc on r.fee_id = pc.fee_id

    union all select 'E06',
        string_agg(fee_id || ': ' || completed_episodes::varchar || ' completed of ' || printf('%.1f', expected_episodes)
            || ' expected (ratio ' || printf('%.2f', pacing_ratio) || '), not ranked (no customer).'
            || ' Counting only attributable episodes would show 0 completed (ratio 0.00) and rank it worst of all lines.', ' ')
    from pc where not has_program

    union all select 'E08',
        string_agg(pc.fee_id || ' pacing ' || printf('%.2f', pc.pacing_ratio) || ' (' || pc.completed_episodes::varchar
            || ' of ' || printf('%.2f', pc.expected_episodes) || ') excluding ' || x.n::varchar
            || ' completed surgeries dated before the line started; counted, it would be '
            || printf('%.2f', (pc.completed_episodes + x.n) / pc.expected_episodes) || '.', ' ')
    from (select fee_id, count(*) as n from ep
           where attribution_status = 'excluded_outside_fee_window' and is_completed
             and coalesce(surgery_date, reporting_month) <= {{ as_of_date() }}
           group by fee_id) x
    join pc on x.fee_id = pc.fee_id

    union all select 'E09',
        count(*)::varchar || ' completed episodes counted in pacing are dated by an MM/DD/YYYY surgery_date;'
        || ' a strict ISO parse would null those dates and drop or re-date them in pacing.'
    from pace_ep where surgery_date_format = 'us_mdy'

    union all select 'E10',
        count(*)::varchar || ' completed episodes counted in pacing have no surgery_date and are dated by invoice_month;'
        || ' without the fallback they would drop out of pacing.'
    from pace_ep where reporting_month_source = 'invoice_month_fallback'

    union all select 'E12',
        string_agg(f.fee_id || ' (' || f.fee_type || ', entered as ' || f.discount_pct_raw::varchar || '): net rate '
            || printf('%.2f', f.net_rate) || ' normalized vs ' || printf('%.2f', f.rate * (1 - f.discount_pct_raw))
            || ' if read literally'
            || case when pc.fee_id is not null
                    then '; revenue at risk ' || printf('%.2f', pc.revenue_at_risk_to_date) || ' vs '
                         || printf('%.2f', greatest(pc.expected_episodes - pc.completed_episodes, 0) * f.rate * (1 - f.discount_pct_raw))
                    else '' end, '; ')
        || '. Pacing ratios are unaffected (they count episodes, not dollars).'
    from fees f left join pc on f.fee_id = pc.fee_id
    where f.discount_entry_format = 'whole_percent_divided_by_100'

    union all select 'E13',
        'Pacing ratios unaffected. Revenue at risk on the ' || count(pc.fee_id)::varchar
        || ' blank-discount case-rate lines (' || printf('%.2f', coalesce(sum(pc.revenue_at_risk_to_date), 0))
        || ' in total) would fall 1% for each percentage point of real discount.'
    from fees f left join pc on f.fee_id = pc.fee_id
    where f.discount_entry_format = 'blank_treated_as_zero'

    union all select 'E17',
        string_agg(fee_id || ' pacing ' || printf('%.2f', pacing_ratio) || ' over the full window vs '
            || coalesce(printf('%.2f', pacing_ratio_since_go_live), 'n/a') || ' since go-live (ranked #'
            || coalesce(pacing_rank_worst_first::varchar, '-') || ' on the full-window ratio; not escalated for this reason).', ' ')
    from pc where starts_before_program_go_live
),

metrics as (
    select 'E01' as issue_code,
        (select count(*) from stg_ev) - (select count(*) from ev) as records_affected,
        (select coalesce(sum((d.source_row_count - 1) * ep.net_rate), 0)
           from ev d join ep on d.episode_id = ep.episode_id
          where d.source_row_count > 1 and d.episode_status = 'COMPLETED'
            and ep.is_case_revenue_recognized and ep.reporting_quarter = '{{ q }}') as impact,
        'Overstatement if every COMPLETED source row (duplicates included) were billed. Duplicates removed in int_episode_events__deduped.' as impact_basis

    union all select 'E02',
        (select count(*) from ep where is_completed_then_cancelled),
        (select coalesce(sum(net_rate), 0) from ep
          where is_completed_then_cancelled and is_attributable and reporting_quarter = '{{ q }}'),
        'Overstatement if "ever COMPLETED" were used instead of the current (latest) status.'

    union all select 'E03',
        (select count(*) from stg_ev where is_after_extract_date),
        (select coalesce(sum(case when ep.is_case_revenue_recognized then ep.net_rate else 0 end)
                       - sum(case when s.episode_status = 'COMPLETED' and ep.is_attributable then ep.net_rate else 0 end), 0)
           from ep left join status_at_extract s on ep.episode_id = s.episode_id
          where ep.reporting_quarter = '{{ q }}'),
        'Revenue difference: status from the latest record (used, per business rule) minus status known at end of extract_date. Positive = latest records add revenue.'

    union all select 'E04',
        (select count(*) from ep where is_test_record),
        0,
        'No fee line exists for FEE-999, so $0 revenue either way; would add ' ||
        (select count(*) from ep where is_test_record and is_completed)::varchar || ' fake COMPLETED episodes to counts if not excluded.'

    union all select 'E05',
        (select count(*) from ep where attribution_status = 'remapped_from_platform_fee_line'),
        (select coalesce(sum(recognized_case_revenue), 0) from ep
          where attribution_status = 'remapped_from_platform_fee_line' and reporting_quarter = '{{ q }}'),
        'Revenue recognized by re-pointing these episodes to the program''s only case-rate line. A naive join would price each at the $30,000 monthly platform rate or drop them.'

    union all select 'E06',
        (select count(*) from ep where attribution_status = 'excluded_fee_line_without_program'),
        (select coalesce(sum(excluded_amount), 0) from lines
          where revenue_component = 'case_rate' and exclusion_reason = 'excluded_fee_line_without_program'
            and revenue_quarter = '{{ q }}'),
        'Net case revenue EXCLUDED from recognized revenue (completed episodes on FEE-390, which has no program/customer).'

    union all select 'E07',
        (select count(*) from fees where fee_type = 'PLATFORM_FEE' and not has_program),
        (select coalesce(sum(excluded_amount), 0) from lines
          where revenue_component = 'platform_fee' and exclusion_reason = 'excluded_fee_line_without_program'
            and revenue_quarter = '{{ q }}'),
        'Platform fees EXCLUDED from recognized revenue (FEE-490 has no program/customer).'

    union all select 'E08',
        (select count(*) from ep where attribution_status = 'excluded_outside_fee_window'),
        (select coalesce(sum(excluded_amount), 0) from lines
          where exclusion_reason = 'excluded_outside_fee_window' and revenue_quarter = '{{ q }}'),
        'Net case revenue EXCLUDED: surgeries before their fee line''s effective_start.'

    union all select 'E09',
        (select count(*) from stg_ev where surgery_date_format = 'us_mdy'),
        (select coalesce(sum(recognized_case_revenue), 0) from ep
          where surgery_date_format = 'us_mdy' and reporting_quarter = '{{ q }}'),
        'Recognized revenue that depends on parsing MM/DD/YYYY dates; a strict ISO cast would null these dates and drop or mis-month this revenue.'

    union all select 'E10',
        (select count(*) from ep where reporting_month_source = 'invoice_month_fallback'),
        (select coalesce(sum(recognized_case_revenue), 0) from ep
          where reporting_month_source = 'invoice_month_fallback' and reporting_quarter = '{{ q }}'),
        'Recognized revenue placed in a month using the invoice_month fallback because surgery_date is blank.'

    union all select 'E11',
        (select count(*) from ep
          where is_case_revenue_recognized and reporting_month_source = 'surgery_date'
            and invoice_month <> reporting_month),
        (select coalesce(
                sum(case when {{ quarter_label('invoice_month') }} = '{{ q }}' then recognized_case_revenue else 0 end)
              - sum(case when reporting_quarter = '{{ q }}' then recognized_case_revenue else 0 end), 0)
           from ep
          where is_case_revenue_recognized and reporting_month_source = 'surgery_date'
            and invoice_month <> reporting_month),
        'Change in quarter revenue if invoice_month were used as the reporting month instead of the surgery month (business rule).'

    union all select 'E12',
        (select count(*) from fees where discount_entry_format = 'whole_percent_divided_by_100'),
        (select -coalesce(sum(l.discount_amount), 0) from lines l join fees f on l.fee_id = f.fee_id
          where f.discount_entry_format = 'whole_percent_divided_by_100'
            and l.is_recognized and l.revenue_quarter = '{{ q }}'),
        'Discount applied after normalizing 5.0 -> 5% and 12.0 -> 12% (negative = revenue reduction vs. ignoring the discount). Read literally (500%, 1200%), these lines would book large negative revenue.'

    union all select 'E13',
        (select count(*) from fees where discount_entry_format = 'blank_treated_as_zero'),
        0,
        'Assumption: blank discount = no discount. $0 by construction. Sensitivity: each percentage point of real discount on these lines would reduce quarter revenue by '
        || (select printf('%.2f', 0.01 * coalesce(sum(l.gross_amount), 0)) from lines l join fees f on l.fee_id = f.fee_id
             where f.discount_entry_format = 'blank_treated_as_zero' and l.is_recognized and l.revenue_quarter = '{{ q }}')
        || ' USD.'

    union all select 'E14',
        (select count(*) from accts where is_name_duplicate_of_employer),
        (select coalesce(sum(r.rev), 0) from prog_q_rev r join progs p on r.program_id = p.program_id
           join accts a on p.account_id = a.account_id where a.is_name_duplicate_of_employer),
        'Revenue that would appear as a second, separate "employer" line if accounts were not rolled up to the parent. Total unchanged: this moves revenue between employer lines.'

    union all select 'E15',
        (select count(*) from accts where account_id <> employer_id and not is_name_duplicate_of_employer),
        (select coalesce(sum(r.rev), 0) from prog_q_rev r join progs p on r.program_id = p.program_id
           join accts a on p.account_id = a.account_id
          where a.account_id <> a.employer_id and not a.is_name_duplicate_of_employer),
        'Revenue reported under the parent employer (Bayview County) rather than as a separate union line. Total unchanged: this moves revenue between employer lines.'

    union all select 'E16',
        (select count(*) from accts where has_orphan_parent_reference),
        (select coalesce(sum(r.rev), 0) from prog_q_rev r join progs p on r.program_id = p.program_id
           join accts a on p.account_id = a.account_id where a.has_orphan_parent_reference),
        'Revenue that would silently drop out of the total under an employer roll-up that inner-joins to the (missing) parent account. As built, the total is unchanged: the account is its own employer.'

    union all select 'E17',
        (select count(*) from fees where starts_before_program_go_live),
        (select coalesce(sum(l.recognized_amount), 0) from lines l join progs p on l.program_id = p.program_id
          where l.revenue_quarter = '{{ q }}' and l.revenue_month < date_trunc('month', p.go_live_date)
            and l.revenue_component in ('platform_fee', 'case_rate')),
        'Revenue recognized for months before the program''s go-live date (platform fee recognized per the business rule). Also depresses FEE-311 pacing (see fct_case_rate_pacing.pacing_ratio_since_go_live).'

    union all select 'E18',
        (select count(*) from stg_adj) - (select count(*) from adj),
        (select coalesce(sum((source_row_count - 1) * adjustment_usd), 0) from adj
          where source_row_count > 1 and billing_quarter = '{{ q }}'),
        'Adjustment amount that would be double-counted if the duplicate memo row were kept.'

    union all select 'E19',
        (select count(*) from adj where billing_month_format in ('yyyy-m', 'mm/yyyy')),
        (select coalesce(sum(adjustment_usd), 0) from adj
          where billing_month_format in ('yyyy-m', 'mm/yyyy') and billing_quarter = '{{ q }}'),
        'Adjustments that would fall out of the quarter (or the build) if billing_month were parsed as strict YYYY-MM.'

    union all select 'E20',
        (select count(*) from lines where exclusion_reason = 'excluded_unknown_program'),
        (select coalesce(sum(excluded_amount), 0) from lines
          where exclusion_reason = 'excluded_unknown_program' and revenue_quarter = '{{ q }}'),
        'Adjustment amount EXCLUDED because its program_id does not exist in Salesforce.'

    union all select 'E21',
        (select count(*) from adj
          where abs(adjustment_usd) > 5 * (select median(abs(adjustment_usd)) from adj)),
        (select coalesce(sum(adjustment_usd), 0) from adj
          where abs(adjustment_usd) > 5 * (select median(abs(adjustment_usd)) from adj)
            and billing_quarter = '{{ q }}'),
        'Amount of outlier adjustments (more than 5x the median absolute memo) INCLUDED in recognized revenue as posted.'

    union all select 'E22',
        (select count(*) from adj where is_positive_credit),
        (select -2 * coalesce(sum(adjustment_usd), 0) from adj
          where is_positive_credit and billing_quarter = '{{ q }}'),
        'Change in quarter revenue if Finance confirms these positive-signed credits are sign errors (kept as posted today).'

    union all select 'E24',
        (select count(*) from fees where fee_type = 'PLATFORM_FEE'),
        (select -coalesce(sum(l.recognized_amount), 0) * 11 / 12 from lines l
          where l.revenue_component = 'platform_fee' and l.is_recognized and l.revenue_quarter = '{{ q }}'),
        'Change in quarter revenue if PLATFORM_FEE rates were annual amounts (recognized at 1/12 per month) instead of monthly, as assumed. Records = platform-fee lines.'

    union all select 'E23',
        (select count(*) from (
            select a.program_id from fees a join fees b
              on a.program_id = b.program_id and a.fee_id < b.fee_id
             and a.fee_type = 'CASE_RATE' and b.fee_type = 'CASE_RATE'
             and a.effective_start <= b.effective_end and b.effective_start <= a.effective_end
            group by a.program_id)),
        0,
        'Informational: programs with more than one case-rate line effective at the same time. $0 today because episodes carry fee_id; it blocks automatic fee-line inference.'
)

select
    c.issue_code,
    c.source_system,
    c.issue,
    c.detection,
    m.records_affected,
    cast(round(m.impact, 2) as decimal(18, 2))  as q2_revenue_impact_usd,
    m.impact_basis,
    coalesce(pe.pacing_impact, 'None: does not change completed-episode counts or pacing ratios.') as pacing_impact,
    c.treatment,
    c.affects,
    c.dbt_test,
    c.test_severity,
    c.fix_belongs,
    '{{ q }}'                                   as impact_quarter
from {{ ref('dq_issue_catalog') }} c
left join metrics m on c.issue_code = m.issue_code
left join pacing_effects pe on c.issue_code = pe.issue_code
