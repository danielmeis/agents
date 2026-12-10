# API Security

Use when building or reviewing HTTP/REST endpoints, webhooks, token handling, uploads, or outbound requests.

## Authorization (object-level)

- Every endpoint that takes a resource ID must confirm the caller owns it or holds a role that permits the action. A valid login or token is not enough (IDOR / broken object-level authorization).
- Check authorization in one shared place (middleware or policy function) so a new route cannot forget it.
- Enforce function-level rules too: an admin-only action must be denied for a normal user even when they know the URL.
- Return the same response for "not found" and "not yours" when revealing existence would leak information.

## Mass assignment and response shaping

- Pick allowed fields explicitly on input; never pass a whole body into create or update calls. Role, owner, price, and status fields must not be client-settable.
- Build responses from an explicit allowlist of fields. Strip password hashes, tokens, internal IDs, and other users' data.

## Validation

- Validate body, query, params, and headers against a schema. Reject unknown fields or ignore them deliberately.
- Reject oversize bodies and unexpected content types. Cap list sizes and require pagination limits and maximum page depth.
- Respond with 400 or 422 plus structured details for invalid input.

## Tokens and sessions

- Keep access tokens short-lived and rotate refresh tokens. Verify signature, expiry, issuer, and audience; never accept an `alg: none` token or take the algorithm from the token header.
- Store API keys and refresh tokens hashed, show them once at creation, and support rotation and revocation.
- Cookies for sessions: `httpOnly`, `secure`, and `sameSite` `lax` or `strict`.
- Scope tokens and keys to the minimum permissions.

## Webhooks

- Verify the provider's signature over the raw body, using a constant-time comparison and a stored secret.
- Reject stale timestamps to prevent replay, and deduplicate by event ID so retries are idempotent.
- Return quickly and process asynchronously. Do not trust fields in the payload to authorize anything without checking against your own records.

## Outbound requests (SSRF)

- If a user can influence a URL, allowlist scheme and host, resolve DNS and reject private, loopback, and link-local addresses (including cloud metadata addresses), and disable redirects.
- Set timeouts and response size limits on every outbound call.

## Rate limiting and abuse

- Limit generally, and limit authentication, password reset, and signup endpoints strictly.
- Key limits on the right identity (account, API key, IP) for the endpoint.
- Use a shared store when more than one process serves traffic; return `429` with a `Retry-After` header.
- Make retries safe: idempotency keys on non-idempotent operations that clients may retry.

## CORS and headers

- Allow an explicit origin list from configuration. Never combine `*` with credentials.
- Send security headers on responses (HSTS, `X-Content-Type-Options`, a tightened CSP for anything serving HTML).

## Uploads

- Allowlist MIME types, cap size, verify content (magic bytes) when it matters, generate the stored filename, and store outside the web root or in object storage with private access.

## Redirects

- Redirect only to an allowlisted host or a relative path. Check login, logout, and paywall return-URL parameters. In WordPress use `wp_safe_redirect()`.

## XML and deserialization

- Parse XML and feeds with external entities and DTD loading disabled. Cap document size and nesting depth.
- Never call `unserialize()` on data that crossed a trust boundary; use JSON. Avoid `eval`, `extract`, and `include` with variable paths.
- Bound regexes applied to user input to avoid catastrophic backtracking.

## Non-HTTP entry points

- Treat WP-CLI arguments, cron and queue payloads (Action Scheduler, SQS), and webhook-triggered jobs as untrusted input. Validate them and re-check authorization instead of assuming the enqueuer was trusted.

## Supply chain and CI

- Review lockfile diffs. A lockfile change with no manifest change, a new package with `postinstall` scripts, or a near-miss package name is a finding.
- In GitHub Actions, pin third-party actions to a commit SHA, set least-privilege `permissions`, and avoid `pull_request_target` with untrusted checkouts. Never echo secrets into logs.

## Logging and errors

- Log authentication failures, authorization denials, and administrative actions with a request ID.
- Never log secrets, tokens, or full personal or payment data.
- Do not send emails, user IDs, subscription details, or push tokens as analytics parameters or ad targeting values. Trackers and ad personalization must respect the consent state (GDPR, CCPA/CPRA).
- Error bodies are generic and use a consistent shape; internals go to server logs only.

*Last Updated: 2026-12-10*
