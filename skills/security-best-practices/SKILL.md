---
name: security-best-practices
description: >
  Security decision rules for web and API code: what to do always, what to
  ask the developer about first, and what never to do. Use when writing or
  reviewing REST/HTTP endpoints, WordPress hooks, AJAX handlers, or block and
  field output; authentication, sessions, tokens, or permission checks;
  per-resource authorization; database queries; form handlers; file uploads;
  webhooks or third-party API calls; CORS, rate limiting, or secrets;
  gated content, caching of personalized responses, feeds, native or hybrid
  app deep links and token storage, dependency or CI changes. Trigger
  even when the user doesn't say "security," e.g. "add a login route,"
  "add an endpoint," "save this upload," "register a REST route," "handle this
  webhook," or "review this PR."
---

**FIRST ACTION:** Say “Loading Security Best Practices skill.” (Skip this when another skill, such as `code-review`, loaded you. See Review Mode.)

# Security Best Practices

Rules for code that crosses a trust boundary. This skill covers decisions agents tend to skip; it does not restate textbook hardening (parameterized queries, output escaping, password hashing, HTTPS), which still applies.

Open a reference only when you reach that code:

- [references/wordpress.md](references/wordpress.md): WordPress plugins, themes, blocks, AJAX, REST routes.
- [references/api.md](references/api.md): HTTP/REST APIs, webhooks, tokens, uploads, outbound requests, redirects, XML and deserialization, supply chain and CI, non-HTTP entry points.
- [references/gated-content-and-caching.md](references/gated-content-and-caching.md): entitlement leaks, caching of gated or personalized responses, feeds, third-party scripts.
- [references/client-apps.md](references/client-apps.md): native and hybrid apps (iOS, Android, React Native), the API they call, token storage, deep links, WebViews.

## Review Mode

When loaded by a review (for example `code-review`) rather than for writing code:

- Do not announce the skill load.
- Treat Red Flags and Verification as the checklist, and report each hit as a finding with file and line, a severity (Critical, High, Medium, Low), and the fix.
- Treat **Ask First** items as findings marked "needs developer sign-off". Do not pause the review to wait for approval.
- Read removed lines as closely as added ones. A deleted permission check, nonce, or validator, a weakened schema, a widened CORS list, or a `permission_callback` changed to always-true is a regression.
- Trace input from source to sink across files and callers, not only within the diff.
- Check that the denied paths (unauthorized, wrong owner, invalid input) have tests, not only the happy path.
- State what you could not verify, such as a caller outside the diff or behavior behind a cache.
- If nothing in the diff crosses a trust boundary, say so. Do not list protections that exist elsewhere.

## Always Do

- Treat every value from a request, webhook, third-party API, or another process as hostile. Validate it at the boundary against an allowlisted schema, and use only the parsed value afterward.
- Check authorization on every request for the specific resource: the caller must own it or be explicitly permitted. Authentication alone is not enough.
- Pair every state-changing endpoint with both a CSRF defense (nonce or SameSite cookie) and a permission check. A nonce is not authorization.
- Read explicit fields from input. Never pass a whole request body or `$_POST` into a model, query, or option update (mass assignment).
- Escape or encode at output, with the function that matches the context.
- Return generic errors to clients; log details server-side without secrets or personal data.
- Back rate limits with a shared store once more than one process serves traffic. In-process counters multiply the limit by the number of instances.
- Put timeouts and a size cap on every outbound call and every inbound body.

## Ask First (Requires Developer Approval)

- Adding or changing an authentication or session flow
- Changing CORS, CSP, or other security headers
- Adding a file upload handler
- Storing a new category of sensitive data (personal, payment, credentials)
- Adding an outbound integration that fetches URLs a user can influence
- Registering a public (unauthenticated) route or AJAX action
- Granting or widening roles, capabilities, or API scopes
- Changing rate limits or throttling
- Staying on a weaker option because the other side cannot upgrade yet. State the risk and the upgrade path, then wait.

State what changes, the risk, and the safer alternative, then wait.

## Never Do

- Never commit secrets, or log tokens, passwords, or full payment data. If a secret reached a remote, rotate it first, then purge history.
- Never rely on client-side validation, hidden fields, or a role claim in a client-supplied token as a security boundary.
- Never leave a route's permission check as an always-true placeholder.
- Never build SQL, shell commands, or file paths from input strings.
- Never store auth tokens in client-accessible storage when a `httpOnly` cookie will do.
- Never expose stack traces, internal IDs, or sensitive fields in responses.
- Never use a wildcard CORS origin together with credentials.
- Never resolve an incompatibility by weakening security: no downgrading to an older hash, TLS version, or cipher (SHA-1, MD5, TLS 1.0/1.1), no disabling certificate verification (`verify=False`, `--insecure`), no loosening a permission or header to make something work. Offer a way to upgrade the other side instead.

## Red Flags

- A public route, AJAX action, or webhook with no authentication, signature check, or permission check
- A handler that checks a nonce or login but not whether the user may act on that specific record
- A resource ID taken from the request and used without an ownership check
- A full request body spread into an update call
- A server-side fetch of a user-supplied URL with no host allowlist
- A rate limiter held in process memory behind more than one instance
- Secrets in source, `.env` files, or example config that contains real values
- Raw user HTML or field output printed unescaped
- Gated (paywalled or subscriber) content returned by a REST, feed, search, or app API endpoint without an entitlement check
- A personalized or gated response served through a shared cache or CDN without a cache key or `Vary` that separates users
- A redirect target taken from a request parameter without an allowlist
- XML, feed, or serialized input parsed with external entities enabled, or passed to `unserialize`
- A new dependency with install scripts, a lockfile change with no matching manifest change, or a CI workflow that widens `permissions` or uses `pull_request_target`
- User IDs, emails, or tokens sent to analytics, ad targeting, or logs
- A fix that works by weakening security: certificate verification off, an older TLS version or hash pinned, a check or permission relaxed to make a tool or integration work

## Verification

Before saying the work is done:

- [ ] Every new route or handler has an authentication or signature check, a permission check, and a per-resource check where applicable
- [ ] Input is validated against a schema at the boundary; unknown fields are rejected or ignored
- [ ] Output is escaped for its context
- [ ] Errors to the client are generic; details are logged server-side
- [ ] Rate limits and size caps exist on public and authentication endpoints
- [ ] No secrets in the diff (`git diff` and untracked files)
- [ ] New dependencies were checked for advisories (`npm audit`, `composer audit`) and pinned
- [ ] Gated content and personalized responses are not exposed through any alternate route (REST, feed, search, app API) or shared cache
- [ ] No fix weakened a security setting to resolve an incompatibility
- [ ] Anything under Ask First was raised with the developer

*Last Updated: 2026-12-19*
