# data-modeling-patterns

Worked, side-by-side examples of three enterprise data-modeling styles applied
to the **same** business domain (retail sales), so you can compare the trade-offs
directly rather than in the abstract.

All examples are original, generic, and vendor-neutral standard SQL. No
proprietary or employer data is included.

## The three approaches

| Folder | Approach | Optimized for |
|--------|----------|---------------|
| [`dimensional/`](dimensional/) | Kimball star schema | Query simplicity & BI/reporting performance |
| [`data-vault/`](data-vault/) | Data Vault 2.0 (hubs / links / satellites) | Auditability, agility, history under changing sources |
| [`third-normal-form/`](third-normal-form/) | 3NF (Inmon-style normalized core) | Transactional integrity & a single source of truth |

## The shared business domain

A simplified retail business: **customers** place **orders** for **products**,
fulfilled from **stores**, on a **date**. Each model represents the same facts;
the difference is *how* they're structured and *why*.

## How to read this repo

1. Start with [`dimensional/star_schema.sql`](dimensional/star_schema.sql) — the
   easiest to grasp: one central fact table surrounded by descriptive dimensions.
2. Then [`third-normal-form/3nf_schema.sql`](third-normal-form/3nf_schema.sql) —
   the same data fully normalized, with no redundancy.
3. Finally [`data-vault/data_vault.sql`](data-vault/data_vault.sql) — how the
   same domain is modeled for maximum auditability and source agility.

Each `.sql` file has heavy inline commentary explaining *why* each table and key
exists, not just *what* it is.

## Trade-offs at a glance

- **Dimensional** denormalizes deliberately. Fewer joins, fast aggregates,
  business-friendly grain — but conformed dimensions and slowly-changing-
  dimension (SCD) handling take discipline.
- **3NF** eliminates redundancy and enforces referential integrity, which is
  ideal for an operational system of record — but analytical queries fan out
  across many joins.
- **Data Vault 2.0** separates business keys (hubs), relationships (links), and
  descriptive context (satellites). It absorbs source change and tracks full
  history, at the cost of more tables and a downstream presentation layer.

## SCD Type 2 example

[`dimensional/scd_type2_customer.sql`](dimensional/scd_type2_customer.sql) shows a
slowly-changing-dimension Type 2 pattern (effective/expiry dates + current flag)
for tracking customer attribute history in the dimensional model.

## License

MIT — see [LICENSE](LICENSE). Educational sample; use freely.
