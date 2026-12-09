#!/usr/bin/env bash
# Short sync report: fetches, then prints branch state, new commits on main,
# open PRs and the active stage. Changes nothing locally.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
git fetch -q origin
echo "== branch: $(git status -sb | head -1 | sed 's/^## //')"
dirty=$(git status --short | wc -l | tr -d ' ')
[ "$dirty" != 0 ] && echo "== uncommitted files: $dirty"
echo "== origin/main not in local main:"
git log --oneline main..origin/main 2>/dev/null | head -15
echo "== files changed by those commits:"
git diff --stat main origin/main 2>/dev/null | tail -15
if command -v gh >/dev/null; then
  echo "== open PRs:"
  gh pr list --limit 10 --json number,title,headRefName,author \
    -q '.[] | "#\(.number) \(.headRefName) (\(.author.login)): \(.title)"' 2>/dev/null
fi
echo "== active stage:"
grep -E "\| aktif \|" .claude/tasks.md
