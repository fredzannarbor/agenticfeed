import SwiftUI

/// View displaying generation history and statistics
struct GenerationHistoryView: View {
    @ObservedObject private var history = GenerationHistory.shared
    @State private var showingClearConfirmation = false

    var body: some View {
        List {
            // Statistics section
            Section {
                StatRow(label: "Total Generations", value: "\(history.totalGenerations)")
                StatRow(label: "Total Posts Generated", value: "\(history.totalPostsGenerated)")

                if history.totalTokensUsed > 0 {
                    StatRow(label: "Total Tokens Used", value: formatNumber(history.totalTokensUsed))
                }

                StatRow(label: "Success Rate", value: String(format: "%.1f%%", history.successRate))

                if let avgDuration = history.averageDuration {
                    StatRow(label: "Avg Duration", value: String(format: "%.1fs", avgDuration))
                }
            } header: {
                Text("Statistics")
            }

            // Provider breakdown
            if !history.providerBreakdown.isEmpty {
                Section {
                    ForEach(history.providerBreakdown, id: \.provider) { item in
                        HStack {
                            Text(item.provider)
                            Spacer()
                            Text("\(item.count) generations")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("By Provider")
                }
            }

            // Recent generations
            Section {
                if history.records.isEmpty {
                    Text("No generations yet")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(history.records.prefix(50)) { record in
                        GenerationRecordRow(record: record)
                    }
                }
            } header: {
                Text("Recent Generations")
            }

            // Clear history
            if !history.records.isEmpty {
                Section {
                    Button(role: .destructive) {
                        showingClearConfirmation = true
                    } label: {
                        Label("Clear History", systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle("Generation History")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .confirmationDialog(
            "Clear Generation History?",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear All", role: .destructive) {
                history.clearHistory()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete all generation history. This cannot be undone.")
        }
    }

    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

/// A single statistic row
struct StatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .monospacedDigit()
        }
    }
}

/// A single generation record row
struct GenerationRecordRow: View {
    let record: GenerationRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                // Status icon
                Image(systemName: record.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(record.success ? .green : .red)

                // Posts count
                Text("\(record.postsGenerated)/\(record.postsRequested) posts")
                    .fontWeight(.medium)

                Spacer()

                // Timestamp
                Text(record.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                // Provider
                Label(record.provider, systemImage: "cpu")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // Target (if set)
                if let target = record.target {
                    Label(target, systemImage: "target")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Duration (if available)
                if let duration = record.durationSeconds {
                    Label(String(format: "%.1fs", duration), systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Tokens (if available)
                if let tokens = record.tokensUsed {
                    Label("\(tokens)", systemImage: "number")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Error message (if failed)
            if let error = record.errorMessage, !record.success {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        GenerationHistoryView()
    }
}
