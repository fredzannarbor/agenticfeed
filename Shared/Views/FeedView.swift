import SwiftUI

/// Optimization target for post generation
enum GenerationTarget: String, CaseIterable, Identifiable {
    case balanced = "Balanced"
    case learning = "Learning"
    case engagement = "Engagement"
    case breakthrough = "Breakthrough"
    case mood = "Mood"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .balanced: return "slider.horizontal.3"
        case .learning: return "book.fill"
        case .engagement: return "heart.fill"
        case .breakthrough: return "lightbulb.fill"
        case .mood: return "sun.max.fill"
        }
    }

    var description: String {
        switch self {
        case .balanced: return "Even mix of all dimensions"
        case .learning: return "Deep insights & knowledge"
        case .engagement: return "High interaction potential"
        case .breakthrough: return "Aha moments & discoveries"
        case .mood: return "Mood elevation & positivity"
        }
    }
}

/// Main feed view showing all posts
struct FeedView: View {
    @StateObject private var feedStore = FeedStore()
    @StateObject private var generationService = GenerationService()
    @State private var showingSettings = false
    @State private var showingError = false
    @State private var showingGeneratePanel = false
    @State private var showingLaunchAgentSetup = false
    @State private var generateCount = 5
    @State private var generateTarget: GenerationTarget = .balanced
    @AppStorage("feedZoomLevel") private var zoomLevel: Double = 100

    var body: some View {
        NavigationStack {
            Group {
                if feedStore.isLoading {
                    ProgressView("Loading feed...")
                } else if feedStore.posts.isEmpty {
                    emptyState
                } else {
                    feedList
                }
            }
            .navigationTitle("Agentic Social Feed")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    generateButton
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(preferences: $feedStore.preferences) {
                    Task {
                        try? await feedStore.savePreferences()
                    }
                }
            }
            .sheet(isPresented: $showingGeneratePanel) {
                generatePanel
            }
            #if os(macOS)
            .sheet(isPresented: $showingLaunchAgentSetup) {
                LaunchAgentSetupView()
            }
            #endif
            .alert("Generation Error", isPresented: $showingError) {
                Button("OK") {}
            } message: {
                Text(generationService.lastError?.localizedDescription ?? "Unknown error")
            }
            .refreshable {
                await feedStore.load()
            }
            .onChange(of: generationService.isGenerating) { _, isGenerating in
                if !isGenerating {
                    Task {
                        await feedStore.load()
                        if generationService.lastError != nil {
                            showingError = true
                        }
                    }
                }
            }
        }
        .task {
            await feedStore.load()

            // Check if launch agent setup is needed (macOS only)
            #if os(macOS)
            if LaunchAgentSetupView.shouldShowSetup {
                showingLaunchAgentSetup = true
            }
            #endif

            // Start background cache refill if needed
            if feedStore.cachedPostCount < GenerationService.cacheTargetSize {
                Task.detached { [generationService, feedStore] in
                    await generationService.refillCacheIfNeeded(preferences: feedStore.preferences.modelPreferences)
                    await feedStore.loadCacheCount()
                }
            }
        }
    }

    // MARK: - Feed List

    private var feedList: some View {
        ScrollView([.vertical, .horizontal], showsIndicators: true) {
            LazyVStack(alignment: .leading, spacing: 16 * (zoomLevel / 100)) {
                // Background generation banner
                if generationService.isGenerating {
                    generatingBanner
                }

                appHeader
                sortAndSettingsRow
                feedHeader

                ForEach(feedStore.sortedPosts) { post in
                    PostView(
                        post: post,
                        persona: feedStore.persona(for: post),
                        isUnread: feedStore.isUnread(post),
                        zoomLevel: zoomLevel
                    )
                }

                sessionSummary
            }
            .padding()
            .frame(minWidth: 400, maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
    }

    // MARK: - Generating Banner

    private var generatingBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .symbolEffect(.pulse.byLayer, isActive: true)
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 2) {
                Text("Generating posts in background...")
                    .font(.subheadline)
                    .fontWeight(.medium)

                if let provider = generationService.activeProvider {
                    HStack(spacing: 4) {
                        Text("Using \(provider.displayName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if generationService.currentAttempt > 1 {
                            Text("· Retry \(generationService.currentAttempt)")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }

            Spacer()

            Text("You'll be notified when complete")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - App Header

    private var appHeader: some View {
        VStack(spacing: 8) {
            Text("Neuro-safe social feed with AI personas powered by your Claude Max account.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                Task {
                    await loadNewPosts()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    if feedStore.cachedPostCount > 0 {
                        Text("New posts (\(feedStore.cachedPostCount) ready)")
                            .fontWeight(.medium)
                    } else {
                        Text("New posts")
                            .fontWeight(.medium)
                    }
                }
                .font(.headline)
                .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
            .disabled(generationService.isGenerating)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    /// Load new posts - instant from cache if available, otherwise show generate panel
    private func loadNewPosts() async {
        if feedStore.cachedPostCount > 0 {
            // Instant load from cache
            do {
                let revealed = try await feedStore.revealCachedPosts()
                print("[FeedView] Revealed \(revealed) cached posts instantly")

                // Trigger background refill
                Task.detached { [generationService, feedStore] in
                    await generationService.refillCacheIfNeeded(preferences: feedStore.preferences.modelPreferences)
                    await feedStore.loadCacheCount()
                }
            } catch {
                print("[FeedView] Failed to reveal cache: \(error)")
                showGeneratePanelOrSetup()
            }
        } else {
            // No cache - show generate panel (or setup if needed)
            showGeneratePanelOrSetup()
        }
    }

    /// Show generate panel, or setup prompt if launch agent not installed
    private func showGeneratePanelOrSetup() {
        #if os(macOS)
        if !LaunchAgentSetupView.isLaunchAgentInstalled && !LaunchAgentSetupView.hasCompletedSetup {
            showingLaunchAgentSetup = true
        } else {
            showingGeneratePanel = true
        }
        #else
        showingGeneratePanel = true
        #endif
    }

    // MARK: - Sort and Settings Row

    private var sortAndSettingsRow: some View {
        HStack {
            // Sort picker
            Menu {
                ForEach(SortMode.allCases) { mode in
                    Button {
                        feedStore.sortMode = mode
                    } label: {
                        Label(mode.displayName, systemImage: mode.icon)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: feedStore.sortMode.icon)
                    Text(feedStore.sortMode.displayName)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            // Zoom controls
            HStack(spacing: 4) {
                Button {
                    zoomLevel = max(50, zoomLevel - 10)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                }
                .buttonStyle(.plain)
                .disabled(zoomLevel <= 50)

                Text("\(Int(zoomLevel))%")
                    .font(.caption)
                    .monospacedDigit()
                    .frame(width: 40)

                Button {
                    zoomLevel = min(200, zoomLevel + 10)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                }
                .buttonStyle(.plain)
                .disabled(zoomLevel >= 200)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())

            // Settings link
            Button {
                showingSettings = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "gearshape")
                    Text("Settings")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Feed Header

    private var feedHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Settings tagline
            Button {
                showingSettings = true
            } label: {
                Text("Social media provisioned for your psychological well-being.")
                    .font(.caption)
                    .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)

            HStack {
                Text("\(feedStore.unreadCount) new posts")
                    .font(.subheadline)
                    .foregroundStyle(.green)

                Spacer()
            }

            HStack(spacing: 4) {
                Text("Profile:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("[L · E · B · M]")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("▁▂▃▄▅▆▇█")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)

                Text("low→high")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Session Summary

    private var sessionSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Session Summary")
                .font(.headline)

            HStack {
                Text("Posts: \(feedStore.sortedPosts.count)")
                Text("·")
                Text("\(feedStore.unreadCount) new")
                    .foregroundStyle(.green)
            }
            .font(.subheadline)

            HStack(spacing: 4) {
                Text("Cumulative:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(cumulativeProfile)
                    .font(.system(size: 16, design: .monospaced))

                Text("(L E B M)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task {
                    try? await feedStore.markAllAsRead()
                }
            } label: {
                Label("Mark all as read", systemImage: "checkmark.circle")
                    .font(.subheadline)
            }
            .buttonStyle(.bordered)
            .tint(.green)
            .disabled(feedStore.unreadCount == 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var cumulativeProfile: String {
        guard !feedStore.sortedPosts.isEmpty else { return "▁▁▁▁" }

        let posts = feedStore.sortedPosts
        let count = Double(posts.count)

        let avgL = posts.reduce(0) { $0 + $1.learningScore } / count
        let avgE = posts.reduce(0) { $0 + $1.engagementScore } / count
        let avgB = posts.reduce(0) { $0 + $1.breakthroughPotential } / count
        let avgM = posts.reduce(0) { $0 + $1.moodElevationScore } / count

        return [avgL, avgE, avgB, avgM].map { scoreToBar($0) }.joined()
    }

    private func scoreToBar(_ score: Double) -> String {
        switch score {
        case 0.93...: return "█"
        case 0.86..<0.93: return "▇"
        case 0.79..<0.86: return "▆"
        case 0.72..<0.79: return "▅"
        case 0.65..<0.72: return "▄"
        case 0.58..<0.65: return "▃"
        case 0.51..<0.58: return "▂"
        default: return "▁"
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Posts Yet", systemImage: "text.bubble")
        } description: {
            VStack(spacing: 8) {
                Text("Neuro-safe social feed with AI personas powered by your Claude Max account.")
                    .foregroundStyle(.secondary)

                #if os(macOS)
                Text("Click Generate to create posts with Claude Code.")
                #else
                Text("Make sure your Mac is running the ASF watcher, then tap Generate.")
                #endif
            }
        } actions: {
            generateButton
        }
    }

    // MARK: - Toolbar Items

    @ViewBuilder
    private var generateButton: some View {
        Button {
            showingGeneratePanel = true
        } label: {
            HStack(spacing: 4) {
                if generationService.isGenerating {
                    // Subtle indicator that generation is running in background
                    Image(systemName: "sparkles")
                        .symbolEffect(.pulse.byLayer, isActive: true)
                    Text("Generating...")
                        .font(.caption)
                } else {
                    Label("Generate", systemImage: "sparkles")
                }
            }
        }
        .disabled(generationService.isGenerating)
    }

    // MARK: - Generate Panel

    private var generatePanel: some View {
        VStack(spacing: 0) {
            // Header
            Text("Generate Posts")
                .font(.headline)
                .padding()

            Divider()

            // Content
            VStack(alignment: .leading, spacing: 20) {
                // Count section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Number of Posts")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Stepper(value: $generateCount, in: 1...50) {
                        HStack {
                            Text("\(generateCount) posts")
                                .font(.title2)
                                .monospacedDigit()
                            Spacer()
                        }
                    }
                }

                Divider()

                // Target section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Optimization Target")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    ForEach(GenerationTarget.allCases) { target in
                        Button {
                            generateTarget = target
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: target.icon)
                                    .frame(width: 24)
                                    .foregroundStyle(generateTarget == target ? .white : .primary)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(target.rawValue)
                                        .fontWeight(generateTarget == target ? .semibold : .regular)
                                    Text(target.description)
                                        .font(.caption)
                                        .foregroundStyle(generateTarget == target ? .white.opacity(0.8) : .secondary)
                                }

                                Spacer()

                                if generateTarget == target {
                                    Image(systemName: "checkmark")
                                        .fontWeight(.semibold)
                                }
                            }
                            .padding(10)
                            .background(generateTarget == target ? Color.accentColor : Color.clear)
                            .foregroundStyle(generateTarget == target ? .white : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                // Action buttons
                HStack {
                    Button("Cancel") {
                        showingGeneratePanel = false
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button {
                        showingGeneratePanel = false
                        Task {
                            // Pass followed persona IDs if filtering by follows
                            let personaIds = feedStore.isFilteringByFollows ? Array(feedStore.followedPersonaIds) : nil
                            await generationService.generate(
                                count: generateCount,
                                target: generateTarget,
                                preferences: feedStore.preferences.modelPreferences,
                                personaIds: personaIds
                            )
                        }
                    } label: {
                        Label("Generate \(generateCount) Posts", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .padding()
        }
        .frame(width: 340, height: 480)
    }
}

// MARK: - Preview

#Preview {
    FeedView()
}
