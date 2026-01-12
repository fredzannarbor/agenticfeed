import SwiftUI
import UserNotifications
#if os(iOS)
import UIKit
#endif

@main
struct ASFClientApp: App {
    @StateObject private var notificationService = NotificationService.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var preferences: Preferences = .default
    @State private var isLoading = true
    @State private var showOnboarding = false

    init() {
        // Set up notification delegate
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if isLoading {
                    ProgressView("Loading...")
                } else if showOnboarding {
                    OnboardingCoordinator(preferences: $preferences) {
                        showOnboarding = false
                        Task {
                            try? await savePreferences()
                        }
                    }
                } else {
                    ContentView(preferences: $preferences) {
                        try await savePreferences()
                    }
                }
            }
            .task {
                await loadPreferences()

                // Check if onboarding is needed
                showOnboarding = preferences.needsOnboarding

                // Request notification permissions
                await notificationService.checkAuthorization()
                if !notificationService.isAuthorized {
                    _ = await notificationService.requestAuthorization()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task {
                        await notificationService.clearBadge()
                    }
                }
            }
        }
        #if os(macOS)
        .commands {
            CommandGroup(replacing: .newItem) {}

            CommandMenu("Feed") {
                Button("Refresh") {
                    NotificationCenter.default.post(name: .refreshFeed, object: nil)
                }
                .keyboardShortcut("r")

                Divider()

                Button("Generate New Posts") {
                    NotificationCenter.default.post(name: .generatePosts, object: nil)
                }
                .keyboardShortcut("g")
            }
        }
        #endif

        #if os(macOS)
        Settings {
            MacSettingsView()
        }
        #endif
    }
}

// MARK: - Preferences Loading

extension ASFClientApp {
    func loadPreferences() async {
        let url = iCloudContainer.shared.preferencesURL
        if FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url) {
            let decoder = JSONDecoder()
            if let loaded = try? decoder.decode(Preferences.self, from: data) {
                preferences = loaded
            }
        }
        isLoading = false
    }

    func savePreferences() async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(preferences)
        try data.write(to: iCloudContainer.shared.preferencesURL, options: .atomic)
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let refreshFeed = Notification.Name("refreshFeed")
    static let generatePosts = Notification.Name("generatePosts")
}

// MARK: - Mac Settings Scene

#if os(macOS)
struct MacSettingsView: View {
    @State private var preferences: Preferences = .default
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
            } else {
                SettingsView(preferences: $preferences) {
                    Task {
                        try? await savePreferences()
                    }
                }
            }
        }
        .task {
            await loadPreferences()
        }
    }

    private func loadPreferences() async {
        let url = iCloudContainer.shared.preferencesURL
        if FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url) {
            let decoder = JSONDecoder()
            if let loaded = try? decoder.decode(Preferences.self, from: data) {
                preferences = loaded
            }
        }
        isLoading = false
    }

    private func savePreferences() async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        let data = try encoder.encode(preferences)
        try data.write(to: iCloudContainer.shared.preferencesURL, options: .atomic)
    }
}
#endif
