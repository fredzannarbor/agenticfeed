import SwiftUI

/// Coordinates the 3-page onboarding wizard
struct OnboardingCoordinator: View {
    @Binding var preferences: Preferences
    let onComplete: () -> Void

    @State private var currentPage = 0
    @State private var selectedPersonaIds: Set<String> = []

    @ObservedObject private var personaPoolService = PersonaPoolService.shared
    @ObservedObject private var followingService = FollowingService.shared

    private let totalPages = 3

    var body: some View {
        ZStack {
            // Page content
            TabView(selection: $currentPage) {
                OnboardingWelcomeView(onNext: nextPage)
                    .tag(0)

                OnboardingValuePropView(onNext: nextPage)
                    .tag(1)

                OnboardingFirstFollowView(
                    selectedIds: $selectedPersonaIds,
                    personas: personaPoolService.starterPersonas(),
                    onComplete: completeOnboarding
                )
                .tag(2)
            }
            #if os(iOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #endif
            .animation(.easeInOut, value: currentPage)

            // Skip button overlay
            VStack {
                HStack {
                    Spacer()
                    Button("Skip") {
                        skipOnboarding()
                    }
                    .foregroundStyle(.secondary)
                    .padding()
                }
                Spacer()
            }

            // Page indicators
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    ForEach(0..<totalPages, id: \.self) { index in
                        Circle()
                            .fill(index == currentPage ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                .padding(.bottom, 50)
            }
        }
        .task {
            await personaPoolService.loadPersonas()
        }
    }

    private func nextPage() {
        withAnimation {
            if currentPage < totalPages - 1 {
                currentPage += 1
            }
        }
    }

    private func skipOnboarding() {
        preferences.hasCompletedOnboarding = true
        preferences.onboardingVersion = Preferences.currentOnboardingVersion
        onComplete()
    }

    private func completeOnboarding() {
        // Follow selected personas
        for id in selectedPersonaIds {
            _ = followingService.follow(id)
        }

        // Sync to preferences
        followingService.syncToPreferences(&preferences)

        // Mark onboarding complete
        preferences.hasCompletedOnboarding = true
        preferences.onboardingVersion = Preferences.currentOnboardingVersion

        onComplete()
    }
}

// MARK: - Preview

#Preview {
    OnboardingCoordinator(preferences: .constant(.default)) {}
}
