import SwiftUI

/// Button for following/unfollowing a persona with tier limit awareness
struct FollowButton: View {
    let personaId: String
    let size: FollowButtonSize

    @ObservedObject private var followingService = FollowingService.shared
    @ObservedObject private var subscriptionService = SubscriptionService.shared

    @State private var showingPaywall = false

    var isFollowing: Bool {
        followingService.isFollowing(personaId)
    }

    var body: some View {
        Button(action: handleTap) {
            switch size {
            case .compact:
                compactContent
            case .regular:
                regularContent
            case .large:
                largeContent
            }
        }
        .sheet(isPresented: $showingPaywall) {
            SubscriptionPaywallView()
        }
    }

    private var compactContent: some View {
        Image(systemName: isFollowing ? "checkmark.circle.fill" : "plus.circle")
            .font(.title2)
            .foregroundColor(isFollowing ? .green : .accentColor)
    }

    private var regularContent: some View {
        HStack(spacing: 6) {
            Image(systemName: isFollowing ? "checkmark" : "plus")
                .font(.caption.bold())

            Text(isFollowing ? "Following" : "Follow")
                .font(.subheadline.bold())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(isFollowing ? Color.secondary.opacity(0.2) : Color.accentColor)
        .foregroundColor(isFollowing ? .primary : .white)
        .cornerRadius(20)
    }

    private var largeContent: some View {
        HStack(spacing: 8) {
            Image(systemName: isFollowing ? "checkmark" : "plus")
                .font(.body.bold())

            Text(isFollowing ? "Following" : "Follow")
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(isFollowing ? Color.secondary.opacity(0.2) : Color.accentColor)
        .foregroundColor(isFollowing ? .primary : .white)
        .cornerRadius(12)
    }

    private func handleTap() {
        if isFollowing {
            // Always allow unfollowing
            _ = followingService.unfollow(personaId)
        } else {
            // Check if can follow
            if followingService.canFollowMore {
                _ = followingService.follow(personaId)
            } else {
                // Show paywall
                showingPaywall = true
            }
        }
    }
}

enum FollowButtonSize {
    case compact
    case regular
    case large
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        FollowButton(personaId: "test-1", size: .compact)
        FollowButton(personaId: "test-2", size: .regular)
        FollowButton(personaId: "test-3", size: .large)
            .padding(.horizontal)
    }
}
