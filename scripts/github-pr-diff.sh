#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="$PROJECT_ROOT/config.json"

TARGET_REPO="$(node -e "console.log(JSON.parse(require('fs').readFileSync('$CONFIG_FILE','utf8')).targetRepo)")"
# Time window in hours: the MERGED_SINCE_HOURS environment variable, otherwise
# mergedSinceHours from config.json.
SINCE_HOURS="${MERGED_SINCE_HOURS:-$(node -e "console.log(JSON.parse(require('fs').readFileSync('$CONFIG_FILE','utf8')).mergedSinceHours)")}"
FILTER_SCRIPT="$SCRIPT_DIR/filter-diff.js"

OUTPUT_DIR="${1:-.}"
PR_NUMBER="${2:-}"

mkdir -p "$OUTPUT_DIR" && OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"

if [[ -n "$PR_NUMBER" ]]; then
    PR_NUMBERS="$PR_NUMBER"
    echo "Fetching PR #$PR_NUMBER from $TARGET_REPO..."
else
    if ! [[ "$SINCE_HOURS" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        echo "Error: the time window must be a positive number of hours (got '$SINCE_HOURS')."
        exit 1
    fi
    # Node computes the start of the window in UTC, the same way on every system.
    SINCE="$(node -e "console.log(new Date(Date.now() - $SINCE_HOURS * 3600e3).toISOString().slice(0, 19) + 'Z')")"
    echo "Scanning $TARGET_REPO for PRs merged since $SINCE..."

    # Read closed PRs page by page, most recently updated first, with no upper limit.
    # A PR is never updated before it is merged, so once a page reaches PRs last
    # updated before SINCE, no later page can contain a PR merged inside the window.
    PR_NUMBERS=""
    page=1
    while :; do
        rows="$(gh api "repos/$TARGET_REPO/pulls?state=closed&sort=updated&direction=desc&per_page=100&page=$page" \
            --jq '.[] | [.number, (.merged_at // "-"), .updated_at] | @tsv')"
        [[ -z "$rows" ]] && break

        last_updated=""
        while IFS=$'\t' read -r num merged updated; do
            if [[ "$merged" != "-" && ! "$merged" < "$SINCE" ]]; then
                PR_NUMBERS+="$num "
            fi
            last_updated="$updated"
        done <<< "$rows"

        [[ "$last_updated" < "$SINCE" ]] && break
        page=$((page + 1))
    done
fi

if [[ -z "$PR_NUMBERS" ]]; then
    echo "No merged PRs found."
    exit 0
fi

for pr_num in $PR_NUMBERS; do
    echo "--- Saving PR #$pr_num ---"

    # Without --comments gh prints the title and description, with it only the
    # comments and reviews, so both are saved.
    {
        gh pr view "$pr_num" --repo "$TARGET_REPO"
        gh pr view "$pr_num" --repo "$TARGET_REPO" --comments
    } > "$OUTPUT_DIR/pr_${pr_num}_meta.txt"

    echo "Downloading and filtering diff data for PR #$pr_num..."
    gh pr diff "$pr_num" --repo "$TARGET_REPO" | node "$FILTER_SCRIPT" > "$OUTPUT_DIR/pr_${pr_num}.diff"

    cat "$OUTPUT_DIR/pr_${pr_num}_meta.txt" "$OUTPUT_DIR/pr_${pr_num}.diff" > "$OUTPUT_DIR/pr_${pr_num}_FULL.txt"

    echo "Done: pr_${pr_num}.diff created in $OUTPUT_DIR"
done
