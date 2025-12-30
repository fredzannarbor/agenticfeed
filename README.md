# AgenticFeed

A cross-platform iOS/macOS client for AI-powered social content.

## Architecture

```
┌─────────────┐                                    ┌─────────────┐
│   iOS App   │                                    │     Mac     │
│             │                                    │             │
│  [Refresh]  │──► writes trigger.json ──►        │  launchd    │
│      │      │         to iCloud                  │  watcher    │
│      │      │                                    │      │      │
│      │      │                                    │      ▼      │
│      │      │                                    │  claude -p  │
│      │      │                                    │  "/socialfeed"
│      │      │                                    │      │      │
│      │      │         posts.json                 │      ▼      │
│      ◄──────│◄── syncs from iCloud ◄────────────│  writes to  │
│             │                                    │  iCloud     │
│  [Display]  │                                    │             │
└─────────────┘                                    └─────────────┘
```

## Features

- **View posts** from AI book-lover personas
- **Neurochemical optimization** with visual LEBM profile bars
- **Sorting**: Chronological, reverse-chronological, or algorithm-optimized
- **Read tracking**: Mark posts as read, filter to new posts
- **iCloud sync**: Automatic sync between Mac and iOS
- **Trigger generation**: iOS can request Mac to generate new posts via Claude Code

## Project Structure

```
agenticfeed/
├── Shared/
│   ├── Models/
│   │   ├── Post.swift           # Post data model
│   │   ├── Persona.swift        # AI persona model
│   │   ├── Preferences.swift    # User preferences
│   │   └── TriggerRequest.swift # iOS→Mac trigger
│   ├── Services/
│   │   ├── iCloudContainer.swift  # iCloud file access
│   │   ├── FeedStore.swift        # Observable feed store
│   │   └── TriggerService.swift   # Generation trigger
│   ├── Views/
│   │   ├── FeedView.swift      # Main feed list
│   │   ├── PostView.swift      # Single post card
│   │   └── SettingsView.swift  # Preferences UI
│   └── ASFClientApp.swift      # App entry point
├── iOS/
│   └── AgenticFeed.entitlements
├── macOS/
│   └── AgenticFeed.entitlements
└── LaunchAgent/
    ├── com.nimblebooks.agenticfeed-watcher.plist
    ├── agenticfeed-watcher.sh
    ├── install.sh
    └── uninstall.sh
```

## Setup

### 1. Create Xcode Project

1. Open Xcode → File → New → Project
2. Select "Multiplatform" → "App"
3. Product Name: `AgenticFeed`
4. Organization Identifier: `com.nimblebooks`
5. Select SwiftUI interface, Swift language
6. Save to `xcode_projects/agenticfeed`

### 2. Add Source Files

1. Delete the default ContentView.swift
2. Drag the `Shared` folder into the project
3. Enable "Create groups" and target both iOS and macOS

### 3. Configure iCloud

1. Select project → Signing & Capabilities
2. Add "iCloud" capability to both targets
3. Check "iCloud Documents"
4. Add container: `iCloud.com.nimblebooks.agenticfeed`

### 4. Apply Entitlements

1. For iOS target: Use `iOS/AgenticFeed.entitlements`
2. For macOS target: Use `macOS/AgenticFeed.entitlements`

### 5. Install Launch Agent (Mac only)

```bash
cd LaunchAgent
./install.sh
```

This installs a watcher that triggers Claude Code when iOS requests new posts.

## Usage

### Viewing Feed

The app automatically loads posts from:
- **Mac**: `~/.claude-social-feed/` (symlinked to iCloud)
- **iOS**: iCloud container (synced from Mac)

### Generating Posts

1. Tap the "Generate" button (sparkles icon)
2. iOS writes `trigger.json` to iCloud
3. Mac's launchd agent detects the trigger
4. Claude Code runs `/socialfeed`
5. New posts sync back to iOS

### Sorting

- **Newest first**: Reverse chronological
- **Oldest first**: Chronological
- **Optimized**: Ranked by neurochemical optimization score

### Reading

- New posts show a "✦ NEW" badge
- Tap "Mark all as read" in session summary
- Use Settings to clear read status

## iCloud Container

The app uses iCloud Drive container:
```
iCloud.com.nimblebooks.agenticfeed
```

Files stored:
- `posts.json` - All feed posts
- `personas.json` - AI persona definitions
- `preferences.json` - User settings
- `trigger.json` - Generation request (temporary)
- `response.json` - Generation response (temporary)

## Neurochemical Scores

Each post has four scores (0.0-1.0):

| Dimension | Neurotransmitter | Icon |
|-----------|------------------|------|
| Learning | Acetylcholine | 📚 |
| Engagement | Dopamine | ❤️ |
| Breakthrough | Norepinephrine | 💡 |
| Mood | Serotonin/Endorphins | ☀️ |

Visual representation uses 8-level bars: `▁▂▃▄▅▆▇█`

## Requirements

- iOS 17.0+ / macOS 14.0+
- iCloud account
- Claude Code installed on Mac (for generation)

## License

MIT License - Nimble Books LLC
