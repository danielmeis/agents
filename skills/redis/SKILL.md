---
name: redis
description: >
  Redis best practices for the Node.js node-redis (npm `redis`) client 6.x, Redis server 8.10+, connect-redis session storage (10.x and 11.x), caching patterns, pub/sub, transactions, rate limiting, locks, and data structure design. Use this skill for Node.js/TypeScript Redis work: connecting, commands, key design, TTL/expiration strategy, pipelining, pub/sub, Lua scripting, RedisClientPool, and Express session storage via connect-redis. Also load when working in a Node.js project with "redis" or "connect-redis" in package.json even if the user doesn't say "Redis" by name (e.g. "add session storage," "cache this API response," "rate-limit this endpoint"). Examples target the versions listed under Version Targets, and any feature newer than the 8.10 baseline is tagged with its minimum version. NOT for PHP Redis usage (phpredis, Predis, WordPress Redis Object Cache plugins — see the wordpress/mariadb skills instead), Python redis-py, or other language clients. @socket.io/redis-adapter is OUT OF SCOPE — that belongs in the socket.io skill, not here.
---

**FIRST ACTION:** Say “Loading Redis skill.”

# Redis Best Practices

> **Version targets for this skill — update this block when you upgrade:**
> - Redis server: **8.10+** (`docker.io/redis:8.10-alpine`)
> - `redis` npm client (node-redis): **6.3+** (6.4.0 is current; requires Node >=20)
> - `connect-redis`: **10.0.0** (requires Node >=22; peer `redis >=5`). **11.0.0** is ESM-only — see the "connect-redis 10 vs 11" section
>
> Examples are written for these versions. Anything newer than the 8.10 baseline is tagged with its minimum version (for example `8.12+` or `client 6.4+`).

---

## Scope Note

`@socket.io/redis-adapter` is intentionally excluded from this skill — Socket.IO's Redis adapter usage belongs in a dedicated socket.io skill, since its patterns (pub/sub for cross-instance broadcast, adapter setup) are Socket.IO-specific rather than general Redis usage.

Libraries built on node-redis (adapters, rate limiters, session stores) can lag behind the client. Check which client versions they support before upgrading, and verify against a real Redis rather than a mocked client — mocks cannot catch protocol, timeout, or reply-shape changes.

---

## Core Principles

- Always attach an `'error'` listener before calling `.connect()` — an
  unhandled `error` event on the client crashes the Node.js process
- Use `client.multi()` for atomic multi-command operations, not sequential awaits
- Set an explicit TTL on every key that represents cache or transient data —
  untamed keys without expiration are the most common cause of Redis memory growth
- Prefer specific commands (`hSet`, `sAdd`, `zAdd`) over generic key-value
  storage when the data has structure — Redis's data types exist for a reason
- Never use `KEYS` in production code — always use `SCAN` (or `scanIterator`)
- Design keys with a consistent `namespace:entity:id` convention
- Prefer a single atomic server command (`INCREX`, `SET ... IFEQ`, `DELEX`, `HSETEX`) over a read-modify-write sequence or a separate `EXPIRE` call
- Never use a shared client for `WATCH` or blocking commands — they need an exclusive connection (see "Pipelining and Transactions")

---

## Connecting

```ts
import { createClient } from 'redis';

const client = createClient({
  url: process.env.REDIS_URL, // redis://user:pass@host:6379/0
});

// ALWAYS attach the error listener before connecting — an unhandled
// 'error' event will crash the process
client
  .on('error', (err) => console.error('Redis Client Error', err))
  .on('reconnecting', () => console.log('Redis reconnecting...'))
  .on('ready', () => console.log('Redis client ready'));

await client.connect();

// Graceful shutdown
process.on('SIGTERM', async () => {
  await client.close(); // waits for in-flight commands; destroy() closes immediately and drops them
});
```

```ts
// Full connection options
const client = createClient({
  socket: {
    host: 'localhost',
    port: 6379,
    connectTimeout: 5000,
    reconnectStrategy: (retries, cause) => {
      if (retries > 10) return new Error('Too many retries, giving up', { cause });
      const jitter = Math.floor(Math.random() * 200);
      return Math.min(2 ** retries * 50, 2000) + jitter; // same shape as the default strategy
    },
  },
  password: process.env.REDIS_PASSWORD,
  database: 0,
  keyPrefix: 'myapp:', // optional, client 6.1+ — see the notes below
});
```

### Client Defaults to Know (node-redis 6)

- **RESP3 is the default protocol.** Replies decode to richer types (doubles as `number`, hash-like replies as maps or plain objects). Pin `RESP: 2` only when a dependency requires it — client-side caching needs RESP3.
- **`commandOptions.timeout` defaults to 5000 ms.** Set it to `undefined` (or `0`) to disable, or override one call with `client.withCommandOptions({ timeout: 1000 })`. A command that exceeds it rejects; the connection stays up.
- **`socket.keepAliveInitialDelay` defaults to 30000 ms.**
- **The default `reconnectStrategy` is exponential backoff capped at 2000 ms plus 0-200 ms of jitter.** When a custom strategy gives up (returns an `Error` or `false`), the client emits `terminated` before the companion `error` — call `destroy()` before replacing the client.
- **`maintNotifications` defaults to `"auto"` on RESP3.** It subscribes to Redis Enterprise maintenance push notifications and is harmless on open-source servers; set `"disabled"` to turn it off.
- **Object replies are plain objects**, not null-prototype objects (`hGetAll`, `xRange`, `configGet`, and others).
- `client.isReady` is `true` when commands can be sent; `client.isOpen` is `true` while the socket is open (including before the handshake finishes).
- **`keyPrefix` (client 6.1+)** prepends a prefix to every key the client sends, including inside `multi()` and pipelines. It does not apply to `sendCommand()`, `SCAN`/`KEYS` `MATCH` patterns, or Pub/Sub channels, and returned keys keep the prefix — passing `scanIterator` results back into a prefixed command double-prefixes them.

### Connection Pooling — `RedisClientPool`

`RedisClientPool` is a standalone class (it does not need a main connection) that hands each command an available client.

```ts
import { createClientPool } from 'redis';

const pool = await createClientPool({
  url: process.env.REDIS_URL,
})
  .on('error', (err) => console.error('Redis Pool Error', err))
  .connect();

// Use the pool exactly like a regular client — it handles checkout/return internally
await pool.set('key', 'value');
const value = await pool.get('key');

// Configure pool size: minimum 1, maximum 100, acquireTimeout 3000 ms by default
const pool2 = await createClientPool(
  { url: process.env.REDIS_URL },
  { minimum: 5, maximum: 20, acquireTimeout: 3000 }
).connect();

// Graceful shutdown: waits for in-flight and queued tasks, rejects new ones
await pool2.close();
```

A single client already pipelines concurrent commands over one socket, so most services do not need a pool. Use `RedisClientPool` when you need an **exclusive connection** — `WATCH`, blocking commands (`BLPOP`, `BLMOVE`, `XREAD ... BLOCK`), or other connection-scoped state — or to spread very heavy load over several sockets. When every pooled client is busy, a task waits up to `acquireTimeout` and then rejects with `TimeoutError`.

---

## Basic Commands

```ts
// Strings
await client.set('user:1:name', 'Alice');
await client.set('user:1:name', 'Alice', { expiration: { type: 'EX', value: 3600 } }); // expire in 1 hour
await client.setNX('lock:job:42', '1'); // set only if not exists (not a safe lock on its own — see Distributed Lock)
const name = await client.get('user:1:name'); // string | null
await client.del('user:1:name');
await client.incr('page:views');
await client.incrBy('page:views', 5);

// Hashes — ideal for objects with multiple fields
await client.hSet('user:1', { name: 'Alice', email: 'alice@example.com', age: '30' });
const user = await client.hGetAll('user:1'); // Record<string, string>
const name2 = await client.hGet('user:1', 'name');
await client.hDel('user:1', 'age');
await client.hIncrBy('user:1:stats', 'login_count', 1);

// Sets — unique unordered collections
await client.sAdd('user:1:roles', ['admin', 'editor']);
const roles = await client.sMembers('user:1:roles');
const isAdmin = await client.sIsMember('user:1:roles', 'admin');
await client.sRem('user:1:roles', 'editor');

// Sorted Sets — ranked/scored data (leaderboards, priority queues, time-ordered feeds)
await client.zAdd('leaderboard', [{ score: 100, value: 'user:1' }]);
const top10 = await client.zRange('leaderboard', 0, 9, { REV: true });
const rank = await client.zRank('leaderboard', 'user:1');
await client.zIncrBy('leaderboard', 10, 'user:1');

// Lists — ordered collections, good for queues
await client.lPush('queue:jobs', JSON.stringify({ type: 'email', id: 42 }));
const job = await client.rPop('queue:jobs'); // FIFO when paired with lPush
await client.lRange('queue:jobs', 0, -1); // view all without removing
```

---

## TTL and Expiration Strategy

```ts
// Set TTL at write time — the most common and safest pattern
await client.set('session:abc123', JSON.stringify(sessionData), { expiration: { type: 'EX', value: 1800 } });

// Set/update TTL on an existing key
await client.expire('session:abc123', 1800);

// Check remaining TTL
const ttl = await client.ttl('session:abc123'); // seconds, -1 = no TTL, -2 = key doesn't exist

// Remove TTL (make a key persist forever) — use deliberately, rarely by accident
await client.persist('session:abc123');

// Common mistake: forgetting TTL on cache keys entirely
// BAD — this key lives forever unless explicitly deleted
await client.set('cache:product:42', JSON.stringify(product));

// GOOD — always cap cache entries
await client.set('cache:product:42', JSON.stringify(product), { expiration: { type: 'EX', value: 3600 } });
```

---

## Pipelining and Transactions

```ts
// Pipelining — batch commands for network efficiency, NOT atomic
// node-redis auto-pipelines commands issued in the same tick (implicit,
// no code change needed). `multi().execAsPipeline()` is a SEPARATE, explicit
// mechanism for when you want a guaranteed batch outside of MULTI/EXEC:
const results = await client
  .multi()
  .set('a', '1')
  .set('b', '2')
  .get('a')
  .execAsPipeline(); // no atomicity guarantee, just batched for network efficiency

// Transactions — MULTI/EXEC, atomic execution
const [setResult, getResult] = await client
  .multi()
  .set('key', 'value')
  .get('another-key')
  .exec(); // ['OK', 'another-value'] — all or nothing

// Optimistic locking with WATCH — abort the transaction if a watched key changes.
// WATCH is connection-scoped, so run it on an exclusive connection (pool.execute),
// never on a shared client where other commands interleave.
import { WatchError } from 'redis';

try {
  await pool.execute(async (c) => {
    await c.watch('account:1:balance');
    const balance = Number(await c.get('account:1:balance'));
    if (balance < 100) {
      await c.unwatch();
      throw new Error('Insufficient balance');
    }
    return c.multi().decrBy('account:1:balance', 100).exec();
  });
} catch (err) {
  if (err instanceof WatchError) {
    // account:1:balance changed since WATCH — retry
  }
  throw err;
}
```

If the socket disconnects mid-pipeline, commands that were not yet written are discarded and the promise rejects. Commands already written may still have executed on the server, so don't assume the whole batch was skipped without checking.

---

## SCAN — Never Use KEYS in Production

```ts
// NEVER do this in production — KEYS blocks the entire server while
// scanning the full keyspace, causing latency spikes for every other client
const allKeys = await client.keys('user:*'); // ❌ blocks Redis, avoid always

// ALWAYS use SCAN instead — non-blocking, cursor-based iteration.
// Iterators yield a PAGE (array) of keys per step, and pages can be empty.
for await (const keys of client.scanIterator({ MATCH: 'user:*', COUNT: 100 })) {
  if (keys.length === 0) continue;
  const values = await client.mGet(keys);
}

// Manual cursor control if you need pause/resume behavior (the cursor is a string)
let cursor = '0';
do {
  const result = await client.scan(cursor, { MATCH: 'user:*', COUNT: 100 });
  cursor = result.cursor;
  for (const key of result.keys) {
    // process key
  }
} while (cursor !== '0');

// Type-specific scan iterators also yield pages — prefer these when scanning
// a specific data type, they avoid loading the whole collection
for await (const entries of client.hScanIterator('user:1')) { /* [{ field, value }] */ }
for await (const members of client.sScanIterator('user:1:roles')) { /* string[] */ }
for await (const items of client.zScanIterator('leaderboard')) { /* [{ value, score }] */ }
```

With `keyPrefix` set, `scanIterator` yields keys that already include the prefix and `MATCH` is not auto-prefixed — write the prefix into the pattern, and strip it (or use an unprefixed client) before passing yielded keys back into commands such as `mGet`.

---

## Pub/Sub

```ts
// Publisher — can be your main client
await client.publish('notifications', JSON.stringify({ type: 'new_order', id: 42 }));

// Subscriber — MUST be a dedicated connection; a client in subscribe mode
// cannot run other commands on the same connection
const subscriber = client.duplicate();
await subscriber.connect();

await subscriber.subscribe('notifications', (message) => {
  const payload = JSON.parse(message);
  console.log('Received:', payload);
});

// Pattern subscriptions
await subscriber.pSubscribe('notifications:*', (message, channel) => {
  console.log(`[${channel}]`, message);
});

// Unsubscribe and clean up
await subscriber.unsubscribe('notifications');
await subscriber.destroy();
```

---

## Lua Scripting

```ts
// For atomic multi-step operations that transactions can't express cleanly
// (transactions can't do conditional logic based on intermediate results —
// Lua scripts run entirely server-side and can)

const script = `
  local current = redis.call('GET', KEYS[1])
  if current == false then
    redis.call('SET', KEYS[1], ARGV[1])
    return 1
  end
  return 0
`;

const result = await client.eval(script, {
  keys: ['lock:resource:1'],
  arguments: ['locked'],
});

// Reusable scripts — define once, call by name
const sha = await client.scriptLoad(script);
await client.evalSha(sha, { keys: ['lock:resource:1'], arguments: ['locked'] });
```

---

## Client-Side Caching (RESP3)

The client caches read replies locally and the server pushes an invalidation when a cached key changes, removing round-trips for hot, rarely-changing keys. It requires RESP3 (the v6 default); it is unavailable if `RESP: 2` is pinned.

```ts
const client = createClient({
  clientSideCache: {
    ttl: 0,           // ms; 0 = no local expiry (relies on server invalidation)
    maxEntries: 1000, // default 0 = unlimited — always set a cap
    evictPolicy: 'LRU', // or 'FIFO'
  },
});
await client.connect();

// Transparent: eligible read commands are cached automatically
const value = await client.get('rarely-changing-config-key');
```

**Opt-in caching (client 6.4+).** By default the server tracks every key the connection reads. With `trackingMode: 'optin'`, only reads you mark are tracked and cached, so tracking memory and invalidation traffic match what you actually cache:

```ts
const client = createClient({
  clientSideCache: { trackingMode: 'optin', maxEntries: 1000 },
});
await client.connect();

await client.withCommandOptions({ cache: true }).get('config:flags'); // cached
await client.get('counter:hits'); // not cached in optin mode
```

The `cache` command option wins over a `cacheable: (command, keys) => boolean` predicate, which wins over the mode default (`'optin'` caches nothing, `'plain'` and `'optout'` cache every eligible reply).

Caveats:
- Writes, scripts, `sendCommand()`, `multi()`, and pipelines bypass the cache.
- Replies are cached only under the client's default type mapping; a call using `withTypeMapping()` bypasses the cache without a warning.
- The client manages `CLIENT TRACKING` and `CLIENT CACHING` itself; sending them rejects with `ClientSideCacheCommandError`.
- Pools share one cache across all pooled clients (`createClientPool({}, { clientSideCache: {...} })`).
- To read hit/miss statistics or invalidate manually, pass a `BasicClientSideCache` instance and use `cache.stats()`, `cache.invalidate(key)`, and `cache.clear()`.

Good candidates: config values, feature flags, rarely-changing reference data. Bad candidates: anything that changes on every write — the invalidation overhead exceeds the benefit.

---

## Type Mapping

`withTypeMapping()` changes how replies are decoded for one call chain, for example to return `Buffer` or `Map` instead of the default string and object types.

```ts
import { createClient, RESP_TYPES } from 'redis';

// Default: hGetAll returns Record<string, string>
const user = await client.hGetAll('user:1');

// Use Map instead of a plain object
const userMap = await client.withTypeMapping({ [RESP_TYPES.MAP]: Map }).hGetAll('user:1');
// Map<string, string>

// Combine Map + Buffer for binary-safe field values
const userBuffers = await client
  .withTypeMapping({ [RESP_TYPES.MAP]: Map, [RESP_TYPES.BLOB_STRING]: Buffer })
  .hGetAll('user:1');
// Map<string, Buffer>
```

---

## Legacy Mode (Callback API)

```ts
// If migrating from a codebase that used callback-style commands, derive an
// explicit legacy wrapper from a normal client rather than a global mode flag
const client = createClient();
await client.connect();

const legacyClient = client.legacy(); // callback-style API
legacyClient.set('key', 'value', (err, reply) => {
  if (err) throw err;
  console.log(reply);
});

// legacy() uses the parent client's RESP version. Under the RESP3 default,
// callbacks receive RESP3 shapes (doubles as numbers, hash-like replies as maps);
// pin `RESP: 2` on the parent if the callback code expects the old shapes.
// Prefer the promise-based client for all new code — legacy() exists
// purely as a migration bridge
```

---

## connect-redis — Express Session Storage

```ts
import session from 'express-session';
import { RedisStore } from 'connect-redis';
import { createClient } from 'redis';

const redisClient = createClient({ url: process.env.REDIS_URL });
redisClient.on('error', (err) => console.error('Redis Client Error', err));
await redisClient.connect();

const redisStore = new RedisStore({
  client: redisClient,
  prefix: 'myapp:sess:',   // namespaces session keys — important on shared Redis instances
  ttl: 86400,               // seconds; used when the session cookie has no explicit expiry
  disableTouch: false,       // false = TTL resets on every request (recommended default)
});

app.use(
  session({
    store: redisStore,
    resave: false,                 // required: don't re-save unchanged sessions
    saveUninitialized: false,      // recommended: don't create sessions until they have data
    secret: [
      process.env.SESSION_SECRET_CURRENT!,
      process.env.SESSION_SECRET_OLD!, // supports secret rotation without invalidating sessions
    ],
    rolling: true,                 // reset cookie expiration on every response
    name: 'sessionId',             // don't use the default 'connect.sid' — avoids fingerprinting
    cookie: {
      secure: process.env.NODE_ENV === 'production', // HTTPS only in prod
      httpOnly: true,
      sameSite: 'strict',
      maxAge: 24 * 60 * 60 * 1000, // 24 hours, in ms — note: ms here, seconds in ttl above
    },
  })
);

// If behind a load balancer/reverse proxy, required for secure cookies to work
app.set('trust proxy', 1);
```

```ts
// Dynamic TTL based on session content
const redisStore = new RedisStore({
  client: redisClient,
  ttl: (sess) => {
    // e.g. longer TTL for "remember me" sessions
    return sess.rememberMe ? 30 * 24 * 60 * 60 : 86400;
  },
});
```

```
Notes:
- If the session cookie has an explicit `expires` date, connect-redis uses
  that as the TTL instead of the `ttl` option.
- `prefix` appends to any prefix already set on the client itself — if your
  client has its own key prefix configured, account for the combined result.
- Use unique prefixes per application when multiple apps share one Redis
  instance — this scopes the bulk operations (`length`, `all`, `clear`)
  that express-session exposes to just your app's session keys.
- express-session does not update `req.session.cookie.expires` until the
  end of the request lifecycle — calling `session.save()` manually before
  that point uses the previous TTL value, not the one about to be set.
```

### connect-redis 10 vs 11

The v11.0.0 release notes list one substantive change: it drops CommonJS ("Use Bun for development and drop CommonJS support"). They list no `RedisStore` API or option changes, so the examples above apply to both versions — only how the package is loaded differs.

| | 10.0.0 | 11.0.0 |
|---|---|---|
| Module format | CommonJS and ESM | ESM only (`"type": "module"`; `exports` has only an `import` condition) |
| `import { RedisStore } from 'connect-redis'` | works | works |
| `require('connect-redis')` | works | throws `ERR_PACKAGE_PATH_NOT_EXPORTED` |
| `await import('connect-redis')` from CommonJS | works | works |
| Node engine | `>=22` | check the package's `engines` |

```ts
// ESM project (or TypeScript compiled to ESM): identical on 10 and 11
import { RedisStore } from 'connect-redis';

// CommonJS project on 10.x
const { RedisStore } = require('connect-redis');

// CommonJS project on 11.x: load it dynamically, so session setup becomes async
const { RedisStore } = await import('connect-redis');
```

What the ESM-only change means in practice:
- TypeScript compiled to CommonJS turns a static `import` into `require()`, which fails on 11. Check the compiler `module` setting and any bundler's externals handling.
- CommonJS Jest cannot load an ESM-only package without the experimental VM-modules flag, so tests that construct a real `RedisStore` need a config change.
- Staying on 10.x loses nothing functionally while the project is CommonJS; move to 11.x as part of an ESM migration, as its own change.

---

## Key Design Conventions

```ts
// Consistent namespace:entity:id pattern — makes SCAN patterns predictable
// and prevents accidental collisions between features
'user:1:profile'
'user:1:sessions'
'cache:product:42'
'cache:product:42:reviews'
'lock:job:sync-inventory'
'queue:emails:pending'
'rate-limit:api:user:1'

// Avoid overly long keys — they cost memory at scale; keep them
// descriptive but not verbose
// BAD: 'application:module:user-profile-data:user-id-12345:field-name-email'
// GOOD: 'user:12345:email'
```

---

## Common Patterns

### Rate Limiting

Redis 8.8+ has `INCREX`: one atomic command that increments, enforces a cap, and sets the window TTL only when the counter is created. A request that would exceed `upperBound` is rejected without touching the key, and the reply reports an applied increment of `0`.

```ts
// Redis 8.8+ (client method `increx`, returns [newValue, appliedIncrement])
async function checkRateLimit(userId: string, limit: number, windowSeconds: number): Promise<boolean> {
  const [, applied] = await client.increx(`rate-limit:${userId}`, {
    upperBound: limit,
    expiration: { type: 'EX', value: windowSeconds, ENX: true }, // ENX: set the TTL only if the key has none
  });
  return applied !== 0;
}
```

On servers older than 8.8, use `MULTI` so the increment and the TTL cannot be separated (a bare `INCR` followed by a separate `EXPIRE` leaves a key with no TTL if the process dies between them):

```ts
// Redis 7.0+ (EXPIRE ... NX)
async function checkRateLimit(userId: string, limit: number, windowSeconds: number): Promise<boolean> {
  const key = `rate-limit:${userId}`;
  const [count] = await client.multi().incr(key).expire(key, windowSeconds, 'NX').exec();
  return Number(count) <= limit;
}
```

### Distributed Lock (Simple)

Store a unique token as the lock value and release with a compare-and-delete, so a holder whose lock already expired cannot delete the next holder's lock.

```ts
import { randomUUID } from 'node:crypto';

async function acquireLock(resource: string, ttlMs: number): Promise<string | null> {
  const token = randomUUID();
  const result = await client.set(`lock:${resource}`, token, {
    condition: 'NX', // only set if not already present
    expiration: { type: 'PX', value: ttlMs }, // lock auto-releases if the holder crashes
  });
  return result === 'OK' ? token : null;
}

// Redis 8.4+ — delete only if the value still equals our token
// (`delEx` is marked experimental in node-redis)
async function releaseLock(resource: string, token: string): Promise<boolean> {
  const deleted = await client.delEx(`lock:${resource}`, { condition: 'IFEQ', matchValue: token });
  return deleted === 1;
}
```

Before 8.4, do the compare-and-delete in a Lua script instead:

```ts
const RELEASE_SCRIPT = `
  if redis.call('GET', KEYS[1]) == ARGV[1] then
    return redis.call('DEL', KEYS[1])
  end
  return 0
`;
await client.eval(RELEASE_SCRIPT, { keys: [`lock:${resource}`], arguments: [token] });
```

This is a single-node lock. For correctness guarantees across multiple Redis nodes, use a dedicated Redlock implementation.

### Cache-Aside

```ts
async function getProduct(id: string): Promise<Product> {
  const cacheKey = `cache:product:${id}`;
  const cached = await client.get(cacheKey);
  if (cached) return JSON.parse(cached);

  const product = await db.products.findById(id);
  await client.set(cacheKey, JSON.stringify(product), { expiration: { type: 'EX', value: 3600 } });
  return product;
}

async function invalidateProductCache(id: string): Promise<void> {
  await client.del(`cache:product:${id}`);
}
```

---

## Redis 8 Server Features

Redis 8 folds JSON, Search, Time Series, and the probabilistic types (Bloom, Cuckoo, Count-min, Top-k, t-digest) into core Redis — no separate modules — and adds vector sets. It is licensed under your choice of RSALv2, SSPLv1, or AGPLv3; the AGPLv3 option returned Redis to an OSI-approved license. Everything up to 8.10 is available on the baseline; later versions are tagged.

| Version | Highlights |
|---|---|
| 7.4 | Hash field TTL: `hExpire`, `hTTL`, `hPersist` |
| 8.0 | `hGetEx`, `hSetEx`, `hGetDel`; ACL categories (`@read`, `@write`, ...) now include the module commands, so a user with `+@all -@write` can no longer run `JSON.SET` |
| 8.2 | `xAckDel`, `xDelEx`; `BITOP` `DIFF`/`DIFF1`/`ANDOR`/`ONE`; `CLUSTER SLOT-STATS`; `OVERWRITTEN` and `TYPE_CHANGED` keyspace events |
| 8.4 | `SET ... IFEQ`/`IFNE`/`IFDEQ`/`IFDNE`, `delEx`, `digest`, `mSetEx`; `XREADGROUP ... CLAIM`; atomic slot migration (`CLUSTER MIGRATION`) |
| 8.6 | `XADD` idempotency (`IDMP`/`IDMPAUTO`); `volatile-lrm` and `allkeys-lrm` eviction; `HOTKEYS`; TLS-certificate client authentication |
| 8.8 | `increx`; Array data type; `xNack`; `COUNT` aggregator for `ZUNION`/`ZINTER`; hash-field keyspace notifications |
| 8.10 | Compact hashes (a memory-saving hash encoding); `BACKUP`; `lMoveM`/`blMoveM`; `sUnionCard`/`sDiffCard`; `XREAD`/`XREADGROUP` `MAXCOUNT`/`MAXSIZE` |
| 8.12+ (GA 2026-11; client 6.4+) | Set-member expiry (`sAddEx`, `sExpire`, `sTTL`, ...); compressed bitmaps and `bitRangeIntArray`; `BLESS` (eviction protection); `zMove`/`zMoveMember`/`bzMove` |

```ts
// 8.0+: write hash fields and set their TTL in one call
await client.hSetEx('session:abc123', { userId: '42', csrf: 'x9f' }, { expiration: { type: 'EX', value: 1800 } });

// 8.0+: read fields and slide the TTL (the reply array matches the field order)
const [userId] = await client.hGetEx('session:abc123', ['userId'], { expiration: { type: 'EX', value: 1800 } });

// 8.0+: fetch and delete atomically — one-time tokens
const [otp] = await client.hGetDel('session:abc123', ['otp']);

// 7.4+: expire individual hash fields
await client.hExpire('user:1', ['sessionToken'], 300);
```

**Keep the server patched.** Minor tags such as `redis:8.10-alpine` float across patch releases, but a running container only picks one up when you pull the image again and recreate it. Patch releases regularly carry security fixes (8.10.3 fixed a heap overflow when propagating a `PUBLISH` larger than 4 GB over the cluster bus).

**Managed hosts may lag.** Managed Redis-compatible services and forks (for example Valkey-based offerings) often trail Redis 8.x and may not implement Redis-8-only commands such as `INCREX`, `DELEX`, or `HGETEX`. Confirm the minimum version a command needs against the host you deploy to before relying on it, and fall back to the older pattern shown in "Common Patterns" where the host is older.

---

## Reference Files

Load these when the task goes deeper than the summaries above:

- **`references/data-structures.md`** — deep patterns for each Redis data type: hash field TTL and `HGETEX`/`HSETEX`, sorted set ranking patterns, set member expiry, streams (`XADD`/`XREAD`, idempotency, `XACKDEL`), HyperLogLog, geospatial commands, bitmaps
- **`references/production-ops.md`** — connection resilience, health checks, monitoring (`INFO`, `SLOWLOG`, `HOTKEYS`), memory management and eviction policies, persistence (RDB vs AOF), container setup, standalone vs cluster, ACLs and hardening

> Socket.IO's Redis adapter (`@socket.io/redis-adapter`): see the **socket.io** skill, not this one.

*Last Updated: 2026-11-24*
