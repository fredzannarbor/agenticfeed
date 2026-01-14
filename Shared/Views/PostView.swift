import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// A single post card in the feed
struct PostView: View {
    let post: Post
    let persona: Persona?
    let isUnread: Bool
    var zoomLevel: Double = 100

    @Environment(\.colorScheme) private var colorScheme
    @State private var showingShareSheet = false

    private var scaleFactor: Double { zoomLevel / 100 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12 * scaleFactor) {
            // Header: Persona info + NEW badge
            HStack(alignment: .center) {
                // Clickable persona info
                if let persona = persona {
                    NavigationLink {
                        PersonaProfileView(persona: persona)
                    } label: {
                        HStack {
                            Text(persona.glyph)
                                .font(.system(size: 22 * scaleFactor))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(post.personaName)
                                    .font(.system(size: 17 * scaleFactor, weight: .semibold))
                                    .foregroundStyle(.primary)

                                Text(persona.specialty)
                                    .font(.system(size: 12 * scaleFactor))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    // Fallback when persona is nil
                    Text("📝")
                        .font(.system(size: 22 * scaleFactor))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(post.personaName)
                            .font(.system(size: 17 * scaleFactor, weight: .semibold))

                        Text("")
                            .font(.system(size: 12 * scaleFactor))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if isUnread {
                    Label("NEW", systemImage: "sparkle")
                        .font(.system(size: 12 * scaleFactor, weight: .medium))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8 * scaleFactor)
                        .padding(.vertical, 4 * scaleFactor)
                        .background(.green.opacity(0.15))
                        .clipShape(Capsule())
                }
            }

            // Content
            Text(post.content)
                .font(.system(size: 15 * scaleFactor))
                .lineSpacing(4 * scaleFactor)
                .fixedSize(horizontal: false, vertical: true)

            // Hashtags
            if !post.hashtags.isEmpty {
                FlowLayout(spacing: 6 * scaleFactor) {
                    ForEach(post.hashtags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: 12 * scaleFactor))
                            .foregroundStyle(.blue)
                    }
                }
            }

            // Profile bars + benefit + actions
            HStack(spacing: 8 * scaleFactor) {
                ProfileBarsView(post: post, zoomLevel: zoomLevel)

                Text(post.benefitStatement)
                    .font(.system(size: 12 * scaleFactor))
                    .foregroundStyle(.secondary)

                Spacer()

                // Social share menu
                Menu {
                    Button {
                        shareToTwitter()
                    } label: {
                        Label("X / Twitter", systemImage: "bird")
                    }

                    Button {
                        shareToThreads()
                    } label: {
                        Label("Threads", systemImage: "at.circle")
                    }

                    Button {
                        shareToLinkedIn()
                    } label: {
                        Label("LinkedIn", systemImage: "link")
                    }

                    Button {
                        shareToSubstackNotes()
                    } label: {
                        Label("Substack Notes", systemImage: "note.text")
                    }

                    Divider()

                    Button {
                        shareToBluesky()
                    } label: {
                        Label("Bluesky", systemImage: "cloud")
                    }

                    Button {
                        shareToMastodon()
                    } label: {
                        Label("Mastodon", systemImage: "person.3")
                    }

                    Button {
                        shareToReddit()
                    } label: {
                        Label("Reddit", systemImage: "bubble.left.and.bubble.right")
                    }

                    Divider()

                    ShareLink(item: shareText) {
                        Label("More...", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12 * scaleFactor))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                // Copy button
                Button {
                    copyPost()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12 * scaleFactor))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16 * scaleFactor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var cardBackground: some ShapeStyle {
        colorScheme == .dark
            ? Color(white: 0.15)
            : Color(white: 0.97)
    }

    private var shareText: String {
        """
        \(persona?.glyph ?? "📝") \(post.personaName)

        \(post.content)

        \(post.hashtags.map { "#\($0)" }.joined(separator: " "))

        —
        via Agentic Social Feed: github.com/fredzannarbor/agentic-social-feed
        """
    }

    private func copyPost() {
        #if os(iOS)
        UIPasteboard.general.string = shareText
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(shareText, forType: .string)
        #endif
    }

    // MARK: - Social Sharing

    private var shortShareText: String {
        let hashtags = post.hashtags.prefix(3).map { "#\($0)" }.joined(separator: " ")
        return """
        \(persona?.glyph ?? "📝") \(post.personaName): \(post.content)

        \(hashtags)

        via github.com/fredzannarbor/agentic-social-feed
        """
    }

    private var encodedShareText: String {
        shortShareText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
    }

    private func shareToTwitter() {
        let url = URL(string: "https://twitter.com/intent/tweet?text=\(encodedShareText)")!
        openURL(url)
    }

    private func shareToBluesky() {
        let url = URL(string: "https://bsky.app/intent/compose?text=\(encodedShareText)")!
        openURL(url)
    }

    private func shareToThreads() {
        let url = URL(string: "https://www.threads.net/intent/post?text=\(encodedShareText)")!
        openURL(url)
    }

    private func shareToLinkedIn() {
        // LinkedIn requires URL sharing, so we encode the text in a creative way
        let title = "\(persona?.glyph ?? "📝") \(post.personaName)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let summary = post.content.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let repoURL = "https://github.com/fredzannarbor/agentic-social-feed"
        let url = URL(string: "https://www.linkedin.com/shareArticle?mini=true&url=\(repoURL)&title=\(title)&summary=\(summary)")!
        openURL(url)
    }

    private func shareToMastodon() {
        // Uses mastodon.social as default; users on other instances can copy/paste
        let url = URL(string: "https://mastodon.social/share?text=\(encodedShareText)")!
        openURL(url)
    }

    private func shareToReddit() {
        let title = "\(persona?.glyph ?? "") \(post.personaName): \(post.content.prefix(100))...".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let url = URL(string: "https://www.reddit.com/submit?title=\(title)&selftext=true")!
        openURL(url)
    }

    private func shareToSubstackNotes() {
        // Substack Notes doesn't have a direct intent URL, open the notes page
        // User can paste from clipboard after copying
        #if os(iOS)
        UIPasteboard.general.string = shortShareText
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(shortShareText, forType: .string)
        #endif
        let url = URL(string: "https://substack.com/notes")!
        openURL(url)
    }

    private func openURL(_ url: URL) {
        #if os(iOS)
        UIApplication.shared.open(url)
        #elseif os(macOS)
        NSWorkspace.shared.open(url)
        #endif
    }
}

/// Visual bar representation of LEBM scores
struct ProfileBarsView: View {
    let post: Post
    var zoomLevel: Double = 100

    private var scaleFactor: Double { zoomLevel / 100 }

    var body: some View {
        HStack(spacing: 1) {
            ForEach(Array(bars.enumerated()), id: \.offset) { index, bar in
                Text(bar)
                    .font(.system(size: 16 * scaleFactor, weight: .medium, design: .monospaced))
                    .foregroundStyle(isMax(index) ? .green : .primary)
            }
        }
    }

    private var scores: [Double] {
        [post.learningScore, post.engagementScore, post.breakthroughPotential, post.moodElevationScore]
    }

    private var bars: [String] {
        scores.map { scoreToBar($0) }
    }

    private var maxScore: Double {
        scores.max() ?? 0
    }

    private func isMax(_ index: Int) -> Bool {
        scores[index] == maxScore
    }

    private func scoreToBar(_ score: Double) -> String {
        switch score {
        case 0.93...: return "█"
        case 0.86..<0.93: return "▇"
        case 0.79..<0.86: return "▆"
        case 0.72..<0.79: return "▅"
        case 0.65..<0.72: return "▄"
        case 0.58..<0.65: return "▃"
        case 0.51..<0.58: return "▂"
        default: return "▁"
        }
    }
}

/// Simple flow layout for hashtags
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: proposal, subviews: subviews)

        for (index, subview) in subviews.enumerated() {
            let point = CGPoint(
                x: bounds.minX + result.positions[index].x,
                y: bounds.minY + result.positions[index].y
            )
            subview.place(at: point, proposal: .unspecified)
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }

            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}

// MARK: - Preview

#Preview {
    PostView(
        post: Post(
            postId: "1",
            personaId: "lovelace",
            personaName: "Lovelace",
            postType: "insight",
            content: "Diffusion models don't create images. They un-destroy them. Start with pure noise, ask 'what could have made this noise?', reverse the corruption step by step. Creation through un-destruction. Poetry, honestly.",
            timestamp: Date(),
            engagementHooks: [],
            breakthroughTriggers: [],
            predictionViolations: [],
            patternBridges: [],
            moodElevators: [],
            bookReferences: [],
            hashtags: ["GenerativeAI", "DiffusionModels", "AIArt"],
            learningScore: 0.85,
            engagementScore: 0.82,
            breakthroughPotential: 0.95,
            moodElevationScore: 0.70
        ),
        persona: Persona(
            id: "lovelace",
            name: "Lovelace",
            glyph: "🎨",
            specialty: "Generative AI & Computational Creativity"
        ),
        isUnread: true
    )
    .padding()
}
