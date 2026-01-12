import SwiftUI

/// View showing followed and created personas
struct MyPersonasView: View {
    @ObservedObject private var followingService = FollowingService.shared
    @ObservedObject private var poolService = PersonaPoolService.shared
    @ObservedObject private var subscriptionService = SubscriptionService.shared

    @State private var showingCreateWizard = false
    @State private var showingPaywall = false

    var followedPersonas: [Persona] {
        followingService.followedPersonas
    }

    var body: some View {
        NavigationStack {
            List {
                // Followed section
                followedSection

                // Created section
                createdSection
            }
            .navigationTitle("My Personas")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if followingService.canCreateMore {
                            showingCreateWizard = true
                        } else {
                            showingPaywall = true
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingCreateWizard) {
                PersonaCreationWizard()
            }
            .sheet(isPresented: $showingPaywall) {
                SubscriptionPaywallView()
            }
        }
    }

    private var followedSection: some View {
        Section {
            if followedPersonas.isEmpty {
                ContentUnavailableView {
                    Label("No Followed Personas", systemImage: "person.slash")
                } description: {
                    Text("Browse the Discover tab to find personas to follow")
                }
            } else {
                ForEach(followedPersonas) { persona in
                    NavigationLink {
                        PersonaProfileView(persona: persona)
                    } label: {
                        MyPersonaRow(persona: persona, isCreated: false)
                    }
                }
            }
        } header: {
            HStack {
                Text("Following")
                Spacer()
                Text("\(followedPersonas.count)/\(followingService.maxFollows == Int.max ? "∞" : String(followingService.maxFollows))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var createdSection: some View {
        Section {
            if followingService.createdPersonas.isEmpty {
                Button {
                    if followingService.canCreateMore {
                        showingCreateWizard = true
                    } else {
                        showingPaywall = true
                    }
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.accentColor)

                        VStack(alignment: .leading) {
                            Text("Create Your First Persona")
                                .font(.headline)

                            Text("Design an AI persona with custom goals")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                ForEach(followingService.createdPersonas) { persona in
                    NavigationLink {
                        PersonaProfileView(persona: persona)
                    } label: {
                        MyPersonaRow(persona: persona, isCreated: true)
                    }
                }
                .onDelete(perform: deleteCreatedPersonas)
            }
        } header: {
            HStack {
                Text("Created by You")
                Spacer()
                Text("\(followingService.createdPersonas.count)/\(followingService.maxCreatedPersonas)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            if !subscriptionService.isPremium {
                Text("Upgrade to Premium to create more personas")
                    .font(.caption)
            }
        }
    }

    private func deleteCreatedPersonas(at offsets: IndexSet) {
        for index in offsets {
            let persona = followingService.createdPersonas[index]
            Task {
                _ = await followingService.deleteCreatedPersona(persona.personaId)
            }
        }
    }
}

/// Row for a persona in My Personas list
struct MyPersonaRow: View {
    let persona: Persona
    let isCreated: Bool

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

                    if isCreated {
                        Image(systemName: "person.badge.plus")
                            .font(.caption)
                            .foregroundColor(.purple)
                    }
                }

                Text(persona.specialty)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let goal = persona.primaryGoal {
                    Text(goal)
                        .font(.caption)
                        .foregroundColor(.blue)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Goal progress
            if let progress = persona.goalProgress {
                CircularProgressView(progress: progress)
                    .frame(width: 36, height: 36)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Circular progress indicator
struct CircularProgressView: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 3)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))

            Text("\(Int(progress * 100))")
                .font(.caption2.bold())
        }
    }
}

// MARK: - Preview

#Preview {
    MyPersonasView()
}
