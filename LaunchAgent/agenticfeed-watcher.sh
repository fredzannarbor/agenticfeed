#!/bin/bash
# agenticfeed-watcher.sh: Watch for trigger files and run Claude Code to generate posts
#
# This script is triggered by launchd when trigger.json is modified.
# It reads the trigger request, runs Claude Code, syncs results to iCloud,
# and writes a response file.

set -e

# Paths
ICLOUD_DIR="$HOME/Library/Mobile Documents/iCloud~com~nimblebooks~agenticfeed/Documents"
LOCAL_FEED="$HOME/.claude-social-feed"
TRIGGER_FILE="$ICLOUD_DIR/trigger.json"
RESPONSE_FILE="$ICLOUD_DIR/response.json"
LOG_FILE="/tmp/agenticfeed-watcher.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

log "AgenticFeed Watcher triggered"

# Check if trigger file exists
if [[ ! -f "$TRIGGER_FILE" ]]; then
    log "No trigger file found, exiting"
    exit 0
fi

# Read trigger request
REQUEST_ID=$(python3 -c "import json; print(json.load(open('$TRIGGER_FILE'))['request_id'])" 2>/dev/null || echo "unknown")
POST_COUNT=$(python3 -c "import json; print(json.load(open('$TRIGGER_FILE')).get('post_count', 10))" 2>/dev/null || echo "10")
PERSONA_FILTER=$(python3 -c "import json; f=json.load(open('$TRIGGER_FILE')).get('persona_filter'); print(f if f else '')" 2>/dev/null || echo "")

log "Processing request: $REQUEST_ID (count=$POST_COUNT, persona=$PERSONA_FILTER)"

# Build Claude prompt
PROMPT="Run /socialfeed to generate $POST_COUNT new posts"
if [[ -n "$PERSONA_FILTER" ]]; then
    PROMPT="$PROMPT from persona $PERSONA_FILTER"
fi

# Run Claude Code
log "Running Claude Code: $PROMPT"
CLAUDE_OUTPUT=$(claude -p "$PROMPT" 2>&1) || true
CLAUDE_EXIT=$?

log "Claude exit code: $CLAUDE_EXIT"

# Determine success
if [[ $CLAUDE_EXIT -eq 0 ]]; then
    SUCCESS="true"
    ERROR_MSG="null"
    POSTS_GENERATED=$POST_COUNT
else
    SUCCESS="false"
    ERROR_MSG="\"Claude exited with code $CLAUDE_EXIT\""
    POSTS_GENERATED=0
fi

# Sync local feed to iCloud
if [[ "$SUCCESS" == "true" ]]; then
    log "Syncing local feed to iCloud"
    mkdir -p "$ICLOUD_DIR"

    if [[ -f "$LOCAL_FEED/posts.json" ]]; then
        cp "$LOCAL_FEED/posts.json" "$ICLOUD_DIR/posts.json"
    fi
    if [[ -f "$LOCAL_FEED/personas.json" ]]; then
        cp "$LOCAL_FEED/personas.json" "$ICLOUD_DIR/personas.json"
    fi
    if [[ -f "$LOCAL_FEED/preferences.json" ]]; then
        cp "$LOCAL_FEED/preferences.json" "$ICLOUD_DIR/preferences.json"
    fi

    log "Sync complete"
fi

# Write response
COMPLETED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
cat > "$RESPONSE_FILE" << EOF
{
  "request_id": "$REQUEST_ID",
  "completed_at": "$COMPLETED_AT",
  "posts_generated": $POSTS_GENERATED,
  "success": $SUCCESS,
  "error_message": $ERROR_MSG
}
EOF

log "Response written: success=$SUCCESS"

# Remove trigger file
rm -f "$TRIGGER_FILE"

log "Trigger processing complete"
