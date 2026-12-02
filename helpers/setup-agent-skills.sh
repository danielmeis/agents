#!/usr/bin/env bash
# Sets up harness-neutral Agent Skills symlinks under ~/.agents.
#
# ~/.agents/skills is the shared personal skills location read by Copilot (CLI and VS Code),
# Codex, and other Agent Skills harnesses, so one setup serves whichever harness is in use.
# Rather than copying or per-skill linking, each skill source root gets ONE directory
# symlink — skills added, removed, or renamed in the repos are picked up automatically
# after `git pull` with no re-sync step.
#
# Layout created (mirrors the source repo organization):
#   ~/.agents/instructions               -> <agents repo>/instructions
#   ~/.copilot/instructions              -> <agents repo>/instructions (transitional)
#   ~/.agents/skills/agents/skills       -> <agents repo>/skills
#   ~/.agents/skills/agents/local/skills -> <agents repo>/local/skills
#   ...plus any extra repos defined in local/setup-agent-skills.conf
#
# ~/.agents/instructions is not a harness-discovered location; the session-start skill
# reads ~/.agents/instructions/copilot-instructions.md by explicit path.
#
# Idempotent: safe to re-run. Existing symlinks are updated; anything that is NOT a
# symlink (a hand-installed skill dir or file) is left untouched with a warning.
# Missing source repos are skipped. Links from older layouts (e.g. ~/.copilot/skills)
# are not removed — delete them by hand to avoid duplicate skills.
#
# Defaults derive from this script's location, so any clone path works. Override per
# machine via environment variables:
#   AGENTS_DIR, COPILOT_DIR, AGENTS_INSTRUCTIONS, AGENTS_SKILLS, LOCAL_SKILLS, LOCAL_CONF
#
# Machine-specific extra skill repos belong in local/setup-agent-skills.conf
# (gitignored). It is sourced after the core links, one line per repo:
#   link_skill_repo <group> "$HOME/path/to/<repo>/skills"
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

AGENTS_DIR="${AGENTS_DIR:-$HOME/.agents}"
COPILOT_DIR="${COPILOT_DIR:-$HOME/.copilot}"
AGENTS_INSTRUCTIONS="${AGENTS_INSTRUCTIONS:-$REPO_ROOT/instructions}"
AGENTS_SKILLS="${AGENTS_SKILLS:-$REPO_ROOT/skills}"
LOCAL_SKILLS="${LOCAL_SKILLS:-$REPO_ROOT/local/skills}"

link_skill_group() {
  local rel_path="$1"
  local target="$2"
  local base="${3:-$AGENTS_DIR}"
  local link="$base/$rel_path"

  if [ ! -d "$target" ]; then
    echo "skip: $rel_path — source not found: $target"
    return 0
  fi

  if [ -e "$link" ] && [ ! -L "$link" ]; then
    echo "warn: $link exists and is not a symlink — leaving it untouched"
    return 0
  fi

  mkdir -p "$(dirname "$link")"
  ln -sfn "$target" "$link"
  echo "  ok: $link -> $target"
}

# Links an external repo's skills dir as ~/.agents/skills/<group>/skills.
link_skill_repo() {
  link_skill_group "skills/$1/skills" "$2"
}

link_skill_group instructions "$AGENTS_INSTRUCTIONS"
# Transitional: Copilot still warns about migrating from ~/.copilot/instructions, so link both.
link_skill_group instructions "$AGENTS_INSTRUCTIONS" "$COPILOT_DIR"
link_skill_group skills/agents/skills "$AGENTS_SKILLS"
link_skill_group skills/agents/local/skills "$LOCAL_SKILLS"

LOCAL_CONF="${LOCAL_CONF:-$REPO_ROOT/local/setup-agent-skills.conf}"
if [ -f "$LOCAL_CONF" ]; then
  . "$LOCAL_CONF"
fi

echo "Done. Start a fresh agent session for skill discovery to pick up changes."
