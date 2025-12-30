import SwiftUI

/// Settings view for configuring AI model providers
struct ModelSettingsView: View {
    @Binding var modelPreferences: ModelPreferences
    @StateObject private var orchestrator = ModelOrchestrator()
    @State private var showingOllamaSetup = false

    var body: some View {
        Form {
            // Provider Selection
            Section {
                ForEach(ModelProvider.allCases) { provider in
                    ProviderRow(
                        provider: provider,
                        isEnabled: modelPreferences.enabledProviders.contains(provider),
                        isAvailable: orchestrator.providerStatus[provider] ?? false,
                        ollamaModels: orchestrator.ollamaService.availableModels,
                        selectedModel: modelPreferences.providerConfigs[provider]?.modelName,
                        onToggle: { enabled in
                            toggleProvider(provider, enabled: enabled)
                        },
                        onModelSelect: { modelName in
                            updateModelName(for: provider, modelName: modelName)
                        }
                    )
                }
            } header: {
                HStack {
                    Text("Model Providers")
                    Spacer()
                    if orchestrator.isCheckingStatus {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Button("Refresh") {
                            Task {
                                await orchestrator.checkAllProviders()
                            }
                        }
                        .font(.caption)
                    }
                }
            } footer: {
                Text("Select which AI providers to use for post generation. Claude Max requires Claude Code CLI installed.")
            }

            // Default Provider
            Section("Default Provider") {
                Picker("Default", selection: $modelPreferences.defaultProvider) {
                    ForEach(modelPreferences.enabledProviders, id: \.self) { provider in
                        Label(provider.displayName, systemImage: provider.icon)
                            .tag(provider)
                    }
                }
                .pickerStyle(.menu)

                Text("Used when no persona or post type override is set")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Ollama Configuration (if enabled)
            if modelPreferences.enabledProviders.contains(.ollama) {
                Section("Ollama Settings") {
                    if let config = modelPreferences.providerConfigs[.ollama] {
                        HStack {
                            Text("Model")
                            Spacer()
                            if orchestrator.ollamaService.availableModels.isEmpty {
                                Text("No models installed")
                                    .foregroundStyle(.secondary)
                            } else {
                                Picker("", selection: Binding(
                                    get: { config.modelName ?? "llama3.2" },
                                    set: { updateModelName(for: .ollama, modelName: $0) }
                                )) {
                                    ForEach(orchestrator.ollamaService.availableModels) { model in
                                        Text("\(model.displayName) (\(model.sizeString))")
                                            .tag(model.name)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }

                        HStack {
                            Text("Temperature")
                            Spacer()
                            Text(String(format: "%.1f", config.temperature))
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { config.temperature },
                                set: { updateTemperature(for: .ollama, temp: $0) }
                            ),
                            in: 0...1,
                            step: 0.1
                        )

                        Button("Ollama Setup Guide") {
                            showingOllamaSetup = true
                        }
                    }
                }
            }

            // Apple Foundation Model Info (if enabled)
            if modelPreferences.enabledProviders.contains(.appleFoundation) {
                Section("Apple Intelligence") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(orchestrator.appleFoundationService.statusMessage)
                            .foregroundStyle(.secondary)
                    }

                    Text(orchestrator.appleFoundationService.detailedDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Model Providers")
        #if os(macOS)
        .frame(minWidth: 450, minHeight: 400)
        #endif
        .task {
            await orchestrator.checkAllProviders()
        }
        .sheet(isPresented: $showingOllamaSetup) {
            OllamaSetupView()
        }
    }

    // MARK: - Helper Methods

    private func binding(for provider: ModelProvider) -> Binding<ModelConfiguration> {
        Binding(
            get: {
                modelPreferences.providerConfigs[provider] ?? .defaultConfig(for: provider)
            },
            set: { newConfig in
                modelPreferences.providerConfigs[provider] = newConfig
            }
        )
    }

    private func toggleProvider(_ provider: ModelProvider, enabled: Bool) {
        if enabled {
            if !modelPreferences.enabledProviders.contains(provider) {
                modelPreferences.enabledProviders.append(provider)
            }
        } else {
            modelPreferences.enabledProviders.removeAll { $0 == provider }
            // If we disabled the default provider, switch to another
            if modelPreferences.defaultProvider == provider {
                modelPreferences.defaultProvider = modelPreferences.enabledProviders.first ?? .claudeMax
            }
        }
    }

    private func updateModelName(for provider: ModelProvider, modelName: String) {
        var config = modelPreferences.providerConfigs[provider] ?? .defaultConfig(for: provider)
        config.modelName = modelName
        modelPreferences.providerConfigs[provider] = config
    }

    private func updateTemperature(for provider: ModelProvider, temp: Double) {
        var config = modelPreferences.providerConfigs[provider] ?? .defaultConfig(for: provider)
        config.temperature = temp
        modelPreferences.providerConfigs[provider] = config
    }
}

// MARK: - Provider Row

struct ProviderRow: View {
    let provider: ModelProvider
    let isEnabled: Bool
    let isAvailable: Bool
    let ollamaModels: [OllamaModel]
    let selectedModel: String?
    let onToggle: (Bool) -> Void
    let onModelSelect: (String) -> Void

    var body: some View {
        HStack {
            Toggle(isOn: Binding(
                get: { isEnabled },
                set: { onToggle($0) }
            )) {
                HStack {
                    Image(systemName: provider.icon)
                        .foregroundStyle(isAvailable ? .green : .secondary)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(provider.displayName)
                            .font(.headline)

                        Text(provider.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            // Status indicator
            Circle()
                .fill(isAvailable ? Color.green : Color.red)
                .frame(width: 8, height: 8)
        }
    }
}

// MARK: - Ollama Setup View

struct OllamaSetupView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Setting Up Ollama")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Ollama lets you run AI models locally on your Mac with no API costs.")
                        .foregroundStyle(.secondary)

                    Divider()

                    SetupStep(number: 1, title: "Install Ollama") {
                        Text("Download and install Ollama from:")
                        Link("ollama.ai", destination: URL(string: "https://ollama.ai")!)
                            .font(.headline)
                    }

                    SetupStep(number: 2, title: "Start Ollama") {
                        Text("Open the Ollama app. It runs in the background.")
                    }

                    SetupStep(number: 3, title: "Download a Model") {
                        Text("Open Terminal and run:")
                        CodeBlock("ollama pull llama3.2")
                        Text("Popular models: llama3.2, mistral, codellama")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    SetupStep(number: 4, title: "Return Here") {
                        Text("Click Refresh in Model Settings to detect your models.")
                    }

                    Divider()

                    Text("Recommended Models")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 8) {
                        ModelRecommendation(name: "llama3.2", size: "2GB", description: "Fast, good for general use")
                        ModelRecommendation(name: "mistral", size: "4GB", description: "High quality, balanced")
                        ModelRecommendation(name: "llama3.2:70b", size: "40GB", description: "Best quality, needs lots of RAM")
                    }
                }
                .padding()
            }
            .navigationTitle("Ollama Setup")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(width: 500, height: 600)
        #endif
    }
}

struct SetupStep<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(.blue))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                content
            }
        }
    }
}

struct CodeBlock: View {
    let code: String

    init(_ code: String) {
        self.code = code
    }

    var body: some View {
        Text(code)
            .font(.system(.body, design: .monospaced))
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct ModelRecommendation: View {
    let name: String
    let size: String
    let description: String

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(name)
                    .font(.headline)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(size)
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ModelSettingsView(modelPreferences: .constant(.default))
    }
}
