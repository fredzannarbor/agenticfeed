#!/bin/bash
# install.sh: Install the AgenticFeed watcher launchd agent
#
# Usage: ./install.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLIST_NAME="com.nimblebooks.agenticfeed-watcher.plist"
SCRIPT_NAME="agenticfeed-watcher.sh"

# Create directories
mkdir -p "$HOME/.local/bin"
mkdir -p "$HOME/Library/LaunchAgents"

# Ensure iCloud directory exists
ICLOUD_DIR="$HOME/Library/Mobile Documents/iCloud~com~nimblebooks~agenticfeed/Documents"
mkdir -p "$ICLOUD_DIR"

# Copy watcher script
cp "$SCRIPT_DIR/$SCRIPT_NAME" "$HOME/.local/bin/$SCRIPT_NAME"
chmod +x "$HOME/.local/bin/$SCRIPT_NAME"

# Copy and load plist
cp "$SCRIPT_DIR/$PLIST_NAME" "$HOME/Library/LaunchAgents/$PLIST_NAME"

# Unload if already loaded
launchctl unload "$HOME/Library/LaunchAgents/$PLIST_NAME" 2>/dev/null || true

# Load the agent
launchctl load "$HOME/Library/LaunchAgents/$PLIST_NAME"

echo "AgenticFeed Watcher installed successfully!"
echo ""
echo "The watcher will run when trigger.json is created in:"
echo "  $ICLOUD_DIR"
echo ""
echo "Logs are written to: /tmp/agenticfeed-watcher.log"
echo ""
echo "To uninstall:"
echo "  launchctl unload ~/Library/LaunchAgents/$PLIST_NAME"
echo "  rm ~/Library/LaunchAgents/$PLIST_NAME"
echo "  rm ~/.local/bin/$SCRIPT_NAME"
