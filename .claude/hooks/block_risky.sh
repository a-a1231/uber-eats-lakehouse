#!/usr/bin/env bash
# PreToolUse hook for Bash: blocks prod-target commands and git commit/push on main.
# Reads the tool input JSON on stdin; exit 2 blocks the call and shows stderr to Claude.
set -uo pipefail

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"

if [ -z "$cmd" ]; then
  exit 0
fi

if printf '%s' "$cmd" | grep -Eq -- '-t prod|--target prod|target=prod'; then
  echo "BLOCKED: this command targets prod (-t prod / --target prod / target=prod). Use the dev target only." >&2
  exit 2
fi

if printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])git[[:space:]]+(commit|push)([[:space:]]|$)'; then
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
  if [ "$branch" = "main" ]; then
    echo "BLOCKED: git commit/push while on main. Work on dev and merge by PR." >&2
    exit 2
  fi
fi

exit 0
