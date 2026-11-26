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
│   └── setup-copilot-skills.sh        # Symlinks skills + instructions into ~/.copilot/ for the Copilot harness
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
│   ├── session-start/                 # Auto-loaded on the first turn of a session (reads instructions, loads grill-me)
│   ├── socketio/
│   ├── ticket-writing/                # /ticket-writing (task skill)
│   ├── typescript/
│   ├── wordpress/
│   ├── wordpress-router/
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
    ├── setup-copilot-skills.conf.example  # Copy to setup-copilot-skills.conf and add your extra skill repos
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

## Copilot Harness Setup

The VS Code Local agent harness is deprecated and will be removed by **February 2027** ([migration guide](https://code.visualstudio.com/docs/agent-customization/migrate-customizations#_move-customizations-from-configured-locations)). The Copilot harness discovers customizations natively from `~/.copilot/` — the old `chat.agentSkillsLocations` and `chat.instructionsFilesLocations` settings are no longer needed and this repo no longer uses them.

Run the setup script to wire everything up:

```bash
helpers/setup-copilot-skills.sh
```

It creates one directory symlink per source root, mirroring the repo layout inside the harness's native locations:

```
~/.copilot/instructions                 -> ~/Websites/agents/instructions
~/.copilot/skills/agents/skills        -> ~/Websites/agents/skills
~/.copilot/skills/agents/local/skills  -> ~/Websites/agents/local/skills
```

Because the links are directory-level, `git pull` is the entire update workflow — skills added, removed, or renamed in the repo appear automatically in the next Copilot session, with no re-sync step. The script is idempotent: re-running it updates existing symlinks in place (`ln -sfn`) and never overwrites anything that is not a symlink, so hand-installed skills are safe.

Paths can be overridden per machine via environment variables (`COPILOT_DIR`, `AGENTS_INSTRUCTIONS`, `AGENTS_SKILLS`, `LOCAL_SKILLS`); defaults derive from the script's own location, so any clone path works. Additional personal skill repos go in `local/setup-copilot-skills.conf` (gitignored) — copy `local/setup-copilot-skills.conf.example` to that name and add one `link_skill_group` call per repo, linking it under its own group such as `~/.copilot/skills/<group>/skills`.

Note: `~/.copilot/agents/` is reserved by the harness for custom agent files (`*.agent.md`) — do not place skills there. This repo does not ship any custom agents yet.

### Verify the migration

In VS Code, run **Chat: Open Customizations** from the Command Palette and check the **Migrations** tab — correctly placed skills show no pending migrations, and misplaced locations appear under **Needs attention**. Then start a fresh Copilot session and confirm the skills and instructions are listed.

---

## How `instructions/copilot-instructions.md` Works

The setup script links `~/.copilot/instructions` to this repo's `instructions/` folder — the harness's native user-scope instructions location. User scope means the instructions apply to every Copilot session on the machine, in any workspace, with no per-workspace settings. The agent is told the file exists but may not read the full contents unless it chooses to load it. The `session-start` skill instructs the agent to read it on the first turn of every session. A fresh chat session is required after first running the setup script.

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
~/Websites/agents/helpers/setup-copilot-skills.sh
```

This creates the `~/.copilot/` symlinks described in [Copilot Harness Setup](#copilot-harness-setup). Re-run it any time — it is idempotent. If your clone lives somewhere other than `~/Websites/`, set the path environment variables documented in the script header.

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
| `/code-review` | Ticket and short description, plus `uncommitted`, `last N commits`, or `startHash..endHash` | Review work for security, code quality, and best practices |
| `/pull-request` | `[ticket-number]` | Write a PR from actual git commits |
| `/ticket-writing` | Describe the bug or enhancement in your own words | Write a ticket as Project Manager, Product Owner, or QA |
| `/release-notes` | Jira subdomain or full Atlassian URL | Format GitHub release notes |

Each task skill takes its input as text after the command; the `argument-hint` in its frontmatter shows what it expects.

---

## Third-Party Content

The `wordpress-router` and `wp-*` skills (`wp-block-development`, `wp-block-themes`, `wp-patterns`, `wp-performance`, `wp-plugin-development`, `wp-plugin-directory-guidelines`, `wp-rest-api`, `wp-wpcli-and-ops`) come from [WordPress/agent-skills](https://github.com/WordPress/agent-skills), which is licensed GPL-2.0-or-later. They are not covered by this repo's MIT license. Everything else is under this repo's [LICENSE](LICENSE).

*Last Updated: 2026-11-25*
