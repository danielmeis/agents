# agents

A portable VS Code Copilot configuration — shared skills (knowledge and `/slash-command` task skills) and always-on base instructions. Shared content is version-controlled and syncs via `git pull`. Machine-specific content lives in `local/` (gitignored).

If you cloned this repo rather than maintain it, treat `skills/` and `instructions/` as shared content you pull from, and put your own skills in `local/skills/` (see [Machine Setup](#machine-setup)).

## Assumptions
- You have VS Code installed with the Copilot Chat extension
- Your root workspace directory is `~/Websites/agents` (or adjust paths to match your clone location)
- Skills such as `ticket-writing` assume you use Atlassian Jira for ticketing and GitHub for code hosting. Adjust as needed for your workflow.
- There are no guarantees that these skills are the best way for you to work. You may use them as a starting point and adapt as needed.

- **Always fully read a skill before using it — do not assume it is correct or complete**.

**After adding, removing, or renaming skills, start a fresh Copilot session — skill discovery runs at session start.**

---

## Structure

```
agents/
├── instructions/
│   └── copilot-instructions.md        # Always-on base rules, registered as an instructions file
├── helpers/
│   ├── session-start.md               # Example user-memory note that makes the agent read the instructions first
│   └── setup-agent-skills.sh          # Symlinks skills + instructions into ~/.agents/ for any Agent Skills harness
├── skills/                            # Shared skills — synced across machines via git (each folder holds a SKILL.md)
│   ├── _template/
│   │   └── SKILL-template.md          # Starter template for new skills
│   ├── code-review/                   # /code-review (task skill)
│   ├── grill-me/
│   ├── mariadb/
│   ├── nextjs/
│   ├── pull-request/                  # /pull-request (task skill)
│   ├── react/
│   ├── redis/
│   ├── release-notes/                 # /release-notes (task skill)
│   ├── security-best-practices/
│   │   ├── SKILL.md                   # Always / Ask First / Never rules, plus a Review Mode used by /code-review
│   │   └── references/                # Opened on demand by topic
│   │       ├── api.md                 # HTTP/REST, tokens, webhooks, uploads, SSRF, redirects, XML, supply chain, logging
│   │       ├── client-apps.md         # Native and hybrid apps (iOS, Android, React Native) and the API they call
│   │       ├── gated-content-and-caching.md  # Entitlement leaks, shared-cache and Vary issues, feeds
│   │       └── wordpress.md           # Plugins, themes, blocks, AJAX, REST routes
│   ├── session-start/                 # Auto-loaded on the first turn of a session (reads instructions, loads grill-me)
│   ├── socketio/
│   ├── ticket-writing/                # /ticket-writing (task skill)
│   ├── typescript/
│   ├── wordpress/
│   ├── wordpress-router/
│   ├── wp-abilities-api/
│   ├── wp-block-development/
│   ├── wp-block-themes/
│   ├── wp-patterns/
│   ├── wp-performance/
│   ├── wp-plugin-development/
│   ├── wp-plugin-directory-guidelines/
│   ├── wp-rest-api/
│   └── wp-wpcli-and-ops/
└── local/                             # GITIGNORED — machine-specific; only local/skills/_template/ and the .conf.example are tracked
    ├── plans/                         # Ephemeral execution plans
    ├── pull-requests/                 # Saved PR drafts
    ├── setup-agent-skills.conf.example  # Copy to setup-agent-skills.conf and add your extra skill repos
    └── skills/                        # Local skills — private to this machine
        ├── _template/
        │   └── PRIVATE-SKILL-template.md  # Starter template for private skills (project or otherwise)
        └── my-private-skill/
            └── SKILL.md
```

---

## Knowledge Skills vs. Task Skills

Everything is a skill (`skills/my-skill/SKILL.md`). Prompt files (`*.prompt.md`) are no longer used. Two kinds of skill, controlled by frontmatter:

| | **Knowledge skill** | **Task skill** |
|---|---|---|
| **Purpose** | Load domain knowledge — *how to think about a topic* | Trigger a task workflow — *how to do an action* |
| **Examples** | `react`, `mariadb`, `wp-rest-api` | `code-review`, `pull-request`, `ticket-writing`, `release-notes` |
| **Frontmatter** | defaults | `disable-model-invocation: true` |
| **Invoked by** | Agent loads it when context is relevant; or explicitly requested | `/slash-command` in Copilot Chat |
| **Content** | Reference material, patterns, conventions | Step-by-step instructions for a specific task |
| **Loaded automatically?** | Proactively by the agent when relevant | Only when you invoke the slash command |

**Rule of thumb:** If you're describing *knowledge*, leave auto-invocation on. If you're describing *a task to perform*, set `disable-model-invocation: true` so it only runs when you call it. See `skills/_template/SKILL-template.md` for all frontmatter options (`argument-hint`, `user-invocable`).

---

## Naming Conventions

- **Structure:** a directory named after the skill containing a `SKILL.md` file
- **Example:** `skills/my-skill/SKILL.md`
- **Directory and `name` frontmatter field:** kebab-case, all lowercase, and identical to each other — camelCase is not supported
- **Invocation:** `/my-skill` slash command in Copilot Chat; the agent also auto-loads the skill when relevant unless `disable-model-invocation: true`
- Use `SKILL.md` exactly (uppercase name) for cross-platform consistency

---

## Agent Skills Setup

The VS Code Local agent harness is deprecated and will be removed by **February 2027** ([migration guide](https://code.visualstudio.com/docs/agent-customization/migrate-customizations#_move-customizations-from-configured-locations)). Skills are linked into `~/.agents/skills/`, the harness-neutral personal skills location read by Copilot (CLI and VS Code), Codex, and other [Agent Skills](https://agentskills.io) harnesses — so the same setup works regardless of the harness or IDE in use. The old `chat.agentSkillsLocations` and `chat.instructionsFilesLocations` settings are no longer needed and this repo no longer uses them.

**Critical: adjust the paths to point to the agents repo.**

"chat.agentSkillsLocations": {
    "~/Websites/agents/skills": true,
    "~/Websites/agents/local/skills": true
},

Run the setup script to wire everything up:

```bash
helpers/setup-agent-skills.sh
```

It creates one directory symlink per source root, mirroring the repo layout inside the harness's native locations:

```
~/.agents/instructions               -> ~/Websites/agents/instructions
~/.copilot/instructions              -> ~/Websites/agents/instructions
~/.agents/skills/agents/skills       -> ~/Websites/agents/skills
~/.agents/skills/agents/local/skills -> ~/Websites/agents/local/skills
```

Because the links are directory-level, `git pull` is the entire update workflow — skills added, removed, or renamed in the repo appear automatically in the next agent session, with no re-sync step. The script is idempotent: re-running it updates existing symlinks in place (`ln -sfn`) and never overwrites anything that is not a symlink, so hand-installed skills are safe.

Paths can be overridden per machine via environment variables (`AGENTS_DIR`, `COPILOT_DIR`, `AGENTS_INSTRUCTIONS`, `AGENTS_SKILLS`, `LOCAL_SKILLS`, `LOCAL_CONF`); defaults derive from the script's own location, so any clone path works. Additional personal skill repos go in `local/setup-agent-skills.conf` (gitignored) — copy `local/setup-agent-skills.conf.example` to that name and add one `link_skill_repo <group> <skills dir>` call per repo, which links it as `~/.agents/skills/<group>/skills`.

Migrating from the older `~/.copilot/` layout: the script does not remove old links. Delete the symlinks under `~/.copilot/skills/` by hand, otherwise Copilot discovers every skill twice. `~/.copilot/instructions` is the exception: the script now recreates it on purpose, because Copilot still warns about migrating from it while `~/.agents/instructions` is not yet recognized. Both links point at the same folder, so the instructions may load twice (once natively, once via `session-start`); this is harmless and transitional.

Note: Claude Code only discovers skills one level deep (`~/.claude/skills/<name>/SKILL.md`), so the nested group layout is not picked up there.

Note: `~/.copilot/agents/` is reserved by the Copilot harness for custom agent files (`*.agent.md`) — do not place skills there. This repo does not ship any custom agents yet.

### Verify the migration

In VS Code, run **Chat: Open Customizations** from the Command Palette and check the **Migrations** tab — correctly placed skills show no pending migrations, and misplaced locations appear under **Needs attention**. Then start a fresh Copilot session and confirm the skills and instructions are listed.

---

## How `instructions/copilot-instructions.md` Works

The setup script links `~/.agents/instructions` (and, transitionally, `~/.copilot/instructions`) to this repo's `instructions/` folder. The `~/.agents` location is not auto-discovered by any harness, so the instructions are loaded through the `session-start` skill, which reads `~/.agents/instructions/copilot-instructions.md` by explicit path on the first turn of every session. This keeps the instructions harness-neutral and applies them in any workspace with no per-workspace settings. A fresh chat session is required after first running the setup script.

---

## Machine Setup

### 1. Clone and open

Clone this repo and add it as a folder in your `.code-workspace` file:
**Critical: examples assume your agents repo is ~/Websites/agents/**

```json
{
    "name": "Agents",
    "path": "Websites/agents"
}
```

### 2. Run the setup script

```bash
~/Websites/agents/helpers/setup-agent-skills.sh
```

This creates the `~/.agents/` symlinks described in [Agent Skills Setup](#agent-skills-setup). Re-run it any time — it is idempotent. If your clone lives somewhere other than `~/Websites/`, set the path environment variables documented in the script header.

### 3. Create `local/` directories

```bash
mkdir -p ~/Websites/agents/local/skills
mkdir -p ~/Websites/agents/local/pull-requests
mkdir -p ~/Websites/agents/local/plans
```

### 4. Add local private skills

Create a skill folder per topic or project in `local/skills/`. Copy `local/skills/_template/PRIVATE-SKILL-template.md` into `local/skills/<skill-name>/SKILL.md` and adapt it for a project or any other private skill. Each becomes a `/slash-command` unless `user-invocable: false`:

```
local/skills/my-private-skill/SKILL.md   →  /my-private-skill
```

This repo is public, so `local/skills/` can be its own separate private git repo to keep company or project skills out of it.

### 5. Per-machine differences

The `agents` repo is identical on every machine. Only `local/` content differs:
- Add local skills for that machine's projects
- Add local domain knowledge skills relevant to that machine's work
- The setup script's symlinks point at that machine's clone path (override via environment variables if it differs)

---

## Usage

| Command | Argument | Purpose |
|---|---|---|
| `/code-review` | Ticket and short description, plus `uncommitted`, `last N commits`, or `startHash..endHash` | Review work for security (loads `security-best-practices` when a trust boundary is touched), code quality, and best practices |
| `/pull-request` | `[ticket-number]` | Write a PR from actual git commits |
| `/ticket-writing` | Describe the bug or enhancement in your own words | Write a ticket as Project Manager, Product Owner, or QA |
| `/release-notes` | Jira subdomain or full Atlassian URL | Format GitHub release notes |

Each task skill takes its input as text after the command; the `argument-hint` in its frontmatter shows what it expects.

---

## Third-Party Content

The `wordpress-router` and `wp-*` skills (`wp-abilities-api`, `wp-block-development`, `wp-block-themes`, `wp-patterns`, `wp-performance`, `wp-plugin-development`, `wp-plugin-directory-guidelines`, `wp-rest-api`, `wp-wpcli-and-ops`) come from [WordPress/agent-skills](https://github.com/WordPress/agent-skills), which is licensed GPL-2.0-or-later. They are not covered by this repo's MIT license. Everything else is under this repo's [LICENSE](LICENSE).

*Last Updated: 2026-12-10*
