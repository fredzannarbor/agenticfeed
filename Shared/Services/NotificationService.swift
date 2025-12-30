import Foundation
import UserNotifications
#if os(macOS)
import AppKit
#endif

/// Service for managing local notifications for new posts
@MainActor
final class NotificationService: ObservableObject {
    static let shared = NotificationService()

    @Published private(set) var isAuthorized = false
    @Published private(set) var pendingNotifications: Int = 0

    private let center = UNUserNotificationCenter.current()
    private let notificationCategory = "NEW_POSTS"

    private init() {}

    // MARK: - Authorization

    /// Request notification permissions
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted

            if granted {
                await setupCategories()
            }

            return granted
        } catch {
            print("[NotificationService] Authorization failed: \(error)")
            return false
        }
    }

    /// Check current authorization status
    func checkAuthorization() async {
        let settings = await center.notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized
    }

    // MARK: - Categories

    private func setupCategories() async {
        let viewAction = UNNotificationAction(
            identifier: "VIEW_FEED",
            title: "View Feed",
            options: [.foreground]
        )

        let dismissAction = UNNotificationAction(
            identifier: "DISMISS",
            title: "Dismiss",
            options: [.destructive]
        )

        let category = UNNotificationCategory(
            identifier: notificationCategory,
            actions: [viewAction, dismissAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        center.setNotificationCategories([category])
    }

    // MARK: - Scheduling

    /// Notify user about new posts
    func notifyNewPosts(count: Int, from personas: [String] = []) async {
        guard isAuthorized, count > 0 else { return }

        let content = UNMutableNotificationContent()

        if count == 1 {
            content.title = "New Post"
            if let persona = personas.first {
                content.body = "\(persona) shared a new insight"
            } else {
                content.body = "A new post is waiting in your feed"
            }
        } else {
            content.title = "\(count) New Posts"
            if personas.count == 1, let persona = personas.first {
                content.body = "\(persona) shared \(count) new insights"
            } else if personas.count > 1 {
                let names = personas.prefix(3).joined(separator: ", ")
                content.body = "From \(names) and others"
            } else {
                content.body = "New insights are waiting in your feed"
            }
        }

        content.sound = .default
        content.badge = NSNumber(value: count)
        content.categoryIdentifier = notificationCategory

        // Add custom data
        content.userInfo = [
            "postCount": count,
            "personas": personas
        ]

        // Create trigger (immediate)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let request = UNNotificationRequest(
            identifier: "new-posts-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            print("[NotificationService] Scheduled notification for \(count) new posts")
        } catch {
            print("[NotificationService] Failed to schedule: \(error)")
        }
    }

    /// Notify about generation completion
    func notifyGenerationComplete(count: Int, provider: ModelProvider) async {
        guard isAuthorized, count > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Posts Generated"
        content.body = "\(count) new posts created with \(provider.displayName)"
        content.sound = .default
        content.badge = NSNumber(value: count)
        content.categoryIdentifier = notificationCategory

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let request = UNNotificationRequest(
            identifier: "generation-complete-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
        } catch {
            print("[NotificationService] Failed to schedule generation notification: \(error)")
        }
    }

    // MARK: - Badge Management

    /// Clear the badge count
    func clearBadge() async {
        #if os(iOS)
        await MainActor.run {
            UNUserNotificationCenter.current().setBadgeCount(0)
        }
        #else
        // macOS badge handling
        NSApplication.shared.dockTile.badgeLabel = nil
        #endif
    }

    /// Update badge count
    func updateBadge(count: Int) async {
        #if os(iOS)
        await MainActor.run {
            UNUserNotificationCenter.current().setBadgeCount(count)
        }
        #else
        if count > 0 {
            NSApplication.shared.dockTile.badgeLabel = "\(count)"
        } else {
            NSApplication.shared.dockTile.badgeLabel = nil
        }
        #endif
    }

    // MARK: - Pending Notifications

    /// Get count of pending notifications
    func refreshPendingCount() async {
        let pending = await center.pendingNotificationRequests()
        pendingNotifications = pending.count
    }

    /// Remove all pending notifications
    func removeAllPending() {
        center.removeAllPendingNotificationRequests()
        pendingNotifications = 0
    }

    /// Remove all delivered notifications
    func removeAllDelivered() {
        center.removeAllDeliveredNotifications()
    }
}

// MARK: - Notification Delegate

/// Delegate for handling notification interactions
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    // Called when notification is tapped
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let actionIdentifier = response.actionIdentifier

        switch actionIdentifier {
        case "VIEW_FEED", UNNotificationDefaultActionIdentifier:
            // User tapped the notification - app will open to feed
            await NotificationService.shared.clearBadge()

        case "DISMISS", UNNotificationDismissActionIdentifier:
            // User dismissed the notification
            break

        default:
            break
        }
    }

    // Called when notification arrives while app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // Show notification even when app is in foreground
        return [.banner, .sound, .badge]
    }
}
