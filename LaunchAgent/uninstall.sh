#!/bin/bash
# uninstall.sh: Remove the ASF watcher launchd agent

set -e

PLIST_NAME="com.nimblebooks.asf-watcher.plist"
SCRIPT_NAME="asf-watcher.sh"

echo "Uninstalling ASF Watcher..."

# Unload the agent
launchctl unload "$HOME/Library/LaunchAgents/$PLIST_NAME" 2>/dev/null || true

# Remove files
rm -f "$HOME/Library/LaunchAgents/$PLIST_NAME"
rm -f "$HOME/.local/bin/$SCRIPT_NAME"

echo "ASF Watcher uninstalled."
