#!/usr/bin/env bash
set -euo pipefail

# Usage:
# ./process-pr.sh <pr_number>
# Applies the rule straight into rulesDir (config.json). Does not open a PR;
# review the change with `git diff` and commit it, or discard it.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PR_NUMBER="${1:?Missing PR number}"
DIFF_DIR="$PROJECT_ROOT/.diff_cache"

"$SCRIPT_DIR/github-pr-diff.sh" "$DIFF_DIR" "$PR_NUMBER"

diff_file="$DIFF_DIR/pr_${PR_NUMBER}.diff"
meta_file="$DIFF_DIR/pr_${PR_NUMBER}_meta.txt"
metrics_file="$PROJECT_ROOT/.metrics/pr_${PR_NUMBER}_metrics.json"
rules_dir="$(node -e "const c=require('$PROJECT_ROOT/config.json'); console.log(require('path').resolve('$PROJECT_ROOT', c.rulesDir))")"

mkdir -p "$(dirname "$metrics_file")" "$rules_dir"

node "$SCRIPT_DIR/agent-synthesize.js" \
    --diff "$diff_file" \
    --meta "$meta_file" \
    --out "pr_${PR_NUMBER}_rule.md" \
    --metrics "$metrics_file" \
    --rules-dir "$rules_dir" \
    --apply

echo "Processed PR #$PR_NUMBER. Review the change with: git diff -- $rules_dir"
