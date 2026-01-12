import SwiftUI

/// Page for selecting initial personas to follow
struct OnboardingFirstFollowView: View {
    @Binding var selectedIds: Set<String>
    let personas: [Persona]
    let onComplete: () -> Void

    var canProceed: Bool {
        !selectedIds.isEmpty
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Header
            VStack(spacing: 12) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 50))
                    .foregroundStyle(.blue)

                Text("Follow Your First Personas")
                    .font(.title)
                    .fontWeight(.bold)

                Text("Select at least one persona to get started. You can always discover more later.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            // Persona cards
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(personas) { persona in
                        StarterPersonaCard(
                            persona: persona,
                            isSelected: selectedIds.contains(persona.personaId),
                            onTap: {
                                toggleSelection(persona.personaId)
                            }
                        )
                    }
                }
                .padding(.horizontal, 24)
            }
            .frame(maxHeight: 400)

            Spacer()

            // Selection count
            if !selectedIds.isEmpty {
                Text("\(selectedIds.count) persona\(selectedIds.count == 1 ? "" : "s") selected")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button(action: onComplete) {
                HStack {
                    Text(canProceed ? "Start Exploring" : "Select at least one")
                    if canProceed {
                        Image(systemName: "arrow.right")
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(canProceed ? Color.accentColor : Color.secondary.opacity(0.3))
                .foregroundColor(canProceed ? .white : .secondary)
                .cornerRadius(12)
            }
            .disabled(!canProceed)
            .padding(.horizontal, 32)
            .padding(.bottom, 80)
        }
    }

    private func toggleSelection(_ id: String) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }
}

/// Card for a starter persona
struct StarterPersonaCard: View {
    let persona: Persona
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Glyph
                Text(persona.glyph)
                    .font(.title)
                    .frame(width: 50, height: 50)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(12)

                // Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(persona.name)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(persona.specialty)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let benefit = persona.neurochemicalBenefit {
                        Text(benefit)
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                }

                Spacer()

                // Selection indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .green : .secondary.opacity(0.3))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    OnboardingFirstFollowView(
        selectedIds: .constant(["1"]),
        personas: [
            Persona(id: "1", name: "Dr. Ada Lovelace", glyph: "🔬", specialty: "Computer Science"),
            Persona(id: "2", name: "Marcus Aurelius", glyph: "📜", specialty: "Philosophy"),
            Persona(id: "3", name: "Marie Curie", glyph: "⚗️", specialty: "Physics")
        ],
        onComplete: {}
    )
}
