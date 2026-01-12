import SwiftUI

/// Main content view with tab navigation
struct ContentView: View {
    @Binding var preferences: Preferences
    let onSavePreferences: () async throws -> Void

    @State private var selectedTab = 0

    @ObservedObject private var followingService = FollowingService.shared
    @ObservedObject private var subscriptionService = SubscriptionService.shared

    var body: some View {
        TabView(selection: $selectedTab) {
            // Feed tab
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "rectangle.stack.fill")
                }
                .tag(0)

            // Discover tab
            PersonaBrowserView()
                .tabItem {
                    Label("Discover", systemImage: "magnifyingglass")
                }
                .tag(1)

            // My Personas tab
            MyPersonasView()
                .tabItem {
                    Label("My Personas", systemImage: "person.2.fill")
                }
                .tag(2)

            // Settings tab (SettingsView has its own NavigationStack)
            SettingsView(preferences: $preferences) {
                Task {
                    try? await onSavePreferences()
                }
            }
            .tabItem {
                Label("Settings", systemImage: "gear")
            }
            .tag(3)
        }
        .onAppear {
            // Sync followed personas from preferences
            followingService.load(from: preferences)
        }
        .onChange(of: followingService.followedIds) { _, _ in
            // Sync back to preferences when follows change
            followingService.syncToPreferences(&preferences)
            Task {
                try? await onSavePreferences()
            }
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView(preferences: .constant(.default)) {}
}
