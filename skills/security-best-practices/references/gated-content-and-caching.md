# Gated Content and Caching Security

Use when code serves gated, subscriber-only, or personalized content through pages, APIs, feeds, or search, or touches entitlement checks, metering, rate limiting, or caching.

## Entitlement leaks

- Gated body content must be checked against entitlement on every surface that can return it: page HTML, REST and cached REST routes, feeds, search results, and app API responses.
- When adding a new field or route that returns post content, confirm it returns the teaser only for non-entitled callers.
- Never trust a client-supplied flag (cookie, header, query param, app state) as proof of subscription or meter state. Check server-side.
- Metering and entitlement checks must fail closed.

## Caching

- Do not cache a personalized or gated response under a key shared with anonymous users. Vary by what changes the response, or bypass the cache.
- Do not build cache keys or `Vary` from unvalidated headers or query params (cache poisoning). Allowlist the params that affect the response.
- Do not put per-user data in responses served from a public CDN path. Set `Cache-Control: private` or `no-store` where needed.

## Feeds and third-party content

- Escape or sanitize all feed fields, including titles, bylines, and captions. Treat content from syndication partners and ingestion pipelines as untrusted.
- Third-party ad and tag scripts run with page privileges. Do not pass them tokens, user IDs, or emails, and keep CSP and `sandbox` on iframes consistent with that.

*Last Updated: 2026-12-10*
