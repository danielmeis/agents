---
name: my-private-skill
description: >
  Load [Project Name] context. Use when working in ~/Websites/[folder] on
  [what the project does] — [its actual framework/runtime/DB, e.g. "Next.js
  16 + PostgreSQL"]. Not to be confused with [similarly-named sibling
  project], which uses [different stack].
argument-hint: "[optional placeholder hint shown in chat when invoked as /my-private-skill]"
user-invocable: optional true/false            # defaults to true; false = hidden from / menu but still auto-loaded
disable-model-invocation: optional true/false  # default: false; true = manual /slash only, never auto-loaded
---

<!--
  DELETE THIS COMMENT BLOCK once the description above is filled in for real.
  Template for a private skill (kept in local/skills/, never shared). It is
  written for a PROJECT skill; for any other private skill (workflow, domain
  knowledge, environment notes), rewrite the description and replace the
  project-only parts of the body: Location, Status, Not to be confused with,
  Tech Stack.
  Description-writing checklist — full methodology at
  https://agentskills.io/skill-creation/optimizing-descriptions:
  - name+description are the ONLY signal used to decide whether to
    auto-load the skill (preloaded for every skill; body read once
    triggered) — keep the real description under 1024 chars.
  - Project skills: the strongest trigger is the file path itself. State
    "Also load when the active file/task is under ~/Websites/[folder]"
    rather than relying on the project name being mentioned.
  - Other private skills: name the concrete task, tool, or symptom that
    should trigger it, e.g. "Use when debugging X" or "Use when running Y".
  - If a similarly-named sibling exists (a "-prototype", "-v2", or
    otherwise easily-confused folder or tool), name it and how it differs
    (different stack, different status) — the single biggest source of
    misapplied guidance is two things that look related but run
    different frameworks/DBs/versions.
  - Don't restate generic tech-skill content here (Next.js/React/Redis/etc.
    best practices already live in their own skills) — this skill is for
    facts unique to THIS project or setup. Cross-reference tech skills by
    their exact `name:` field instead of duplicating their content.
  - Keep tech-stack versions current — a stale version claim here is worse
    than none, since it can contradict what the paired tech skill actually
    verifies against package.json.
  - Leave auto-invocation on (the default) so the description's trigger
    loads the skill ambiently. Set `disable-model-invocation: true` only
    for skills you want to run solely via a /slash command.
  - The `user-invocable` and `disable-model-invocation` values above are
    placeholders, not valid YAML booleans. Set each to `true`/`false`, or
    delete the line to keep the default.
-->

# [Project Name]

**Location:** `~/Websites/[folder]`
**Status:** Active / Maintenance / Archived
**Not to be confused with:** [any similarly-named sibling project and how it differs, or delete this line if none]

## Overview
One paragraph: what this project does and who uses it.

## Tech Stack
- **Runtime / Language:**
- **Framework:**
- **Database:**
- **Other tools:**

## Architecture Patterns
Key architectural decisions, folder layout, and design patterns in use.

## Project-Specific Rules
Conventions or constraints unique to this project (naming, file structure, API patterns, etc.).

## Development Workflow
Common commands, local setup, how to run tests.

## Common Tasks
How to add a feature, deploy, run migrations, etc.

---

*For workspace-wide standards, see `instructions/copilot-instructions.md`.*
*For framework/language best practices, see the relevant tech skill (e.g. nextjs, react, typescript) instead of duplicating them here.*
*Last Updated: YYYY-MM-DD*
