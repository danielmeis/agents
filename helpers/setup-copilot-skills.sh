#!/usr/bin/env bash
# Sets up Copilot CLI skill symlinks for the Feb 2027 VS Code local-agent-harness deprecation.
#
# The new harness discovers skills under ~/.copilot/skills instead of the deprecated
# chat.agentSkillsLocations VS Code setting. Rather than copying or per-skill linking,
# each skill source root gets ONE directory symlink — skills added, removed, or renamed
# in the repos are picked up automatically after `git pull` with no re-sync step.
#
# Layout created (mirrors the source repo organization):
#   ~/.copilot/instructions                -> <agents repo>/instructions
#   ~/.copilot/skills/agents/skills        -> <agents repo>/skills
#   ~/.copilot/skills/agents/local/skills  -> <agents repo>/local/skills
#   ...plus any extra repos defined in local/setup-copilot-skills.conf
#
# Idempotent: safe to re-run. Existing symlinks are updated; anything that is NOT a
# symlink (a hand-installed skill dir or file) is left untouched with a warning.
# Missing source repos are skipped.
#
# Defaults derive from this script's location, so any clone path works. Override per
# machine via environment variables:
#   COPILOT_DIR, AGENTS_INSTRUCTIONS, AGENTS_SKILLS, LOCAL_SKILLS
#
# Machine-specific extra skill repos belong in local/setup-copilot-skills.conf
# (gitignored). It is sourced after the core links and can call link_skill_group
# directly, one line per repo:
#   link_skill_group skills/<group>/skills "$HOME/path/to/<repo>/skills"
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

COPILOT_DIR="${COPILOT_DIR:-$HOME/.copilot}"
AGENTS_INSTRUCTIONS="${AGENTS_INSTRUCTIONS:-$REPO_ROOT/instructions}"
AGENTS_SKILLS="${AGENTS_SKILLS:-$REPO_ROOT/skills}"
LOCAL_SKILLS="${LOCAL_SKILLS:-$REPO_ROOT/local/skills}"

link_skill_group() {
  local rel_path="$1"
  local target="$2"
  local link="$COPILOT_DIR/$rel_path"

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

link_skill_group instructions "$AGENTS_INSTRUCTIONS"
link_skill_group skills/agents/skills "$AGENTS_SKILLS"
link_skill_group skills/agents/local/skills "$LOCAL_SKILLS"

# Machine-specific extra links (see header for the format)
LOCAL_CONF="${LOCAL_CONF:-$REPO_ROOT/local/setup-copilot-skills.conf}"
if [ -f "$LOCAL_CONF" ]; then
  . "$LOCAL_CONF"
fi

echo "Done. Start a fresh Copilot session for skill discovery to pick up changes."
