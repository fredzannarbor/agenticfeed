import SwiftUI

/// Multi-step wizard for creating a custom persona
struct PersonaCreationWizard: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject private var followingService = FollowingService.shared

    @State private var currentStep = 0
    @State private var isCreating = false
    @State private var errorMessage: String?

    // Step 1: Basics
    @State private var name = ""
    @State private var glyph = "🧠"
    @State private var specialty = ""

    // Step 2: Goals
    @State private var primaryGoal = ""
    @State private var secondaryGoal = ""

    // Step 3: Personality
    @State private var bio = ""
    @State private var interests = ""
    @State private var writingStyle = ""

    private let availableGlyphs = ["🧠", "📚", "🔬", "🎨", "💡", "🌟", "🎯", "🔮", "🌿", "⚡", "🎭", "🧪", "📊", "🎵", "🌎"]

    var canProceed: Bool {
        switch currentStep {
        case 0:
            return !name.isEmpty && !specialty.isEmpty
        case 1:
            return !primaryGoal.isEmpty
        case 2:
            return true
        default:
            return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Progress indicator
                progressIndicator

                // Step content
                TabView(selection: $currentStep) {
                    basicsStep.tag(0)
                    goalsStep.tag(1)
                    personalityStep.tag(2)
                    reviewStep.tag(3)
                }
                #if os(iOS)
                .tabViewStyle(.page(indexDisplayMode: .never))
                #endif
                .animation(.easeInOut, value: currentStep)

                // Navigation buttons
                navigationButtons
            }
            .navigationTitle("Create Persona")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .alert("Error", isPresented: .init(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var progressIndicator: some View {
        HStack(spacing: 4) {
            ForEach(0..<4) { step in
                Rectangle()
                    .fill(step <= currentStep ? Color.accentColor : Color.secondary.opacity(0.3))
                    .frame(height: 3)
            }
        }
        .padding()
    }

    private var basicsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Step 1: Basics")
                    .font(.title2.bold())

                // Name
                VStack(alignment: .leading, spacing: 8) {
                    Text("Name")
                        .font(.headline)

                    TextField("e.g., Dr. Ada Lovelace", text: $name)
                        .textFieldStyle(.roundedBorder)
                }

                // Glyph picker
                VStack(alignment: .leading, spacing: 8) {
                    Text("Choose an Icon")
                        .font(.headline)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
                        ForEach(availableGlyphs, id: \.self) { emoji in
                            Button {
                                glyph = emoji
                            } label: {
                                Text(emoji)
                                    .font(.title)
                                    .frame(width: 44, height: 44)
                                    .background(glyph == emoji ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(glyph == emoji ? Color.accentColor : Color.clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Specialty
                VStack(alignment: .leading, spacing: 8) {
                    Text("Specialty")
                        .font(.headline)

                    TextField("e.g., Computer Science, Philosophy", text: $specialty)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .padding()
        }
    }

    private var goalsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Step 2: Goals")
                    .font(.title2.bold())

                Text("Define what this persona aims to achieve through their posts.")
                    .foregroundStyle(.secondary)

                // Primary goal
                VStack(alignment: .leading, spacing: 8) {
                    Text("Primary Goal")
                        .font(.headline)

                    TextField("e.g., Help readers understand complex algorithms", text: $primaryGoal)
                        .textFieldStyle(.roundedBorder)

                    Text("This is the main purpose that guides all content creation.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Secondary goal
                VStack(alignment: .leading, spacing: 8) {
                    Text("Secondary Goal (Optional)")
                        .font(.headline)

                    TextField("e.g., Inspire curiosity about mathematics", text: $secondaryGoal)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .padding()
        }
    }

    private var personalityStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Step 3: Personality")
                    .font(.title2.bold())

                // Bio
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bio (Optional)")
                        .font(.headline)

                    TextField("A brief description of the persona...", text: $bio, axis: .vertical)
                        .lineLimit(3...6)
                        .textFieldStyle(.roundedBorder)
                }

                // Interests
                VStack(alignment: .leading, spacing: 8) {
                    Text("Interests (Optional)")
                        .font(.headline)

                    TextField("e.g., algorithms, history, nature", text: $interests)
                        .textFieldStyle(.roundedBorder)

                    Text("Comma-separated list of topics")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Writing style
                VStack(alignment: .leading, spacing: 8) {
                    Text("Writing Style (Optional)")
                        .font(.headline)

                    TextField("e.g., Academic but accessible", text: $writingStyle)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .padding()
        }
    }

    private var reviewStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Step 4: Review")
                    .font(.title2.bold())

                // Preview card
                VStack(spacing: 16) {
                    Text(glyph)
                        .font(.system(size: 60))
                        .frame(width: 80, height: 80)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(16)

                    Text(name)
                        .font(.title2.bold())

                    Text(specialty)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(12)

                // Details
                VStack(alignment: .leading, spacing: 12) {
                    ReviewRow(label: "Primary Goal", value: primaryGoal)

                    if !secondaryGoal.isEmpty {
                        ReviewRow(label: "Secondary Goal", value: secondaryGoal)
                    }

                    if !bio.isEmpty {
                        ReviewRow(label: "Bio", value: bio)
                    }

                    if !interests.isEmpty {
                        ReviewRow(label: "Interests", value: interests)
                    }

                    if !writingStyle.isEmpty {
                        ReviewRow(label: "Writing Style", value: writingStyle)
                    }
                }
            }
            .padding()
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 16) {
            if currentStep > 0 {
                Button("Back") {
                    withAnimation {
                        currentStep -= 1
                    }
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            if currentStep < 3 {
                Button("Next") {
                    withAnimation {
                        currentStep += 1
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canProceed)
            } else {
                Button {
                    Task {
                        await createPersona()
                    }
                } label: {
                    if isCreating {
                        ProgressView()
                    } else {
                        Text("Create Persona")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isCreating)
            }
        }
        .padding()
    }

    private func createPersona() async {
        isCreating = true

        let interestsList = interests
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let persona = Persona(
            name: name,
            glyph: glyph,
            bio: bio.isEmpty ? nil : bio,
            specialty: specialty,
            personalityTraits: nil,
            interests: interestsList.isEmpty ? nil : interestsList,
            writingStyle: writingStyle.isEmpty ? nil : writingStyle,
            primaryGoal: primaryGoal,
            secondaryGoal: secondaryGoal.isEmpty ? nil : secondaryGoal,
            createdBy: "user"
        )

        let result = await followingService.createPersona(persona)

        isCreating = false

        switch result {
        case .success:
            dismiss()
        case .limitReached:
            errorMessage = "You've reached the maximum number of personas for your plan."
        case .error(let error):
            errorMessage = error.localizedDescription
        default:
            errorMessage = "Failed to create persona"
        }
    }
}

/// Review row for the final step
struct ReviewRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.subheadline)
        }
    }
}

// MARK: - Preview

#Preview {
    PersonaCreationWizard()
}
