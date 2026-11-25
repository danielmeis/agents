---
name: mariadb
description: >
  MariaDB guidance for the supported series (12.3 LTS primary, 10.11 LTS
  legacy) and for WordPress databases running on them: schema, indexing,
  query tuning, my.cnf, users and TLS, replication, backups, container
  images, 10.11 to 12.3 migration notes, and WordPress database scaling
  (autoload, postmeta, collation mismatches, very large post counts). Use
  for any MariaDB or MySQL-compatible database task or performance problem,
  and whenever version-specific syntax or variables matter. Defines what is
  supported and how to pull current MariaDB docs (through a subagent) for
  areas not covered here. Not for PostgreSQL, SQLite or MongoDB, and not for
  app-level security unrelated to the database server.
---

**FIRST ACTION:** Say “Loading MariaDB skill.”

# MariaDB

Guidance to keep MariaDB work on track, not a manual. It states what we support, the mistakes that have already cost us time, and where to pull current docs. Anything not covered here or in a reference file must be checked against the MariaDB docs, never recalled from memory.

## Supported versions

| Series | Role | Community support ends |
|---|---|---|
| 12.3 LTS | Primary target. Image `docker.io/mariadb:12.3`, WordPress 7+ | 12 Jun 2029 |
| 10.11 LTS | Legacy, kept running until migrated. WordPress 6.9 | 16 Feb 2028 |
| 11.4 / 11.8 LTS | Stepping stones for upgrades only | 29 May 2029 / 4 Jun 2028 |
| 13.x | Rolling releases. Not for production, out of scope | quarterly |

Dates come from the MariaDB Foundation maintenance policy (checked 2026-11). Re-check before quoting them. Pin container images to the series tag (`12.3`), not `latest`. `lts` floats to whichever series is the newest LTS.

## Workflow

1. Identify the target first: `SELECT VERSION();`, plus the WordPress version for WordPress work. Both series are live, so never assume.
2. Load the matching reference (table below).
3. For anything version-specific that is not in the references, pull the docs (see "Pulling docs").
4. Prove changes on a staging copy with production-sized data. Take a verified backup before touching production. Destructive or long-running operations (`DROP`, mass `DELETE`, `ALTER` on big tables, user or grant changes) need explicit user confirmation.

## Guardrails

- **MariaDB is not MySQL.** Do not paste MySQL 8 syntax, variables, or `performance_schema` tables without confirming they exist in MariaDB. Known traps: JSON `->` and `->>` arrive only in 13.1, so use `JSON_VALUE()` on 10.11 and 12.3. Measure replica lag with `Seconds_Behind_Master` from `SHOW REPLICA STATUS`. Use the `mariadb-*` client names, because `mysql*` names can be missing from newer packages and images.
- **Config drifts between series.** Variables get removed or ignored (12.0 removed `big_tables`, `large_page_size` and `storage_engine`, and 11.x removed the InnoDB change buffer and `old_alter_table`). Check each variable's page for the target series before copying a `my.cnf` from an old article, another server, or an older reference.
- **Collations.** Tables created without an explicit `COLLATE` inherit the server default, and the default differs by series. WordPress creates its own tables explicitly, so plugin tables that omit it can later fail with "Illegal mix of collations". Pin the server charset and collation and audit existing tables (`references/versions-and-upgrade.md`).
- **PHP app users.** The ed25519 plugin docs list Connector/C, ODBC, J, Node.js and .NET as client libraries, not PHP mysqli. Keep the server's default password authentication for WordPress and other PHP users, and test a real connection before choosing anything else.
- **Query cache** exists but is off by default and does not scale on busy multi-core hosts. Leave it off and use an object cache.
- **Online DDL.** Lock and algorithm behavior changed in 11.2+. State `ALGORITHM=` and `LOCK=` explicitly so a statement fails instead of silently locking a large table.
- **Large deletes.** Batch single-table deletes. Multi-table `DELETE ... JOIN` does not support `LIMIT`.
- **Indexes.** Run `SHOW INDEX` before adding one. WordPress core already ships many, and duplicates only add write cost.
- **TLS.** From 11.4 the server enables TLS by default and clients verify the server certificate by default. Old connection strings and tools that worked against 10.11 can start failing after an upgrade.

## Pulling docs

Source of truth is https://mariadb.com/docs/. Append `.md` to a page URL for clean markdown. Use https://mariadb.com/docs/llms.txt or https://mariadb.com/docs/sitemap.md to find the page, and release notes under `https://mariadb.com/docs/release-notes/community-server/<series>/`. For support dates use https://mariadb.org/about/#maintenance-policy, and for WordPress compatibility use https://make.wordpress.org/hosting/handbook/server-environment/.

Doc pages are large (a "what's new" page returns tens of thousands of tokens), so do not read them in the main conversation. Delegate each lookup to a read-only subagent with one narrow question per item. Ask for a verdict of TRUE, FALSE, PARTIAL or UNVERIFIED, the version the behavior changed in, and the doc URL, in a few lines. Treat UNVERIFIED as unknown and say so rather than filling the gap from memory. Subagents can return partial answers, so check that every item was answered.

When a lookup confirms a fact other tasks will need, propose adding it to the right reference file. Keep this skill generic: no project, client or host names.

## References

| Task | Load |
|---|---|
| Version differences, 10.11 legacy notes, upgrade path, collation migration, large-database migration | `references/versions-and-upgrade.md` |
| WordPress database work: autoload, postmeta, indexes, cleanup, WP-CLI | `references/wordpress.md` |
| `mariadb.cnf`, users and TLS, container image, backups, replication, monitoring | `references/config-and-admin.md` |

*Last Updated: 2026-11-24*
