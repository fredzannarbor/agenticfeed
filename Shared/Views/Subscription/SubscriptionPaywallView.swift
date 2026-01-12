import SwiftUI
import StoreKit

/// Paywall view for upgrading to premium
struct SubscriptionPaywallView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject private var subscriptionService = SubscriptionService.shared

    @State private var selectedProduct: Product?
    @State private var isPurchasing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection

                    // Features comparison
                    featuresSection

                    // Product options
                    productsSection

                    // Purchase button
                    purchaseButton

                    // Legal links
                    legalSection
                }
                .padding()
            }
            .navigationTitle("Upgrade to Premium")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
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
        .task {
            await subscriptionService.loadProducts()
            // Select yearly by default (better value)
            selectedProduct = subscriptionService.getYearlyProduct() ?? subscriptionService.products.first
        }
    }

    private var headerSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.linearGradient(
                    colors: [.yellow, .orange],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            Text("Unlock Full Potential")
                .font(.title)
                .fontWeight(.bold)

            Text("Follow unlimited personas and create up to 5 custom personas with Premium.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What You Get")
                .font(.headline)

            FeatureComparisonRow(
                feature: "Follow Personas",
                freeValue: "5",
                premiumValue: "Unlimited"
            )

            FeatureComparisonRow(
                feature: "Create Personas",
                freeValue: "1",
                premiumValue: "5"
            )

            FeatureComparisonRow(
                feature: "All Discovery Features",
                freeValue: "check",
                premiumValue: "check"
            )

            FeatureComparisonRow(
                feature: "Priority Generation",
                freeValue: "xmark",
                premiumValue: "check"
            )
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
    }

    private var productsSection: some View {
        VStack(spacing: 12) {
            if subscriptionService.isLoading {
                ProgressView()
            } else if subscriptionService.products.isEmpty {
                Text("Unable to load subscription options")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(subscriptionService.products, id: \.id) { product in
                    ProductOptionCard(
                        product: product,
                        isSelected: selectedProduct?.id == product.id,
                        onSelect: { selectedProduct = product }
                    )
                }
            }
        }
    }

    private var purchaseButton: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await purchase()
                }
            } label: {
                HStack {
                    if isPurchasing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Subscribe Now")
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(selectedProduct != nil ? Color.accentColor : Color.secondary)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(selectedProduct == nil || isPurchasing)

            Button("Restore Purchases") {
                Task {
                    await subscriptionService.restorePurchases()
                }
            }
            .font(.subheadline)
            .foregroundColor(.accentColor)
        }
    }

    private var legalSection: some View {
        VStack(spacing: 8) {
            Text("Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless canceled at least 24 hours before the end of the current period.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                Link("Terms of Use", destination: URL(string: "https://nimblebooks.com/terms")!)
                Link("Privacy Policy", destination: URL(string: "https://nimblebooks.com/privacy")!)
            }
            .font(.caption)
        }
    }

    private func purchase() async {
        guard let product = selectedProduct else { return }

        isPurchasing = true

        do {
            _ = try await subscriptionService.purchase(product)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }

        isPurchasing = false
    }
}

/// Feature comparison row
struct FeatureComparisonRow: View {
    let feature: String
    let freeValue: String
    let premiumValue: String

    var body: some View {
        HStack {
            Text(feature)
                .font(.subheadline)

            Spacer()

            // Free column
            valueView(freeValue)
                .frame(width: 60)

            // Premium column
            valueView(premiumValue)
                .frame(width: 80)
        }
    }

    @ViewBuilder
    private func valueView(_ value: String) -> some View {
        switch value {
        case "check":
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        case "xmark":
            Image(systemName: "xmark.circle")
                .foregroundColor(.secondary)
        default:
            Text(value)
                .font(.subheadline.bold())
                .foregroundColor(value == "Unlimited" ? .green : .primary)
        }
    }
}

/// Product option card
struct ProductOptionCard: View {
    let product: Product
    let isSelected: Bool
    let onSelect: () -> Void

    var isYearly: Bool {
        product.id.contains("yearly")
    }

    var savingsText: String? {
        isYearly ? "Save 17%" : nil
    }

    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(isYearly ? "Yearly" : "Monthly")
                            .font(.headline)

                        if let savings = savingsText {
                            Text(savings)
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(4)
                        }
                    }

                    Text(product.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing) {
                    Text(product.displayPrice)
                        .font(.title3.bold())

                    Text(isYearly ? "per year" : "per month")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(isSelected ? .accentColor : .secondary)
            }
            .padding()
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
    SubscriptionPaywallView()
}
