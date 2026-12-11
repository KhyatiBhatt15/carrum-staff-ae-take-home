-- ERROR. "One employer = one line": no two employers may share a normalized name
-- (catches a duplicate account that is NOT linked to its parent in Salesforce).
select lower(regexp_replace(trim(employer_name), '\s+', ' ', 'g')) as name_key, count(*) as n
from {{ ref('dim_employers') }}
group by 1
having count(*) > 1
