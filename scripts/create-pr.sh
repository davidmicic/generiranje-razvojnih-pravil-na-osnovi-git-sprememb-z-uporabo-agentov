#!/usr/bin/env bash
set -euo pipefail

# Usage:
# ./create-pr.sh <branch_name> <pr_title> <pr_body> [pathspec...]

BRANCH_NAME="${1:?Missing branch name}"
PR_TITLE="${2:?Missing PR title}"
PR_BODY="${3:?Missing PR body}"
shift 3
PATHS=("$@")

if [[ ${#PATHS[@]} -eq 0 ]]; then
    PATHS=(".")
fi

if ! git remote get-url origin >/dev/null 2>&1; then
    echo "Error: git remote 'origin' is not configured."
    exit 1
fi

git status --short

if [[ -z "$(git status --porcelain -- "${PATHS[@]}")" ]]; then
    echo "No changes to commit."
    exit 0
fi

git checkout -b "$BRANCH_NAME"
git add -- "${PATHS[@]}"
git commit -m "$PR_TITLE"
git push -u origin "$BRANCH_NAME"

gh pr create \
  --title "$PR_TITLE" \
  --body "$PR_BODY"

# Return to the branch the run started from, so the next run does not build on this one.
git checkout -

echo "Created PR: $PR_TITLE"
