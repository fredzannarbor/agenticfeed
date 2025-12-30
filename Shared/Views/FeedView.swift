import SwiftUI

/// Main feed view showing all posts
struct FeedView: View {
    @StateObject private var feedStore = FeedStore()
    @StateObject private var generationService = GenerationService()
    @State private var showingSettings = false
    @State private var showingError = false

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
        }
    }

    // MARK: - Feed List

    private var feedList: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                appHeader
                sortAndSettingsRow
                feedHeader

                ForEach(feedStore.sortedPosts) { post in
                    PostView(
                        post: post,
                        persona: feedStore.persona(for: post),
                        isUnread: feedStore.isUnread(post)
                    )
                }

                sessionSummary
            }
            .padding()
        }
    }

    // MARK: - App Header

    private var appHeader: some View {
        VStack(spacing: 4) {
            Text("Neuro-safe social feed with AI personas powered by your Claude Max account.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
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
        if generationService.isGenerating {
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.small)
                if let provider = generationService.activeProvider {
                    Text(provider.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if generationService.currentAttempt > 1 {
                    Text("(retry \(generationService.currentAttempt))")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
        } else {
            Button {
                Task {
                    await generationService.generate(
                        count: 10,
                        preferences: feedStore.preferences.modelPreferences
                    )
                }
            } label: {
                Label("Generate", systemImage: "sparkles")
            }
        }
    }
}

// MARK: - Preview

#Preview {
    FeedView()
}
