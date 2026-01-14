import SwiftUI

#if os(macOS)
import AppKit

/// View that guides users through installing the launch agent for Claude CLI integration
struct LaunchAgentSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    /// Install command - uses GitHub raw URL
    private let installCommand = """
    bash <(curl -sL https://raw.githubusercontent.com/fredzannarbor/agenticfeed/main/LaunchAgent/install-remote.sh)
    """

    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.blue)

                Text("Setup Claude Integration")
                    .font(.title)
                    .fontWeight(.bold)

                Text("One quick step to enable AI post generation")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top)

            // Explanation
            VStack(alignment: .leading, spacing: 12) {
                Label("Why is this needed?", systemImage: "questionmark.circle")
                    .font(.headline)

                Text("AgenticFeed generates posts using Claude Code, which runs outside the app. A small background helper watches for your requests and runs Claude on your behalf.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(Color.blue.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            // Instructions
            VStack(alignment: .leading, spacing: 16) {
                Label("Quick Setup", systemImage: "1.circle.fill")
                    .font(.headline)

                Text("Open Terminal and paste this command:")
                    .font(.callout)

                // Command box
                HStack {
                    Text(installCommand)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Spacer()

                    Button {
                        copyToClipboard()
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .foregroundStyle(copied ? .green : .blue)
                    }
                    .buttonStyle(.plain)
                }
                .padding()
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                )

                // Open Terminal button
                Button {
                    openTerminal()
                } label: {
                    Label("Open Terminal", systemImage: "terminal")
                }
                .buttonStyle(.bordered)
            }
            .padding()
            .background(Color.secondary.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Spacer()

            // Actions
            HStack {
                Button("Skip for Now") {
                    dismiss()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("I've Installed It") {
                    UserDefaults.standard.set(true, forKey: "launchAgentSetupComplete")
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 480, height: 520)
    }

    private func copyToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(installCommand, forType: .string)
        copied = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            copied = false
        }
    }

    private func openTerminal() {
        copyToClipboard()
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"))
    }
}

// MARK: - Setup Check

extension LaunchAgentSetupView {
    /// Check if the launch agent appears to be installed
    static var isLaunchAgentInstalled: Bool {
        let plistPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.nimblebooks.agenticfeed-watcher.plist")
        return FileManager.default.fileExists(atPath: plistPath.path)
    }

    /// Check if setup has been completed (user clicked "I've Installed It")
    static var hasCompletedSetup: Bool {
        UserDefaults.standard.bool(forKey: "launchAgentSetupComplete")
    }

    /// Whether to show the setup prompt
    static var shouldShowSetup: Bool {
        return !hasCompletedSetup && !isLaunchAgentInstalled
    }
}

#Preview {
    LaunchAgentSetupView()
}

#endif
