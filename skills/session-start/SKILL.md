---
name: session-start
description: >
  Use this skill FIRST, on the very first turn of every new chat session,
  before any other tool call, file read, or reply — including when the first
  message looks trivial, mechanical, or attaches another skill or prompt with
  explicit instructions. It loads the workspace base instructions and the
  grill-me skill, and requires an assessment verdict (Proceed as written /
  Proceed with changes / Don't proceed as written) before implementing any
  ticket or request. Load it once per session; do not reload it on later
  turns. NOT for mid-session tasks — see the grill-me skill for per-change
  interviewing.
argument-hint: "[first request of the session]"
---

# Session Start

> Runs once, on the first turn of a session. Do these steps before the user's actual task, even if that task arrives with its own skill or prompt attached.

## Step 1: Load the Base Context

1. Read `instructions/copilot-instructions.md` in full. It is only path-listed in context, not inlined, unless the file is already open.
2. Load and run the `grill-me` skill.
3. Do both before any other tool call or reply, apart from loading this skill.

## Step 2: Announce It

Start the first response with exactly one visible line:

- `Session start: read instructions, loaded grill-me`
- or, if something was skipped: `Session start: skipped <what> because <reason>`

Only a user opt-out ("no grilling," "just do it") justifies skipping `grill-me`. Any other skip must be announced in that line, never done silently.

## Step 3: Assess the Request First

Every incoming request (ticket or direct) starts with an assessment of the request itself, before implementing.

- A ticket highlights an issue or requested update. It is a focus, NOT a concrete path to follow to the letter.
- Always do what is best for the systems being updated and for the users who will use or be affected by the change.
- If the requested approach (from the user or a ticket) would cause a conflict, regression, security/data risk, or degrade UX, PUSH BACK before implementing it as written: state the problem, propose the better approach, and ask which to take when the choice is material. Never silently implement the harmful version, and never silently swap in a different one.
- This overrides the default "implement as asked / don't go beyond the request" bias. Scope is still kept tight, but the assessment and any pushback come first.

### Report Format

Report the assessment explicitly in the first substantive reply, before asking questions or editing. State it even when the answer is "as written"; it must never be implicit in the questions or the code.

1. Open with a verdict, using exactly one of: **Proceed as written**, **Proceed with changes** (list them), or **Don't proceed as written** (explain why and propose the alternative).
2. Then, kept short:
   - how you read the request, in one sentence, including its scope of effect (this instance or site-wide, code or data); if the request is a question ("how can I…?"), answer it and stop instead of building
   - what holds up
   - gaps or risks found in the code beyond what the request wrote
   - anything you will do differently from its wording, and why
   - what you need from the user (decisions, restarts, browser, approvals)
3. If you find related code with the same problem that the request does not mention, list it and ask whether to include it before widening scope.

## Common Pitfalls

- Skipping Step 1 because the first message already attaches a skill file or looks trivial.
- Making any other tool call before the Step 1 reads.
- Skipping `grill-me` without a user opt-out, or skipping silently.
- Leaving the verdict implicit in the questions or the code instead of stating it first.
- Skipping the one-sentence reading of the request, so a misunderstanding surfaces only after the work is built.
- Reloading this skill on later turns.

*Last Updated: 2026-12-15*
