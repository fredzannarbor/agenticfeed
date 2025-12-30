#!/bin/bash
# uninstall.sh: Remove the AgenticFeed watcher launchd agent

set -e

PLIST_NAME="com.nimblebooks.agenticfeed-watcher.plist"
SCRIPT_NAME="agenticfeed-watcher.sh"

echo "Uninstalling AgenticFeed Watcher..."

# Unload the agent
launchctl unload "$HOME/Library/LaunchAgents/$PLIST_NAME" 2>/dev/null || true

# Remove files
rm -f "$HOME/Library/LaunchAgents/$PLIST_NAME"
rm -f "$HOME/.local/bin/$SCRIPT_NAME"

echo "AgenticFeed Watcher uninstalled."
