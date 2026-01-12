import SwiftUI

/// Detailed profile view for a persona (their "home page")
struct PersonaProfileView: View {
    let persona: Persona

    @ObservedObject private var poolService = PersonaPoolService.shared
    @ObservedObject private var followingService = FollowingService.shared

    @StateObject private var feedStore = FeedStore()

    var suggestedPairings: [Persona] {
        poolService.suggestedPairings(for: persona, limit: 5)
    }

    var recentPosts: [Post] {
        feedStore.posts.filter { $0.personaId == persona.personaId }
            .sorted { $0.timestamp > $1.timestamp }
            .prefix(10)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                headerSection

                // Goals section
                if persona.primaryGoal != nil || persona.secondaryGoal != nil {
                    goalsSection
                }

                // Bio section
                if let bio = persona.bio, !bio.isEmpty {
                    bioSection(bio)
                }

                // Tags section
                tagsSection

                // Works well with
                if !suggestedPairings.isEmpty {
                    worksWellWithSection
                }

                // Recent posts
                if !recentPosts.isEmpty {
                    recentPostsSection
                }
            }
            .padding()
        }
        .navigationTitle(persona.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            await feedStore.load()
        }
    }

    private var headerSection: some View {
        VStack(spacing: 16) {
            // Glyph
            Text(persona.glyph)
                .font(.system(size: 72))
                .frame(width: 100, height: 100)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(20)

            // Name and handle
            VStack(spacing: 4) {
                Text(persona.name)
                    .font(.title)
                    .fontWeight(.bold)

                if let handle = persona.handle {
                    Text("@\(handle)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Follow button
            FollowButton(personaId: persona.personaId, size: .large)
                .padding(.horizontal, 40)

            // Stats
            if let followers = persona.followersCount {
                HStack(spacing: 24) {
                    StatBadge(value: "\(followers)", label: "Followers")

                    if let progress = persona.goalProgress {
                        StatBadge(value: "\(Int(progress * 100))%", label: "Goal Progress")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Goals")
                .font(.headline)

            if let primary = persona.primaryGoal {
                GoalRow(type: "Primary", goal: primary, color: .blue)
            }

            if let secondary = persona.secondaryGoal {
                GoalRow(type: "Secondary", goal: secondary, color: .purple)
            }

            if let progress = persona.goalProgress {
                ProgressView(value: progress) {
                    Text("Progress: \(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tint(.green)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
    }

    private func bioSection(_ bio: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("About")
                .font(.headline)

            Text(bio)
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Specialty & Interests")
                .font(.headline)

            FlowLayout(spacing: 8) {
                // Specialty tag
                TagBadge(text: persona.specialty, color: .blue)

                // Imprint tag
                if let imprint = persona.imprint {
                    TagBadge(text: imprint, color: .purple)
                }

                // Neurochemical benefit
                if let benefit = persona.neurochemicalBenefit {
                    TagBadge(text: benefit, color: .green)
                }

                // Interests
                if let interests = persona.interests {
                    ForEach(interests.prefix(5), id: \.self) { interest in
                        TagBadge(text: interest, color: .orange)
                    }
                }
            }
        }
    }

    private var worksWellWithSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Works Well With")
                .font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(suggestedPairings) { pairing in
                        NavigationLink {
                            PersonaProfileView(persona: pairing)
                        } label: {
                            PairingCard(persona: pairing)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var recentPostsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Posts")
                .font(.headline)

            ForEach(recentPosts) { post in
                PostPreviewCard(post: post)
            }
        }
    }
}

/// Stat badge for profile
struct StatBadge: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Goal row
struct GoalRow: View {
    let type: String
    let goal: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "target")
                .foregroundColor(color)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(type)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(goal)
                    .font(.subheadline)
            }
        }
    }
}

/// Tag badge
struct TagBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .cornerRadius(12)
    }
}

/// Suggested pairing card
struct PairingCard: View {
    let persona: Persona

    @ObservedObject private var followingService = FollowingService.shared

    var body: some View {
        VStack(spacing: 8) {
            Text(persona.glyph)
                .font(.title)
                .frame(width: 60, height: 60)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(12)

            Text(persona.name)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(1)

            if followingService.isFollowing(persona.personaId) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(.green)
            } else {
                FollowButton(personaId: persona.personaId, size: .compact)
            }
        }
        .frame(width: 90)
    }
}

/// Post preview card
struct PostPreviewCard: View {
    let post: Post

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(post.content)
                .font(.subheadline)
                .lineLimit(3)

            HStack {
                Text(post.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                // Score badges
                HStack(spacing: 8) {
                    ScoreBadge(icon: "book", value: post.learningScore, color: .blue)
                    ScoreBadge(icon: "heart", value: post.engagementScore, color: .orange)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
    }
}

/// Small score badge
struct ScoreBadge: View {
    let icon: String
    let value: Double
    let color: Color

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: icon)
                .font(.caption2)
            Text("\(Int(value * 100))")
                .font(.caption2)
        }
        .foregroundColor(color)
    }
}

// Note: FlowLayout is defined in PostView.swift

// MARK: - Preview

#Preview {
    NavigationStack {
        PersonaProfileView(persona: Persona(id: "1", name: "Dr. Ada Lovelace", glyph: "🔬", specialty: "Computer Science"))
    }
}
