# Versions, Legacy 10.11 Notes, and Upgrade Path

> Load this file for version differences, anything specific to the legacy 10.11 and WordPress 6.9 setup, planning the move to 12.3, collation mismatches, or migrating a very large database. Facts here were checked against the MariaDB docs in 2026-11. Anything marked "check" was not verified, so confirm it in the docs (see SKILL.md, "Pulling docs").

---

## Support matrix

| Series | Type | GA | Community support ends | Latest seen |
|---|---|---|---|---|
| 12.3 | LTS | 28 May 2026 | 12 Jun 2029 | 12.3.4 |
| 11.8 | LTS | 4 Jun 2025 | 4 Jun 2028 | 11.8.10 |
| 11.4 | LTS | 29 May 2024 | 29 May 2029 | 11.4.14 |
| 10.11 | LTS | 16 Feb 2023 | 16 Feb 2028 | 10.11.20 |
| 13.x | Rolling | n/a | each series ends within about a quarter | n/a |

- WordPress.org currently asks for PHP 8.3+ and MariaDB 10.11+ (or MySQL 8.4+). The hosting handbook lists 12.3, 11.8, 11.4 and 10.11 as the recommended LTS versions.
- Rolling series (13.x) and the short-lived 12.0, 12.1 and 12.2 are not production targets, and WordPress core does not recommend innovation or rolling releases.
- 10.11 leaves community support in Feb 2028. Start planning the migration well before that.

---

## What differs between 10.11 and 12.3

Differences confirmed from the 11.4, 11.8 and 12.3 release notes. The 10.11 column is the behavior before the change listed in the last column. Everything else, check.

| Area | 10.11 (legacy) | 12.3 (primary) | Changed in |
|---|---|---|---|
| Default charset | `latin1` unless configured | `utf8mb4` | 11.6 |
| Default Unicode collation | utf8mb4 default is not `uca1400` | `utf8mb4_uca1400_ai_ci` | 11.5 |
| Server TLS | Off unless configured | On by default, self-signed cert generated if none | 11.4 |
| Client TLS | Optional | Required, server cert verified by default (`--disable-ssl*` reverts) | 11.4 |
| `innodb_snapshot_isolation` | OFF | ON, changes `REPEATABLE READ` behavior | 11.8 |
| TIMESTAMP range | to 2038 | to 2106 | 11.8 |
| InnoDB change buffer | present | removed | 11.0 |
| Default `ALTER TABLE` locking | per-algorithm rules | most operations can run `ALGORITHM=COPY, LOCK=NONE` | 11.2 |
| JSON `->` and `->>` | not available (use `JSON_VALUE()`) | not available (use `JSON_VALUE()`) | 13.1 |
| Vector type and index | no | yes | 11.8 |
| Optimizer hints | no | yes (`QB_NAME`, join order, index-level hints, `MAX_EXECUTION_TIME`) | 12.3 |
| `caching_sha2_password` | no | yes (MySQL compatibility) | 12.3 |
| `SET SESSION AUTHORIZATION`, `ssl_passphrase` | no | yes | 12.3 |
| Foreign key names | unique per database | unique per table | 12.1 |
| Audit plugin | unbuffered | buffered logging (`server_audit_file_buffer_size`) | 12.3 |

Other 12.3 notes: `CONVERSION` and `TO_DATE` are new reserved words, so quote them if used as identifiers. `DROP USER` now warns when the user has active sessions. 12.0 removed `big_tables`, `large_page_size` and `storage_engine`. Check any `my.cnf` and any variable you set at runtime.

### Still true on 10.11 and worth remembering

- Features available on 10.11 that older material may say are newer: `PUBLIC` pseudo-role, `system_versioning_insert_history`, `ANALYZE FORMAT=JSON` with optimizer time, `INET4` and `INET6` (10.10+), native `UUID` (10.7+), `SHOW REPLICA STATUS` (10.5+), real descending indexes (check the exact version).
- Root is socket-authenticated by default (10.4+). That is correct, not a misconfiguration.
- `expire_logs_days` and `binlog_expire_logs_seconds` are aliases from 10.6.1, so prefer `binlog_expire_logs_seconds`.
- The autoload index and the extended `autoload` values arrived in WordPress 6.6 (confirm in the 6.6 developer notes), so WordPress 6.9 and 7+ share them. No other database-level difference between 6.9 and 7+ is documented in this skill.

---

## Collation mismatch ("Illegal mix of collations")

**What happens.** A table or column created without an explicit `COLLATE` takes the database default, which takes the server default. WordPress normally creates its core tables with an explicit collation (`utf8mb4_unicode_520_ci` on current versions). Plugin or custom code that omits `COLLATE` gets the server default instead. Comparing or joining columns with different collations in the same charset then fails with "Illegal mix of collations".

**Why it appears on any version.** The trigger is a default that differs from WordPress's, not a particular series:

- On 10.11 an unconfigured server defaults to `latin1`, so a plugin table can come out `latin1` or a different `utf8mb4` collation.
- From 11.5 the default Unicode collation is `utf8mb4_uca1400_ai_ci`, from 11.6 the default charset is `utf8mb4`, so a fresh 12.3 install creates plugin tables in a collation core does not use.
- Old sites commonly mix `utf8`, `utf8mb4_unicode_ci` and `utf8mb4_unicode_520_ci` across core tables, from years of upgrades.
- A dump or database copied from a server with a different default carries explicit names, and restores can silently shift the default. Restoring a dump from a newer series onto an older one can also fail on collation names the older server does not know (check which series introduced them before planning a rollback).

**Detect it.**

```sql
SELECT @@character_set_server, @@collation_server;

SELECT SCHEMA_NAME, DEFAULT_CHARACTER_SET_NAME, DEFAULT_COLLATION_NAME
FROM information_schema.SCHEMATA
WHERE SCHEMA_NAME = DATABASE();

-- Tables not on the WordPress collation
SELECT TABLE_NAME, TABLE_COLLATION
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_COLLATION <> 'utf8mb4_unicode_520_ci'
ORDER BY TABLE_COLLATION, TABLE_NAME;

-- Columns that differ from their table (the mix a JOIN trips over)
SELECT c.TABLE_NAME, c.COLUMN_NAME, c.COLLATION_NAME, t.TABLE_COLLATION
FROM information_schema.COLUMNS c
JOIN information_schema.TABLES t
  ON t.TABLE_SCHEMA = c.TABLE_SCHEMA AND t.TABLE_NAME = c.TABLE_NAME
WHERE c.TABLE_SCHEMA = DATABASE()
  AND c.COLLATION_NAME IS NOT NULL
  AND c.COLLATION_NAME <> t.TABLE_COLLATION;
```

**Prevent it (pin the defaults).**

```ini
[mariadb]
character_set_server = utf8mb4
collation_server     = utf8mb4_unicode_520_ci
```

In a container, pass the same as server flags after the image name (`--character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_520_ci`). Create databases explicitly: `CREATE DATABASE app CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci;`. `ALTER DATABASE` changes only the default for future tables, not existing ones.

**Fix existing tables.**

```sql
ALTER TABLE some_plugin_table CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci;
```

- Convert plugin and custom tables first. They are small and are what usually causes the error.
- Conversion rewrites the table and rebuilds its indexes. Specify `LOCK=` explicitly and plan for roughly the table size in free disk.
- A different collation can fold values differently (case, accents), so previously distinct values in a unique index may collide. Check for duplicates before converting.
- Do not mass-convert core tables on a large production database without a staging run. Convert only what you have to, and treat a full conversion as a planned migration.
- As a stopgap for one query, add `COLLATE` to the comparison. That usually defeats the index on that column, so do not leave it in permanently.

---

## Planning the move from 10.11 to 12.3

Confirm each step on the official "Upgrading from X to Y" pages for the exact series pair. The stepwise route below is the cautious default, and a direct jump needs its own check.

**Before anything**

1. Take a logical dump and a physical backup, and prove you can restore the backup on a throwaway server of the target series. Time it, because the timing is what sizes your maintenance window.
2. Inventory configuration. Check every variable in `my.cnf` and every runtime `SET GLOBAL` against the target series (removed and ignored variables, see above).
3. Audit collations and charsets (section above) and fix the plugin tables on the old server first, so one change is not entangled with the engine upgrade.
4. Check clients. From 11.4 clients and replicas require TLS and verify the certificate by default, so every connection string, backup script and monitoring agent needs a test connection. PHP connections through the container network should be tested end to end.
5. Check for system-versioned tables. Upgrading to 11.8 or later rewrites them for the extended timestamp range and can take a very long time on large tables, so time it on a copy.
6. Run the real application against a staging copy of production data, including the plugins and cron jobs, not just a smoke test.

**During**

- Upgrade through the supported path, then run `mariadb-upgrade` on the new server and read its output.
- Replicas: when upgrading a replica from a pre-12.3 release to 12.3.2, `master_use_gtid` is reset to its default (fixed in 12.3.3). Re-apply it, or upgrade straight to the latest 12.3 patch.
- Plan the rollback before you start. Downgrading is not trivial once data files have been upgraded, and a dump from the new server may not load on the old one. A tested pre-upgrade backup is the rollback.

**After**

- Rebuild optimizer statistics (`ANALYZE TABLE` on large tables) and compare slow-query logs against the pre-upgrade baseline. The optimizer cost model changed in 11.0, so plans can differ.
- Re-run the monitoring and security audit queries in `references/config-and-admin.md`.
- Decide on pinning the image tag to the series (`12.3`) and the patch cadence. Apply quarterly maintenance releases.

---

## Very large databases (millions of posts, a decade of history)

- Size everything by measurement: dump time, restore time, `ALTER` time and free disk on a copy, not by estimate. Tables such as `wp_postmeta` and `wp_options` dominate.
- Prefer physical backups (`mariadb-backup`) for the full-size copy. Use `mariadb-dump --single-transaction --quick` for logical dumps. Check the docs for restoring a physical backup across series.
- Any one-shot rewrite (`ENGINE=InnoDB`, `CONVERT TO CHARACTER SET`, adding a fulltext index) can take hours and double disk use. Do these on the old server before the move, in a window, or not at all.
- Clean before you move: autoload bloat, expired transients, orphaned meta and old revisions shrink the dump and the restore (`references/wordpress.md`). Do it with a backup in hand and in batches.
- Old sites often carry legacy tables from removed plugins and a mix of engines and row formats. List them (`information_schema.TABLES`) and decide per table whether to keep, convert or drop.
- After the move, an object cache and a correctly sized `innodb_buffer_pool_size` matter more than any index. Re-measure before tuning.

*Last Updated: 2026-11-24*
