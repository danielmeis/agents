# WordPress Database Work

> Load this file for WordPress database performance, cleanup, or schema questions on 10.11 or 12.3. The advice applies to WordPress 6.9 and 7+ unless noted. Measure first, change one thing at a time, and always on a staging copy before production.

---

## Where the weight is

| Table | Typical problem |
|---|---|
| `wp_posts` | Revisions, auto-drafts, attachments and CPTs share one table |
| `wp_postmeta` | One row per key and value, so millions of posts can mean tens of millions of rows |
| `wp_options` | Autoloaded rows are read on every request |
| `wp_comments`, `wp_commentmeta` | Spam and orphans pile up |
| `wp_usermeta` | Plugin data per user, same EAV pattern as postmeta |

On large sites the biggest wins are, in order: an object cache, a correctly sized `innodb_buffer_pool_size`, autoload hygiene, then targeted indexes backed by evidence. Removing data is the last step and needs a backup.

---

## Step 0: Collation and charset audit

Run the checks in `references/versions-and-upgrade.md` ("Collation mismatch"). Plugin tables with a different collation than core cause "Illegal mix of collations" and are cheap to fix. Fix them before any other tuning, and pin `character_set_server` and `collation_server` so it does not recur.

---

## Step 1: Diagnose before touching anything

```sql
-- Table sizes, engine, collation
SELECT TABLE_NAME, ENGINE, TABLE_COLLATION, ROW_FORMAT,
       FORMAT(TABLE_ROWS, 0) AS approx_rows,
       ROUND(DATA_LENGTH / 1024 / 1024, 2) AS data_mb,
       ROUND(INDEX_LENGTH / 1024 / 1024, 2) AS index_mb,
       ROUND(DATA_FREE / 1024 / 1024, 2) AS free_mb
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME LIKE 'wp\_%'
ORDER BY (DATA_LENGTH + INDEX_LENGTH) DESC;

-- Autoloaded payload (target well under 1 MB; see the note on autoload values)
SELECT ROUND(SUM(LENGTH(option_value)) / 1024, 2) AS autoload_kb, COUNT(*) AS autoload_rows
FROM wp_options
WHERE autoload IN ('yes', 'on', 'auto', 'auto-on');

-- Top autoloaded offenders
SELECT option_name, autoload, ROUND(LENGTH(option_value) / 1024, 2) AS size_kb
FROM wp_options
WHERE autoload IN ('yes', 'on', 'auto', 'auto-on')
ORDER BY LENGTH(option_value) DESC
LIMIT 20;

-- Orphaned postmeta
SELECT COUNT(*) AS orphan_postmeta
FROM wp_postmeta pm LEFT JOIN wp_posts p ON pm.post_id = p.ID
WHERE p.ID IS NULL;

-- Biggest meta keys (plugin bloat)
SELECT meta_key, COUNT(*) AS row_count, ROUND(SUM(LENGTH(meta_value)) / 1024, 2) AS total_kb
FROM wp_postmeta GROUP BY meta_key ORDER BY total_kb DESC LIMIT 20;
```

- **Autoload values.** WordPress 6.6 extended `autoload` beyond `yes` and `no` (`on`, `off`, `auto`, `auto-on`, `auto-off`). The values that load on every request are `yes`, `on`, `auto` and `auto-on`. Queries that only check `'yes'` undercount, so confirm the set in your WordPress version.
- `TABLE_ROWS` is an estimate on InnoDB. Use `COUNT(*)` when you need an exact figure, and not on a table of tens of millions of rows during peak traffic.

---

## Step 2: Indexes (only with evidence)

Core already ships most of the useful indexes. Verify on your install with `SHOW INDEX FROM <table>` before adding anything:

| Table | Core indexes to expect |
|---|---|
| `wp_posts` | `post_name`, `type_status_date (post_type, post_status, post_date, ID)`, `post_parent`, `post_author`, `type_status_author` |
| `wp_postmeta` | `post_id`, `meta_key` |
| `wp_comments` | `comment_post_ID`, `comment_approved_date_gmt`, `comment_date_gmt`, `comment_parent`, `comment_author_email` |
| `wp_usermeta` | `user_id`, `meta_key` |
| `wp_options` | `option_name` (unique), `autoload` (WordPress 6.6+) |

Adding a near-duplicate of one of these only slows writes. A single-column index on a low-cardinality column like `autoload` helps little when most rows share a value, so cleaning autoload data matters more than the index.

Add an index only when a real slow query shows it is needed:

1. Capture the query from the slow log and run `ANALYZE FORMAT=JSON` on it.
2. Design the index for that query (equality columns first, range last, then `ORDER BY` columns).
3. Add it online on staging, and state the algorithm so the statement fails rather than locks: `ALTER TABLE ... ADD INDEX ..., ALGORITHM=INPLACE, LOCK=NONE;`.
4. Re-run the plan and compare. Check the docs for IGNORED indexes (10.6+) as a safe way to test an index removal.

Do not add custom columns to core `wp_*` tables. Core updates and `dbDelta()` assume the stock schema. Store custom data in `postmeta`, `usermeta` or `options`, or in your own table. Fulltext indexes on `wp_posts` are not used by WordPress search, so add one only for custom queries that use `MATCH ... AGAINST`.

---

## Step 3: Autoload and transient cleanup

- Delete expired transients with WP-CLI: `wp transient delete --expired`. It removes the value and the timeout row together and handles site transients. Raw SQL on the timeout rows alone leaves the value rows behind.
- With an object cache in place, transients are not stored in `wp_options` at all, so a large transient population means the cache is not active.
- Turn autoload off for a large option only after you know which plugin reads it and when. Research each `option_name` first: `wp option autoload set <name> no` (check availability in your WP-CLI version) or `UPDATE wp_options SET autoload = 'no' WHERE option_name = '<name>'`. After a direct SQL update, flush the object cache so the old `alloptions` entry is not served. A wrongly disabled option costs a query per request instead of saving one.

---

## Step 4: Orphans, revisions, spam (large sites)

Back up first. Run in small batches in a low-traffic window, and watch replica lag and lock waits between batches.

```sql
-- Orphaned postmeta in batches; repeat until 0 rows affected.
-- Multi-table DELETE ... JOIN does not support LIMIT, so batch via a subquery on the single table.
DELETE FROM wp_postmeta
WHERE meta_id IN (
  SELECT meta_id FROM (
    SELECT pm.meta_id
    FROM wp_postmeta pm LEFT JOIN wp_posts p ON pm.post_id = p.ID
    WHERE p.ID IS NULL
    LIMIT 5000
  ) AS batch
);
```

- Same pattern for `wp_commentmeta` and `wp_term_relationships` orphans.
- Set `WP_POST_REVISIONS` in `wp-config.php` before deleting old revisions, or they come back.
- Delete revisions through WordPress where you can (`wp post delete $(wp post list --post_type=revision --format=ids --posts_per_page=1000) --force`, repeated), so related meta and term rows go with them. A raw `DELETE FROM wp_posts` leaves orphans for the next pass.
- Spam and trashed comments: `wp comment delete $(wp comment list --status=spam --format=ids) --force`, in chunks.
- On a multi-million-row `wp_postmeta`, a single huge `DELETE` holds locks and balloons the undo log and binlog. Smaller batches with a pause are slower and safer.

---

## Step 5: Engine, row format, space

```sql
-- Core tables should be InnoDB; list anything else
SELECT TABLE_NAME, ENGINE, ROW_FORMAT FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME LIKE 'wp\_%' AND ENGINE <> 'InnoDB';
```

- Convert MyISAM tables with `ALTER TABLE <t> ENGINE=InnoDB;`. It is a full rewrite, so plan for table-size free disk and a maintenance window.
- InnoDB does not shrink files after large deletes. Reclaim space with `OPTIMIZE TABLE` (small tables) or an online rebuild (`ALTER TABLE <t> ENGINE=InnoDB, ALGORITHM=INPLACE, LOCK=NONE;`, which errors instead of locking if your series cannot do it online) only where `DATA_FREE` is large. A rebuild of a table with tens of millions of rows takes a long time and needs temporary space.
- Run `ANALYZE TABLE` after big changes so the optimizer sees the new statistics.

---

## wp-config.php settings that affect the database

```php
define( 'WP_POST_REVISIONS', 3 );
define( 'EMPTY_TRASH_DAYS', 7 );
define( 'DB_CHARSET', 'utf8mb4' );
define( 'DB_COLLATE', '' ); // leave empty unless you have verified the effect
```

Object cache: install a persistent object cache (Redis or Memcached, with its drop-in) before touching schema. It removes autoload and postmeta traffic before it reaches MariaDB, and it is usually the largest single improvement on big sites.

---

## WP-CLI quick reference

```bash
wp db size --tables
wp db query "SELECT COUNT(*) FROM wp_posts WHERE post_status = 'publish'"
wp db export --add-drop-table - | gzip > backup.sql.gz
wp db optimize
wp search-replace 'http://old' 'https://new' --dry-run   # handles serialized data; drop --dry-run to apply
wp transient delete --expired
```

*Last Updated: 2026-11-24*
