# Configuration, Security, Containers, Backup, Replication, Monitoring

> Load this file for `mariadb.cnf`, users and TLS, the container image, backups, replication, or monitoring. Values are starting points to measure against, not targets. Before copying a variable into a config, confirm it exists for the target series (see SKILL.md, "Guardrails").

---

## Configuration (`mariadb.cnf`)

### Dedicated server, production WordPress or large site

```ini
[mariadb]
# Pin defaults so tables created without COLLATE match WordPress
character_set_server = utf8mb4
collation_server     = utf8mb4_unicode_520_ci

# InnoDB: the buffer pool is the single biggest lever
innodb_buffer_pool_size        = 8G   # ~70% of RAM on a dedicated host
innodb_log_file_size           = 512M # check the docs for sizing and whether it is dynamic on your series
innodb_flush_log_at_trx_commit = 1    # full ACID; relax only with a documented reason

# Connections
max_connections   = 200               # peak seen (Max_used_connections) + headroom
thread_cache_size = 32
table_open_cache  = 4000

# Slow query log
slow_query_log      = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time     = 1

# Binary log (replication and point-in-time recovery)
log_bin                    = /var/log/mysql/mariadb-bin
binlog_format              = ROW
binlog_expire_logs_seconds = 604800   # 7 days
sync_binlog                = 1

# Hardening
local_infile      = OFF
symbolic_links    = OFF
skip_name_resolve = ON
```

- Leave the query cache at its default (off). It is a single-mutex design that does not scale on busy multi-core hosts, so use an object cache in front of WordPress.
- Aria is used for internal temporary tables. Only tune `aria_pagecache_buffer_size` (and, in 12.3, `aria_pagecache_segments`) if temporary-table activity shows up in monitoring.
- Add TLS, encryption and audit settings from the sections below only when you have the certificates, key management and log shipping to support them.

### Small or shared host

```ini
[mariadb]
character_set_server    = utf8mb4
collation_server        = utf8mb4_unicode_520_ci
innodb_buffer_pool_size = 256M
max_connections         = 50
slow_query_log          = 1
long_query_time         = 2
```

---

## Security

### Accounts

- A package install uses socket authentication for `root` (10.4+). Do not set a root password "for security". Container images are different: the root password comes from an environment variable.
- Create one least-privilege account per application, scoped to its own schema and to the host it connects from, never `'%'` unless required.
- PHP apps (WordPress): keep the server's default password authentication. The ed25519 plugin docs list Connector/C, ODBC, J, Node.js and .NET as supported clients, not PHP mysqli, so do not use it for PHP users. `caching_sha2_password` exists from 12.3, but test mysqli against it before relying on it.
- Do not apply `PASSWORD EXPIRE` to application service accounts. There is no human to rotate it and the site starts failing when it expires. Use it for human and DBA accounts, or only with automated credential rotation.
- Remove anonymous users and the `test` database if present, and keep `root` local only.

```sql
CREATE USER 'wp_app'@'10.0.0.%' IDENTIFIED BY 'long-random-secret';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, DROP, CREATE TEMPORARY TABLES
  ON wordpress_db.* TO 'wp_app'@'10.0.0.%';
```

WordPress itself needs `CREATE`, `ALTER`, `INDEX` and `DROP` for updates and plugin installs. Narrow the grants only if you have tested updates on staging.

Roles (`CREATE ROLE`, `GRANT role TO user`, `SET DEFAULT ROLE`) and the `PUBLIC` pseudo-role (10.11+) are available on both series. Roles do not activate automatically unless a default role is set.

### TLS

- Server TLS is on by default from 11.4, and clients verify the certificate by default. Test every client, script and monitoring agent after an upgrade. `--disable-ssl` or `--disable-ssl-verify-server-cert` revert this on the `mariadb` client, which is acceptable only for throwaway local setups.
- For real deployments, provide a certificate from your own CA (`ssl_cert`, `ssl_key`, `ssl_ca`) and set `tls_version`. Require TLS per account with `ALTER USER ... REQUIRE SSL`.
- `require_secure_transport = ON` applies to TCP connections, not UNIX sockets. WordPress with `DB_HOST` set to `localhost` uses the socket and is unaffected, while `127.0.0.1` or a remote host is TCP and will break without client TLS configured. Verify how `DB_HOST` is set before enabling it globally.

### At rest, audit, passwords

Encryption at rest (`file_key_management` or the HashiCorp plugin), the `server_audit` plugin (buffered logging in 12.3), and the `simple_password_check` and `password_reuse_check` plugins all exist. Their settings change between series, so read the docs for the target series before enabling them.

### Audit queries (run periodically)

```sql
-- Dangerous global privileges
SELECT user, host, Super_priv, Grant_priv, File_priv
FROM mysql.user
WHERE Super_priv = 'Y' OR Grant_priv = 'Y' OR File_priv = 'Y';

-- Anonymous accounts (expect none)
SELECT user, host FROM mysql.user WHERE user = '';

-- Confirm hardening variables
SHOW GLOBAL VARIABLES WHERE Variable_name IN ('local_infile', 'symbolic_links', 'skip_networking');
```

---

## Container image (Docker or Podman)

```yaml
services:
  mariadb:
    image: docker.io/mariadb:12.3
    command:
      - --character-set-server=utf8mb4
      - --collation-server=utf8mb4_unicode_520_ci
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
      MYSQL_DATABASE: ${MYSQL_DATABASE}
      MYSQL_USER: ${MYSQL_USER}
      MYSQL_PASSWORD: ${MYSQL_PASSWORD}
    volumes:
      - ./data/mariadb:/var/lib/mysql
    healthcheck:
      test: [ "CMD-SHELL", "mariadb-admin ping -uroot -p\"$$MYSQL_ROOT_PASSWORD\" --silent" ]
      interval: 10s
      timeout: 5s
      retries: 5
```

- Pin the series tag (`12.3`, or `10.11` for legacy). `latest` and `lts` can jump a series on the next pull.
- Server options go after the image name (or in `command`). Data lives in `/var/lib/mysql`, so mount it, or the data disappears with the container.
- The `mysql*` client and admin names can be absent from current images, so use `mariadb`, `mariadb-admin` and `mariadb-dump` in healthchecks and scripts.
- The image ships `healthcheck.sh` (for example `healthcheck.sh --connect`), an alternative to calling `mariadb-admin ping`. Read the image README for its options on your tag.
- The `MYSQL_*` variable names are what our compose templates use. Check the image README before switching to the `MARIADB_*` names.
- Environment variables only apply on first start with an empty data directory. Changing them later does not change existing users or databases.
- From 11.4 the in-container client requires TLS and verifies the certificate. For local-only throwaway use, `--skip-ssl` on the client avoids it. Do not carry that into shared environments.
- A `localhost` connection from the host bypasses the network and tries a socket inside the container. Connect over TCP (published port or container IP, with `--protocol=TCP`).
- For multi-site local setups, follow the `podman-local-development` skill rather than duplicating its rules here.

---

## Backup

```bash
# Physical (hot) backup, preferred for multi-GB databases
mariadb-backup --backup --target-dir=/backups/$(date +%F_%H%M) --user=backup_user --password='...' --parallel=4
mariadb-backup --prepare --target-dir=/backups/2026-01-01_0200

# Logical dump, smaller databases and cross-version portability
mariadb-dump --single-transaction --quick --routines --triggers --events --hex-blob wordpress_db | gzip > /backups/wp_$(date +%F).sql.gz
```

- A backup you have never restored is a guess. Schedule a restore drill to a separate instance and time it.
- `mariadb-dump --set-gtid-purged` is a MySQL flag and does not exist in MariaDB.
- `mariadb-dump` defaults to `--no-autocommit` from 11.8, which loads faster into InnoDB. Check whether a restore across series behaves as expected.
- A dump from a newer series can fail to load on an older one, for example on collation names the older server does not know. This limits your rollback options after an upgrade.

---

## Replication

```sql
SHOW REPLICA STATUS\G         -- use REPLICA, not SLAVE
SHOW VARIABLES LIKE 'gtid_strict_mode';
STOP REPLICA;
RESET REPLICA ALL;            -- when promoting a replica
```

- Every transaction gets a GTID by default, but replication is still configured explicitly (`CHANGE MASTER TO ... MASTER_USE_GTID=slave_pos`).
- Replica lag: read `Seconds_Behind_Master` from `SHOW REPLICA STATUS`. Its definition changed in 11.6, so compare like with like across series.
- 12.3.2 resets `master_use_gtid` when a replica is upgraded from an earlier release (fixed in 12.3.3). Re-apply it, or use the latest 12.3 patch.
- Read/write splitting for WordPress needs a proxy (ProxySQL, MaxScale) or a database drop-in (HyperDB, LudicrousDB). Never serve reads that depend on a just-written row from a lagging replica.

---

## Monitoring

```sql
-- Peak connections (tune max_connections)
SHOW GLOBAL STATUS LIKE 'Max_used_connections';

-- Buffer pool hit rate (target above 99%)
SELECT ROUND((1 - (
  (SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_STATUS WHERE VARIABLE_NAME = 'Innodb_buffer_pool_reads') /
  NULLIF((SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_STATUS WHERE VARIABLE_NAME = 'Innodb_buffer_pool_read_requests'), 0)
)) * 100, 2) AS buffer_pool_hit_pct;

SHOW GLOBAL STATUS LIKE 'Threads_%';
SHOW GLOBAL STATUS LIKE 'Slow_queries';

-- Fragmented tables
SELECT TABLE_NAME, ROUND(DATA_FREE / 1024 / 1024, 2) AS free_mb
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE() AND DATA_FREE > 10 * 1024 * 1024
ORDER BY DATA_FREE DESC;

-- Locks and deadlocks
SHOW ENGINE INNODB STATUS\G
```

- Slow queries: read `slow_query_log_file` with `mariadb-dumpslow` or `pt-query-digest`. The `mysql.slow_log` table is only populated when `log_output` includes `TABLE`.
- For a query plan, use `ANALYZE FORMAT=JSON <query>`. It runs the query and reports actual versus estimated rows.
- Weekly: `ANALYZE TABLE` on the large, hot tables. Monthly: review fragmentation, and run `OPTIMIZE TABLE` or an online rebuild only where `DATA_FREE` is large.

*Last Updated: 2026-11-24*
