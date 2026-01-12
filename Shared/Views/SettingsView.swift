import SwiftUI

/// Settings view for adjusting neurochemical weights and preferences
struct SettingsView: View {
    @Binding var preferences: Preferences
    let onSave: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                WeightSlider(
                    label: "Learning",
                    icon: "book.fill",
                    color: .blue,
                    value: $preferences.learningWeight
                )

                WeightSlider(
                    label: "Engagement",
                    icon: "heart.fill",
                    color: .orange,
                    value: $preferences.engagementWeight
                )

                WeightSlider(
                    label: "Breakthrough",
                    icon: "lightbulb.fill",
                    color: .green,
                    value: $preferences.breakthroughWeight
                )

                WeightSlider(
                    label: "Mood",
                    icon: "sun.max.fill",
                    color: .purple,
                    value: $preferences.moodWeight
                )
            } header: {
                Text("Neurochemical Weights")
            } footer: {
                Text("Adjust how posts are scored in 'Optimized' sort mode. Weights should sum to 1.0.")
            }

            Section {
                Picker("Default Sort", selection: $preferences.defaultSort) {
                    ForEach(SortMode.allCases) { mode in
                        Label(mode.displayName, systemImage: mode.icon)
                            .tag(mode)
                    }
                }
            } header: {
                Text("Display")
            }

            Section {
                NavigationLink {
                    ModelSettingsView(modelPreferences: $preferences.modelPreferences)
                } label: {
                    HStack {
                        Image(systemName: "cpu")
                            .foregroundStyle(.blue)
                        Text("Model Providers")
                        Spacer()
                        Text(preferences.modelPreferences.defaultProvider.displayName)
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    GenerationHistoryView()
                } label: {
                    HStack {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(.green)
                        Text("Generation History")
                        Spacer()
                        Text("\(GenerationHistory.shared.totalGenerations)")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("AI Models")
            } footer: {
                Text("Configure which AI models to use for post generation. View generation history and statistics.")
            }

            Section {
                if let lastRead = preferences.lastReadAt {
                    HStack {
                        Text("Last marked read")
                        Spacer()
                        Text(lastRead, style: .relative)
                            .foregroundStyle(.secondary)
                    }

                    Button("Clear read status") {
                        preferences.lastReadAt = nil
                    }
                    .foregroundStyle(.red)
                } else {
                    Text("No posts marked as read")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Read Status")
            }

            Section {
                HStack {
                    Text("Total Weight")
                    Spacer()
                    Text(String(format: "%.2f", totalWeight))
                        .foregroundStyle(weightIsValid ? .green : .red)
                }

                Button("Reset to Defaults") {
                    preferences = .default
                }
            } header: {
                Text("Summary")
            }

            #if DEBUG
            debugSection
            #endif
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    onSave()
                    dismiss()
                }
            }

            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 500)
        #endif
    }

    private var totalWeight: Double {
        preferences.learningWeight +
        preferences.engagementWeight +
        preferences.breakthroughWeight +
        preferences.moodWeight
    }

    private var weightIsValid: Bool {
        abs(totalWeight - 1.0) < 0.01
    }

    #if DEBUG
    private var debugSection: some View {
        Section {
            // Onboarding toggle
            Toggle(isOn: Binding(
                get: { preferences.hasCompletedOnboarding },
                set: { newValue in
                    preferences.hasCompletedOnboarding = newValue
                    if !newValue {
                        preferences.onboardingVersion = 0
                    } else {
                        preferences.onboardingVersion = Preferences.currentOnboardingVersion
                    }
                }
            )) {
                HStack {
                    Image(systemName: "hand.wave.fill")
                        .foregroundStyle(.orange)
                    Text("Onboarding Completed")
                }
            }

            // Show onboarding version
            HStack {
                Text("Onboarding Version")
                Spacer()
                Text("\(preferences.onboardingVersion) / \(Preferences.currentOnboardingVersion)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            // Premium toggle
            Toggle(isOn: Binding(
                get: { SubscriptionService.shared.debugForcePremium },
                set: { SubscriptionService.shared.debugForcePremium = $0 }
            )) {
                HStack {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text("Force Premium")
                }
            }

            // Subscription status
            HStack {
                Text("Subscription Tier")
                Spacer()
                Text(preferences.subscriptionStatus.tier.displayName)
                    .foregroundStyle(.secondary)
            }

            // Following stats
            HStack {
                Text("Following")
                Spacer()
                Text("\(preferences.followedPersonaIds.count) personas")
                    .foregroundStyle(.secondary)
            }

            // Clear follows
            Button("Clear All Follows") {
                preferences.followedPersonaIds = []
            }
            .foregroundStyle(.red)

            // Reset tooltips
            Button("Reset Progressive Tooltips") {
                preferences.seenTooltips = []
                preferences.showProgressiveTooltips = true
            }
            .foregroundStyle(.orange)

        } header: {
            Label("Developer Options", systemImage: "hammer.fill")
        } footer: {
            Text("These options are only visible in DEBUG builds.")
        }
    }
    #endif
}

/// Slider for adjusting a single weight
struct WeightSlider: View {
    let label: String
    let icon: String
    let color: Color
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)

                Text(label)

                Spacer()

                Text(String(format: "%.0f%%", value * 100))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Slider(value: $value, in: 0...0.5, step: 0.05)
                .tint(color)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview

#Preview {
    SettingsView(preferences: .constant(.default)) {}
}
