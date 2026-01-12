import SwiftUI

/// Value proposition page showing LEBM neurochemical optimization
struct OnboardingValuePropView: View {
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Header
            VStack(spacing: 16) {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.system(size: 60))
                    .foregroundStyle(.linearGradient(
                        colors: [.green, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))

                Text("Optimized for You")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Every post is scored across four neurochemical dimensions")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            // LEBM dimensions
            VStack(spacing: 20) {
                NeurochemicalRow(
                    letter: "L",
                    name: "Learning",
                    icon: "book.fill",
                    color: .blue,
                    description: "Acquire new knowledge and deepen understanding"
                )

                NeurochemicalRow(
                    letter: "E",
                    name: "Engagement",
                    icon: "heart.fill",
                    color: .orange,
                    description: "Content that captures attention and sparks curiosity"
                )

                NeurochemicalRow(
                    letter: "B",
                    name: "Breakthrough",
                    icon: "lightbulb.fill",
                    color: .green,
                    description: "Aha moments and paradigm-shifting insights"
                )

                NeurochemicalRow(
                    letter: "M",
                    name: "Mood",
                    icon: "sun.max.fill",
                    color: .purple,
                    description: "Elevate your emotional state and well-being"
                )
            }
            .padding(.horizontal, 32)

            Spacer()

            // Explanation with science link
            VStack(spacing: 8) {
                Text("Adjust the weights in Settings to personalize your feed experience")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Link(destination: URL(string: "https://nimblebooks.com/neurosafe-science")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "book.pages")
                        Text("Here comes the science")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.blue)
                }
            }
            .padding(.horizontal, 32)

            Button(action: onNext) {
                Text("Next")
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

/// A row showing a neurochemical dimension
struct NeurochemicalRow: View {
    let letter: String
    let name: String
    let icon: String
    let color: Color
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            // Letter badge
            Text(letter)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(color)
                .cornerRadius(8)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .foregroundColor(color)
                    Text(name)
                        .font(.headline)
                }

                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingValuePropView {}
}
