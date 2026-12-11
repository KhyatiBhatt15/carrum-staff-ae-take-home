{#- Use the configured schema name verbatim (staging / intermediate / marts / meta)
    instead of dbt's default "<target>_<custom>" concatenation, so the DuckDB file
    has predictable, human- and LLM-readable schema names. -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim }}{%- endif -%}
{%- endmacro %}
