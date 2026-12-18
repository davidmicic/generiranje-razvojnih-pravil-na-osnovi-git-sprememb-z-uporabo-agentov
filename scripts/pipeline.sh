#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

usage() {
    echo "Usage: $0 <diff_output_dir>"
    echo "Example: $0 ./.diff_cache"
    echo "Rules are written to rulesDir from config.json; the PR that adds them is the review step."
    echo "PRs merged in the last mergedSinceHours hours (config.json) are processed;"
    echo "set MERGED_SINCE_HOURS to use a different window, e.g. MERGED_SINCE_HOURS=24 $0 ./.diff_cache"
}

if [[ "$#" -ne 1 ]]; then
    usage
    exit 1
fi

DIFF_DIR="$1"

DOWNLOAD_SCRIPT="$SCRIPT_DIR/github-pr-diff.sh"
AGENT_SCRIPT="$SCRIPT_DIR/agent-synthesize.js"
CREATE_PR_SCRIPT="$SCRIPT_DIR/create-pr.sh"
CONFIG_FILE="$PROJECT_ROOT/config.json"

RULES_DIR="$(node -e "const c=require('$CONFIG_FILE'); console.log(require('path').resolve('$PROJECT_ROOT', c.rulesDir))")"
METRICS_DIR="$PROJECT_ROOT/.metrics"

mkdir -p "$DIFF_DIR" && DIFF_DIR="$(cd "$DIFF_DIR" && pwd)"
mkdir -p "$RULES_DIR" "$METRICS_DIR"

if [[ -n "$(git -C "$PROJECT_ROOT" status --porcelain -- "$RULES_DIR")" ]]; then
    echo "Error: $RULES_DIR has uncommitted changes. Commit or discard them first,"
    echo "so the generated PR contains only this run's rules."
    exit 1
fi

# Start from the up-to-date default branch, so that rules merged since the last
# run are part of the context and the new PR contains only this run's rules.
DEFAULT_BRANCH="$(git -C "$PROJECT_ROOT" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)"
DEFAULT_BRANCH="${DEFAULT_BRANCH#origin/}"
DEFAULT_BRANCH="${DEFAULT_BRANCH:-main}"
git -C "$PROJECT_ROOT" checkout "$DEFAULT_BRANCH"
git -C "$PROJECT_ROOT" pull --ff-only

echo "1. Downloading diff files..."
"$DOWNLOAD_SCRIPT" "$DIFF_DIR"

echo "2. Running bounded agent synthesis..."
# Each rule is applied straight into RULES_DIR, so a later PR in the same run
# already sees the rules generated from earlier PRs.
summary_lines=""

for diff_file in "$DIFF_DIR"/*.diff; do
    [[ -f "$diff_file" ]] || continue

    base_name=$(basename "$diff_file" .diff)
    rule_name="${base_name}_rule.md"
    metrics_file="$METRICS_DIR/${base_name}_metrics.json"
    meta_file="$DIFF_DIR/${base_name}_meta.txt"

    meta_args=()
    [[ -f "$meta_file" ]] && meta_args=(--meta "$meta_file")

    echo "Processing $base_name..."
    set +e
    node "$AGENT_SCRIPT" \
        --diff "$diff_file" \
        ${meta_args[@]+"${meta_args[@]}"} \
        --out "$rule_name" \
        --metrics "$metrics_file" \
        --rules-dir "$RULES_DIR" \
        --apply
    status=$?
    set -e

    if [[ $status -eq 0 && -f "$metrics_file" ]]; then
        line="$(node -e "
            const r = require('$metrics_file').result;
            if (r.status === 'success') {
                const a = r.applied;
                console.log('- \`$base_name\`: **' + a.appliedAction + '** \`' + require('path').basename(a.appliedPath) + '\` (' + r.resolve.reason.replace(/\\s+/g, ' ') + ')');
            }
        ")"
        [[ -n "$line" ]] && summary_lines+="$line"$'\n'
    fi
done

if [[ -z "$(git -C "$PROJECT_ROOT" status --porcelain -- "$RULES_DIR")" ]]; then
    echo "No rules generated. Skipping PR creation."
    echo "3. Cleaning up temporary diff files..."
    find "$DIFF_DIR" -type f \( -name "*.diff" -o -name "*.txt" \) -print -delete
    echo "Pipeline run complete."
    exit 0
fi

echo "3. Creating PR..."
BRANCH_NAME="generated-rules-$(date +%Y%m%d-%H%M%S)"
PR_TITLE="Add generated rules"
PR_BODY="Rules proposed by the bounded agent pipeline from recently merged PRs.

Merging this PR accepts the rules: they are in \`rules/\` and become context for the next run.
Closing it rejects them. Edit the files on this branch to accept with changes.

${summary_lines}"

"$CREATE_PR_SCRIPT" \
    "$BRANCH_NAME" \
    "$PR_TITLE" \
    "$PR_BODY" \
    "$RULES_DIR"

echo "4. Cleaning up temporary diff files..."
find "$DIFF_DIR" -type f \( -name "*.diff" -o -name "*.txt" \) -print -delete

echo "Pipeline run complete."
