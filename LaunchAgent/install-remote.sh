#!/bin/bash
# AgenticFeed Launch Agent Remote Installer
# This script installs the watcher that enables Claude CLI integration

set -e

echo "Installing AgenticFeed Launch Agent..."

# Create directories
mkdir -p "$HOME/.local/bin"
mkdir -p "$HOME/Library/LaunchAgents"

# Ensure iCloud directory exists
ICLOUD_DIR="$HOME/Library/Mobile Documents/iCloud~com~nimblebooks~agenticfeed/Documents"
mkdir -p "$ICLOUD_DIR"

# Download watcher script
WATCHER_URL="https://raw.githubusercontent.com/fredzannarbor/agenticfeed/main/LaunchAgent/agenticfeed-watcher.sh"
curl -sL "$WATCHER_URL" -o "$HOME/.local/bin/agenticfeed-watcher.sh"
chmod +x "$HOME/.local/bin/agenticfeed-watcher.sh"

# Download and install plist
PLIST_URL="https://raw.githubusercontent.com/fredzannarbor/agenticfeed/main/LaunchAgent/com.nimblebooks.agenticfeed-watcher.plist"
curl -sL "$PLIST_URL" -o "$HOME/Library/LaunchAgents/com.nimblebooks.agenticfeed-watcher.plist"

# Unload if already loaded
launchctl unload "$HOME/Library/LaunchAgents/com.nimblebooks.agenticfeed-watcher.plist" 2>/dev/null || true

# Load the agent
launchctl load "$HOME/Library/LaunchAgents/com.nimblebooks.agenticfeed-watcher.plist"

echo ""
echo "✓ AgenticFeed Launch Agent installed successfully!"
echo ""
echo "The watcher monitors: $ICLOUD_DIR"
echo "Logs: /tmp/agenticfeed-watcher.log"
echo ""
echo "You can now return to the AgenticFeed app."
