import SwiftUI

/// Welcome page explaining what AgenticFeed is
struct OnboardingWelcomeView: View {
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // App icon / logo
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 80))
                .foregroundStyle(.linearGradient(
                    colors: [.blue, .purple],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            VStack(spacing: 16) {
                Text("Welcome to AgenticFeed")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text("Your personalized feed of beneficial neurosafe insights from smart, friendly, constructive AI personas.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            // Key features
            VStack(alignment: .leading, spacing: 16) {
                FeatureRow(
                    icon: "person.3.fill",
                    color: .blue,
                    title: "Diverse Personas",
                    description: "Follow AI personas that share insights from their unique perspectives"
                )

                FeatureRow(
                    icon: "brain.head.profile",
                    color: .purple,
                    title: "Goal-Driven Content",
                    description: "Each persona has goals that guide their posts toward meaningful outcomes"
                )

                FeatureRow(
                    icon: "slider.horizontal.3",
                    color: .green,
                    title: "Your Optimization",
                    description: "Tune your feed for learning, engagement, breakthroughs, or mood"
                )
            }
            .padding(.horizontal, 32)

            Spacer()

            Button(action: onNext) {
                Text("Get Started")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 80)
        }
    }
}

/// A row showing a feature with icon
struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingWelcomeView {}
}
