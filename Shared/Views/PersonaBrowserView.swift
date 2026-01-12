import SwiftUI

/// View for browsing and discovering personas
struct PersonaBrowserView: View {
    @ObservedObject private var poolService = PersonaPoolService.shared
    @ObservedObject private var followingService = FollowingService.shared

    @State private var searchText = ""
    @State private var selectedSpecialty: String?
    @State private var selectedImprint: String?
    @State private var selectedNeurochemical: String?
    @State private var showingFilters = false

    var filteredPersonas: [Persona] {
        poolService.filter(
            searchText: searchText,
            specialty: selectedSpecialty,
            imprint: selectedImprint,
            neurochemical: selectedNeurochemical
        )
    }

    var hasActiveFilters: Bool {
        selectedSpecialty != nil || selectedImprint != nil || selectedNeurochemical != nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter chips
                if hasActiveFilters || showingFilters {
                    filterChipsSection
                }

                // Results
                if poolService.isLoading {
                    ProgressView("Loading personas...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredPersonas.isEmpty {
                    emptyState
                } else {
                    personaList
                }
            }
            .navigationTitle("Discover")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .searchable(text: $searchText, prompt: "Search personas")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingFilters.toggle()
                    } label: {
                        Image(systemName: hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    }
                }
            }
        }
        .task {
            if poolService.allPersonas.isEmpty {
                await poolService.loadPersonas()
            }
        }
    }

    private var filterChipsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Specialty filter
                FilterChipMenu(
                    title: "Specialty",
                    selection: $selectedSpecialty,
                    options: poolService.specialties
                )

                // Imprint filter
                if !poolService.imprints.isEmpty {
                    FilterChipMenu(
                        title: "Imprint",
                        selection: $selectedImprint,
                        options: poolService.imprints
                    )
                }

                // Neurochemical filter
                FilterChipMenu(
                    title: "Benefit",
                    selection: $selectedNeurochemical,
                    options: poolService.neurochemicalBenefits
                )

                // Clear all
                if hasActiveFilters {
                    Button {
                        clearFilters()
                    } label: {
                        Text("Clear")
                            .font(.subheadline)
                            .foregroundColor(.red)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(Color.secondary.opacity(0.05))
    }

    private var personaList: some View {
        List {
            ForEach(filteredPersonas) { persona in
                NavigationLink {
                    PersonaProfileView(persona: persona)
                } label: {
                    PersonaRowView(persona: persona)
                }
            }
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Personas Found", systemImage: "person.slash")
        } description: {
            Text(searchText.isEmpty ? "Try adjusting your filters" : "No personas match '\(searchText)'")
        } actions: {
            if hasActiveFilters {
                Button("Clear Filters") {
                    clearFilters()
                }
            }
        }
    }

    private func clearFilters() {
        selectedSpecialty = nil
        selectedImprint = nil
        selectedNeurochemical = nil
    }
}

/// Row view for a persona in the list
struct PersonaRowView: View {
    let persona: Persona

    @ObservedObject private var followingService = FollowingService.shared

    var body: some View {
        HStack(spacing: 12) {
            // Glyph
            Text(persona.glyph)
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(10)

            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(persona.name)
                        .font(.headline)

                    if followingService.isFollowing(persona.personaId) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }

                Text(persona.specialty)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let benefit = persona.neurochemicalBenefit {
                    Text(benefit)
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }

            Spacer()

            FollowButton(personaId: persona.personaId, size: .compact)
        }
        .padding(.vertical, 4)
    }
}

/// Filter chip with dropdown menu
struct FilterChipMenu: View {
    let title: String
    @Binding var selection: String?
    let options: [String]

    var body: some View {
        Menu {
            Button {
                selection = nil
            } label: {
                HStack {
                    Text("All")
                    if selection == nil {
                        Image(systemName: "checkmark")
                    }
                }
            }

            Divider()

            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    HStack {
                        Text(option)
                        if selection == option {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selection ?? title)
                    .font(.subheadline)
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(selection != nil ? Color.accentColor : Color.secondary.opacity(0.15))
            .foregroundColor(selection != nil ? .white : .primary)
            .cornerRadius(16)
        }
    }
}

// MARK: - Preview

#Preview {
    PersonaBrowserView()
}
