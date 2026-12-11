{#- Parse a date written as ISO (YYYY-MM-DD) or US (MM/DD/YYYY). Anything else -> null.
    US format is assumed (not DD/MM) because every US-format row's month agrees with
    its invoice_month; tests/assert_us_dates_agree_with_invoice_month.sql guards this. -#}
{% macro parse_flexible_date(col) -%}
    coalesce(
        try_strptime(trim({{ col }}), '%Y-%m-%d'),
        try_strptime(trim({{ col }}), '%m/%d/%Y')
    )::date
{%- endmacro %}

{% macro date_format_label(col) -%}
    case
        when {{ col }} is null or trim({{ col }}) = '' then 'missing'
        when try_strptime(trim({{ col }}), '%Y-%m-%d') is not null then 'iso'
        when try_strptime(trim({{ col }}), '%m/%d/%Y') is not null then 'us_mdy'
        else 'unparseable'
    end
{%- endmacro %}

{#- Parse a month written as YYYY-MM, YYYY-M, MM/YYYY or M/YYYY to the first day of the month. -#}
{% macro parse_flexible_month(col) -%}
    case
        when regexp_matches(trim({{ col }}), '^\d{4}-(0?[1-9]|1[0-2])$')
            then make_date(split_part(trim({{ col }}), '-', 1)::int, split_part(trim({{ col }}), '-', 2)::int, 1)
        when regexp_matches(trim({{ col }}), '^(0?[1-9]|1[0-2])/\d{4}$')
            then make_date(split_part(trim({{ col }}), '/', 2)::int, split_part(trim({{ col }}), '/', 1)::int, 1)
    end
{%- endmacro %}

{% macro month_format_label(col) -%}
    case
        when {{ col }} is null or trim({{ col }}) = '' then 'missing'
        when regexp_matches(trim({{ col }}), '^\d{4}-(0[1-9]|1[0-2])$') then 'yyyy-mm'
        when regexp_matches(trim({{ col }}), '^\d{4}-[1-9]$') then 'yyyy-m'
        when regexp_matches(trim({{ col }}), '^(0?[1-9]|1[0-2])/\d{4}$') then 'mm/yyyy'
        else 'unparseable'
    end
{%- endmacro %}

{% macro as_of_date() -%}
    cast('{{ var("as_of_date") }}' as date)
{%- endmacro %}

{% macro quarter_label(col) -%}
    (cast(year({{ col }}) as varchar) || '-Q' || cast(quarter({{ col }}) as varchar))
{%- endmacro %}
