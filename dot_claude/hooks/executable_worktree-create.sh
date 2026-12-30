#!/usr/bin/env bash
# Print the worktree that has the requested branch, or create one in ~/Code/worktrees.
set -euo pipefail

input=$(cat)
branch=$(jq -r .name <<<"$input")
# Git would read a name such as `-m` as an option and rename the current branch.
git check-ref-format --branch "$branch" >/dev/null
cd "$(jq -r .cwd <<<"$input")"

# The first line is the main checkout, where `git worktree add` below refuses to use the branch again.
path=$(git worktree list --porcelain | awk -v ref="branch refs/heads/$branch" '
  NR > 1 && sub(/^worktree /, "") { path = $0 }
  $0 == ref { print path }')
if [[ -z $path ]]; then
  repository=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
  path=$HOME/Code/worktrees/${repository##*/}-${branch//\//-}
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git worktree add "$path" "$branch" >&2
  else
    git worktree add --no-track -b "$branch" "$path" "$(git rev-parse --verify --quiet origin/HEAD || echo HEAD)" >&2
  fi
fi
echo "$path"
