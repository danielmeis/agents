# agents

A portable VS Code Copilot configuration — shared skills (knowledge and `/slash-command` task skills) and always-on base instructions. Shared content is version-controlled and syncs via `git pull`. Machine-specific content lives in `local/` (gitignored).

If you cloned this repo rather than maintain it, treat `skills/` and `instructions/` as shared content you pull from, and put your own skills in `local/skills/` (see [Machine Setup](#machine-setup)).

## Assumptions
- You have VS Code installed with the Copilot Chat extension
- Your root workspace directory is `~/Websites/agents` (or adjust paths to match your clone location)
- Skills such as `ticket-writing` assume you use Atlassian Jira for ticketing and GitHub for code hosting. Adjust as needed for your workflow.
- There are no guarantees that these skills are the best way for you to work. You may use them as a starting point and adapt as needed.

- **Always fully read a skill before using it — do not assume it is correct or complete**.

**After changing settings or adding skills, you may need to reload VS Code to apply them.**

---

## Structure

```
agents/
├── instructions/
│   └── copilot-instructions.md        # Always-on base rules, registered as an instructions file
├── helpers/
│   └── session-start.md               # Example user-memory note that makes the agent read the instructions first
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
└── local/                             # GITIGNORED — machine-specific; only local/skills/_template/ is tracked
    ├── plans/                         # Ephemeral execution plans
    ├── pull-requests/                 # Saved PR drafts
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

## VS Code Configuration

Add the following to your workspace `.code-workspace` file's `"settings"` block, adjusting paths to match where you cloned this repo. To open it: Code > Preferences > Settings > Workspace > "Chat" > `edit in settings.json`.

**Critical: adjust the paths to point to the agents repo.**

```json
"chat.instructionsFilesLocations": {
    "~/Websites/agents/instructions/copilot-instructions.md": true
},
"chat.agentSkillsLocations": {
    "~/Websites/agents/skills": true,
    "~/Websites/agents/local/skills": true
},
"chat.agentFilesLocations": {
    "~/Websites/agents": true
}
```

`chat.agentFilesLocations` points VS Code at a folder to scan for custom agent files (`*.agent.md`). This repo does not ship any yet.

### Profile settings (optional)

To apply base instructions even when working outside your main workspace, add the instructions entry to your active VS Code profile's `settings.json`. To open it: Code > Preferences > Settings > User > "Chat" > `edit in settings.json`.

```json
"chat.instructionsFilesLocations": {
    "~/Websites/agents/instructions/copilot-instructions.md": true
}
```

---

## How `instructions/copilot-instructions.md` Works

`chat.instructionsFilesLocations` registers the file as an always-on instructions file for every Copilot chat. VS Code lists it to the agent, but the agent may not read the full contents unless the file is open or it chooses to load it. To guarantee it is read, ask your agent to create a user memory named `session-start.md` with the contents of `helpers/session-start.md`, if your setup supports user memory. A fresh chat session is required after first configuring the setting.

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

### 2. Add workspace settings

Copy the three `chat.*` settings above into the `"settings"` block of your workspace file, updating the paths to match your local clone location. Local skills are not tracked by this repo, so adding them will not show as changes.

### 3. Create `local/` directories

```bash
mkdir -p ~/Websites/agents/local/skills
mkdir -p ~/Websites/agents/local/pull-requests
mkdir -p ~/Websites/agents/local/plans
```

### 4. Add local skills

Create a skill folder per topic or project in `local/skills/`. Copy `local/skills/_template/PRIVATE-SKILL-template.md` into `local/skills/<skill-name>/SKILL.md` and adapt it for a project or any other private skill. Each becomes a `/slash-command` unless `user-invocable: false`:

```
local/skills/my-private-skill/SKILL.md   →  /my-private-skill
```

This repo is public, so `local/skills/` can be its own separate private git repo to keep company or project skills out of it.

### 5. Per-machine differences

The `agents` repo is identical on every machine. Only `local/` content differs:
- Add local skills for that machine's projects
- Add local domain knowledge skills relevant to that machine's work
- Workspace and profile settings point to the same `~/Websites/agents/` path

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
