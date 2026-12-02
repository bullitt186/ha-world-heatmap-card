#!/usr/bin/env bash
# Agent stop hook, the loop gate (repo-kit, docs/CI_STANDARD.md): runs the fast check and a secret
# scan when the working tree has changes and sends the agent back to work if one fails.
# Registered in .claude/settings.json.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 0
[ -z "$(git status --porcelain)" ] && exit 0

# The repository's fast check (lint, format check, type check, unit tests), as in AGENTS.md.
FAST_CHECK="npm run typecheck && npm run lint && npm test && npm run build"

if ! out=$(bash -c "$FAST_CHECK" 2>&1); then
  printf 'Fast check failed. Fix it before stopping:\n%s\n' "$(printf '%s' "$out" | tail -40)" >&2
  exit 2
fi
# Secret scan of the uncommitted changes, tracked and new files (skipped without gitleaks).
if command -v gitleaks >/dev/null 2>&1 && ! leaks=$({ git diff HEAD; git ls-files -o --exclude-standard -z | xargs -0 cat; } | gitleaks stdin --redact --no-banner 2>&1); then
  printf 'Secret scan found a secret in the uncommitted changes. Remove it before stopping:\n%s\n' "$leaks" >&2
  exit 2
fi
git diff --check >&2 || { echo "Whitespace errors (git diff --check). Fix them before stopping." >&2; exit 2; }
exit 0
