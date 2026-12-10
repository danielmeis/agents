# WordPress Security

Use when writing or reviewing plugin, theme, block, AJAX, or REST code. For plugin structure and general guardrails, also see the `wp-plugin-development` skill's `references/security.md` if it is installed; this file covers the points agents most often miss.

## Requests that change state

- A nonce proves intent (CSRF), not permission. Verify the nonce **and** call `current_user_can()` with the most specific capability for the action.
- Capability checks go on the specific object when one is involved: `current_user_can( 'edit_post', $post_id )`, not just `edit_posts`.
- `wp_ajax_nopriv_*` handlers run for anyone on the internet. Treat them as public endpoints and keep them minimal.
- Verify nonces and capabilities **before** reading or acting on any other input.

## REST routes

- Always set `permission_callback`. Use `__return_true` only for data that is intentionally public, and say so in a comment.
- The callback must check the capability for the specific resource, not only that the user is logged in.
- Declare `args` with `type`, `required`, `sanitize_callback`, and `validate_callback`; do not read raw `$request->get_params()`.
- Do not return fields the caller should not see. Shape the response explicitly.

## Input and output

- Sanitize or validate on input; escape on output. Escaping is the last step before printing, in the context of the sink:
  - `esc_html()` text, `esc_attr()` attributes, `esc_url()` URLs, `esc_textarea()` textarea content
  - `wp_kses()` or `wp_kses_post()` for allowed HTML; `wp_json_encode()` for data passed to scripts
- ACF and block field values are user-controlled output. Escape them in the template; do not echo `get_field()` or block attributes raw. Values from the options table, post meta, and the database are not trusted either.
- Use `wp_unslash()` before sanitizing `$_POST`, `$_GET`, and `$_REQUEST` values, and read explicit keys only.

## Database

- Use `$wpdb->prepare()` with placeholders for any query containing a variable. Use `%i` for identifiers where supported, and allowlist table and column names otherwise.
- Use `$wpdb->esc_like()` for `LIKE` patterns.
- Prefer core APIs (`WP_Query`, `get_posts`, `update_post_meta`) over raw SQL.

## Outbound requests and redirects

- Use `wp_safe_remote_get()` / `wp_safe_remote_post()` instead of `wp_remote_get()` / `wp_remote_post()` when the URL is influenced by a user or third-party data. The safe variants reject private and loopback hosts, but still allowlist hosts yourself.
- Use `wp_safe_redirect()` for any redirect target that comes from a request, and call `exit` after it.

## Files and uploads

- Use WordPress APIs (`wp_handle_upload`, `wp_check_filetype_and_ext`) and an allowlist of MIME types. The file extension alone proves nothing.
- Never build file paths from request input. Resolve with `realpath()` and confirm the result is inside the intended directory.

## Public-facing hygiene

- Do not expose usernames or user IDs via public REST routes or author archives unless intended.
- Do not print `WP_DEBUG` output, stack traces, or filesystem paths in production.
- Direct-access guard at the top of PHP files that should not run standalone: `defined( 'ABSPATH' ) || exit;`.

*Last Updated: 2026-12-10*
