#!/usr/bin/env bash
set -e

# Start the shell with the environment variables specified by wp_secrets
source "${HOME}/.kosbuild/usersecrets/wp_secrets"

# Expose the slack webhook if it exists
if [ -n "$SLACK_WEBHOOK_URL" ]; then
  echo "SLACK_WEBHOOK_URL=$SLACK_WEBHOOK_URL" >>"$GITHUB_ENV"
fi

# Use commit hash for traceability
SHORT_SHA=$(git rev-parse --short HEAD)
CHANGED_FILES_FILE="changed_md_files_${SHORT_SHA}.txt"

# Ensure the file starts empty
: >"$CHANGED_FILES_FILE"

FILE_FILTER="${1:-*.md}"

# Get the changed files from git change log
git diff --name-status -M "$NX_BASE" "$NX_HEAD" -- "$FILE_FILTER" | grep -v README.md | while read -r status old_file new_file; do
  case $status in
  D)
    # Deleted: Add deprecated tag to the post on wordpress
    echo "Del|$old_file" >>"$CHANGED_FILES_FILE"
    ;;
  R*)
    # Renamed: Deprecate the old post, Add the new post
    echo "Del|$old_file" >>"$CHANGED_FILES_FILE"
    echo "Add|$new_file" >>"$CHANGED_FILES_FILE"
    ;;
  A | C | M)
    # Added/Modified: standard upload
    echo "Add|$old_file" >>"$CHANGED_FILES_FILE"
    ;;
  esac
done

# Stop early if no document files were changed
if [ ! -s "$CHANGED_FILES_FILE" ]; then
  exit 0
fi

# Expose filename to later steps
echo "CHANGED_FILES_FILE=$CHANGED_FILES_FILE" >>"$GITHUB_ENV"

# Call importer for each file individually
# while IFS='|' read -r status file; do
#
#   args=(-f "$file" -u "$WP_BASE_URL" -w "$WP_USERNAME" -p "$WP_APP_PASSWORD" -k "$WP_MD_KEY")
#   [ -n "${WP_PROXY:-}" ] && args+=(-x "$WP_PROXY")
#   [ -n "${WP_PROXY_PASS:-}" ] && args+=(-y "$WP_PROXY_PASS")
#   [ "$status" = "Del" ] && args+=(-d true)
#
#   java -cp /usr/local/lib/wp-importer.jar com.kondra.importer.WordpressImporterTool "${args[@]}" </dev/null
#
# done <"$CHANGED_FILES_FILE"
