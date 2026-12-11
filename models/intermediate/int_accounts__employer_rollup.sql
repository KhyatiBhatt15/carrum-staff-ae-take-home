-- Grain: one row per Salesforce account.
-- Resolves every account to its top-level parent ("employer") by walking the Salesforce
-- hierarchy TOP-DOWN, the same way Oracle's CONNECT BY does:
--   START WITH       the roots: accounts that are their own employer
--   CONNECT BY PRIOR account_id = parent_account_id   (walk down to children)
--   CONNECT_BY_ROOT  -> employer_id      (the root, carried down to every descendant)
--   LEVEL            -> hierarchy_level  (1 = the employer itself)
--   SYS_CONNECT_BY_PATH -> hierarchy_path (e.g. /EMP-103/EMP-104)
-- Each account is reached exactly once, so no "keep the deepest row" step is needed.
--
-- Decisions:
--   * parent_account_id equal to itself (or blank) = top-level employer.
--   * parent_account_id pointing to an account NOT in the extract (EMP-108 -> EMP-150):
--     the account is treated as its own employer and flagged. It is not dropped.
--   * Unions, affiliates and name-duplicates roll up exactly as Salesforce says
--     (EMP-104 union -> EMP-103 Bayview County; EMP-102 "alder ridge logistics " -> EMP-101).
--   * The real fix is upstream: an ultimate-parent field maintained in Salesforce (see findings.md).
with recursive

accounts as (
    select
        a.*,
        (a.parent_account_id is not null
            and a.parent_account_id <> a.account_id
            and a.parent_account_id not in (select account_id from {{ ref('stg_salesforce__accounts') }}))
                                                            as has_orphan_parent_reference
    from {{ ref('stg_salesforce__accounts') }} a
),

tree as (
    -- START WITH: the roots
    select
        account_id,
        account_id                                          as employer_id,
        1                                                   as hierarchy_level,
        '/' || account_id                                   as hierarchy_path
    from accounts
    where parent_account_id is null
       or parent_account_id = account_id
       or has_orphan_parent_reference

    union all

    -- CONNECT BY PRIOR account_id = parent_account_id: one level down per pass
    select
        child.account_id,
        tree.employer_id,
        tree.hierarchy_level + 1,
        tree.hierarchy_path || '/' || child.account_id
    from tree
    join accounts child
      on child.parent_account_id = tree.account_id
     and child.parent_account_id <> child.account_id
    where tree.hierarchy_level < 10                         -- cycle guard (like NOCYCLE)
)

select
    a.account_id,
    a.account_name,
    a.account_name_normalized,
    a.parent_account_id,
    t.employer_id,
    e.account_name                                          as employer_name,
    e.industry                                              as employer_industry,
    e.funding_type                                          as employer_funding_type,
    t.hierarchy_level,
    t.hierarchy_path,
    a.has_orphan_parent_reference,
    (a.account_id <> t.employer_id
        and a.account_name_normalized = e.account_name_normalized) as is_name_duplicate_of_employer
from accounts a
join tree t     on a.account_id = t.account_id
join accounts e on t.employer_id = e.account_id
