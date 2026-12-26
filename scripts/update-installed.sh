#!/usr/bin/env bash
# update-installed.sh — bring this machine's installed skills up to date.
#
#   1. Skills installed from this repo (`skills update`, user level).
#   2. impeccable, from its original (pbakaus/impeccable), with its own updater.
#      Design hooks are not added: the Claude plugin already has its own.
#   3. Hermes profile copies of impeccable, which that updater misses.
#   4. impeccable's helper agents: any that were not in ~/.claude/agents before
#      the run go to ~/.claude/agents-disabled, since the plugin provides them.
#
# Updated skills are replaced whole, so local edits to them are lost.
# Make changes in the source repos instead.
#
# Usage:
#   ./scripts/update-installed.sh
#   DRY_RUN=1 ./scripts/update-installed.sh   # print the steps, change nothing

set -euo pipefail

case "${1:-}" in
  "") ;;
  -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
  *) echo "Unknown arg: $1" >&2; exit 2 ;;
esac

: "${HOME:?HOME is not set}"
DRY_RUN="${DRY_RUN:-0}"
AGENTS="$HOME/.claude/agents"
ASIDE="$HOME/.claude/agents-disabled"
HERMES="$HOME/.hermes/skills/impeccable"

run() {
  echo "+ $*"
  [ "$DRY_RUN" = 1 ] || "$@" </dev/null
}

# Both updaters pick a project install over the user one inside a project.
cd "$HOME"

before="$(ls "$AGENTS" 2>/dev/null || true)"

# Runs on failure too: a helper left active by a failed run would look like it
# was already there on the next one, and stay.
finish() {
  local status=$? agent name
  trap - EXIT
  for agent in "$AGENTS"/impeccable-*.md; do
    [ -f "$agent" ] || continue
    name="$(basename "$agent")"
    if ! grep -qxF "$name" <<<"$before"; then
      if ! { run mkdir -p "$ASIDE" && run mv -f "$agent" "$ASIDE/$name"; }; then
        [ "$status" != 0 ] || status=1
      fi
    fi
  done
  if [ "$status" = 0 ]; then
    echo "Done. Start a new session to load the updates."
  else
    echo "Update did not finish (exit $status)." >&2
  fi
  exit "$status"
}
trap finish EXIT

run pnpm dlx skills update -g -y --source arthrod/conejo-skills
run pnpm dlx impeccable@latest update -y --global --no-hooks

if [ -f "$HERMES/SKILL.md" ]; then
  for copy in "$HOME"/.hermes/profiles/*/skills/impeccable; do
    [ -d "$copy" ] && [ ! -L "$copy" ] || continue
    run rsync -a --delete "$HERMES/" "$copy/"
  done
fi
