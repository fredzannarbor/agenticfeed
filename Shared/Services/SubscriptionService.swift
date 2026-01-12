import StoreKit
import SwiftUI
import Combine

/// Manages subscription status and purchases using StoreKit 2
@MainActor
final class SubscriptionService: ObservableObject {

    // MARK: - Singleton

    static let shared = SubscriptionService()

    // MARK: - Published Properties

    @Published private(set) var products: [Product] = []
    @Published private(set) var purchasedProducts: [Product] = []
    @Published private(set) var subscriptionGroupStatus: RenewalState?
    @Published private(set) var status: SubscriptionStatus = .free
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    // MARK: - Debug Override

    #if DEBUG
    @Published var debugForcePremium: Bool = false
    #endif

    /// Returns true if user has premium access
    var isPremium: Bool {
        #if DEBUG
        return status.tier == .premium || debugForcePremium
        #else
        return status.tier == .premium && status.isActive
        #endif
    }

    // MARK: - Product Identifiers

    private let productIDs: Set<String> = [
        SubscriptionProduct.monthly.rawValue,
        SubscriptionProduct.yearly.rawValue
    ]

    private var updateListenerTask: Task<Void, Error>?

    // MARK: - Initialization

    private init() {
        updateListenerTask = listenForTransactions()

        Task {
            await loadProducts()
            await updateCustomerStatus()
        }
    }

    deinit {
        updateListenerTask?.cancel()
    }

    // MARK: - Product Loading

    func loadProducts() async {
        isLoading = true
        errorMessage = nil

        do {
            let loadedProducts = try await Product.products(for: productIDs)
            products = loadedProducts.sorted { $0.price < $1.price }
            isLoading = false
        } catch {
            errorMessage = "Failed to load products: \(error.localizedDescription)"
            isLoading = false
            print("[SubscriptionService] Failed to load products: \(error)")
        }
    }

    // MARK: - Purchase

    func purchase(_ product: Product) async throws -> StoreKit.Transaction? {
        isLoading = true
        errorMessage = nil

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await updateCustomerStatus()
                await transaction.finish()
                isLoading = false
                return transaction

            case .userCancelled:
                isLoading = false
                return nil

            case .pending:
                isLoading = false
                errorMessage = "Purchase is pending approval"
                return nil

            @unknown default:
                isLoading = false
                errorMessage = "Unknown purchase result"
                return nil
            }
        } catch {
            isLoading = false
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            throw error
        }
    }

    // MARK: - Verification

    func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw SubscriptionError.failedVerification
        case .verified(let safe):
            return safe
        }
    }

    // MARK: - Status Updates

    func updateCustomerStatus() async {
        var purchased: [Product] = []
        var expirationDate: Date?

        for await result in StoreKit.Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)

                if let product = products.first(where: { $0.id == transaction.productID }) {
                    purchased.append(product)

                    // Get expiration date
                    if let subscription = product.subscription {
                        let statuses = try await subscription.status
                        for statusInfo in statuses {
                            if statusInfo.state == .subscribed || statusInfo.state == .inGracePeriod {
                                switch statusInfo.renewalInfo {
                                case .verified(let info):
                                    expirationDate = info.renewalDate
                                case .unverified:
                                    break
                                }
                            }
                        }
                    }
                }
            } catch {
                print("[SubscriptionService] Failed to verify transaction: \(error)")
            }
        }

        purchasedProducts = purchased

        if let firstProduct = purchased.first {
            status = SubscriptionStatus(
                tier: .premium,
                productId: firstProduct.id,
                expiresAt: expirationDate
            )
        } else {
            status = .free
        }

        await updateSubscriptionGroupStatus()
    }

    private func updateSubscriptionGroupStatus() async {
        var renewalState: RenewalState?

        for await result in StoreKit.Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)

                if productIDs.contains(transaction.productID) {
                    if let product = products.first(where: { $0.id == transaction.productID }) {
                        let statuses = try await product.subscription?.status ?? []

                        for statusInfo in statuses {
                            if statusInfo.state == .subscribed || statusInfo.state == .inGracePeriod {
                                renewalState = statusInfo.renewalInfo
                                break
                            }
                        }
                    }
                }
            } catch {
                print("[SubscriptionService] Failed to get status: \(error)")
            }
        }

        subscriptionGroupStatus = renewalState
    }

    // MARK: - Transaction Listener

    private func listenForTransactions() -> Task<Void, Error> {
        return Task.detached { [weak self] in
            guard let self = self else { return }

            for await result in StoreKit.Transaction.updates {
                let transaction: StoreKit.Transaction
                switch result {
                case .verified(let verified):
                    transaction = verified
                case .unverified:
                    print("[SubscriptionService] Unverified transaction update")
                    continue
                }

                await self.updateCustomerStatus()
                await transaction.finish()
            }
        }
    }

    // MARK: - Restore

    func restorePurchases() async {
        isLoading = true
        errorMessage = nil

        do {
            try await AppStore.sync()
            await updateCustomerStatus()
            isLoading = false
        } catch {
            errorMessage = "Failed to restore purchases: \(error.localizedDescription)"
            isLoading = false
        }
    }

    // MARK: - Helpers

    func getMonthlyProduct() -> Product? {
        products.first { $0.id == SubscriptionProduct.monthly.rawValue }
    }

    func getYearlyProduct() -> Product? {
        products.first { $0.id == SubscriptionProduct.yearly.rawValue }
    }

    func willAutoRenew() -> Bool {
        guard let renewalInfo = subscriptionGroupStatus else { return false }

        switch renewalInfo {
        case .verified(let info):
            return info.willAutoRenew
        case .unverified:
            return false
        }
    }

    #if DEBUG
    func toggleDebugPremium() {
        debugForcePremium.toggle()
        print("[SubscriptionService] Debug Premium: \(debugForcePremium ? "ENABLED" : "disabled")")
    }
    #endif
}

// MARK: - Errors

enum SubscriptionError: Error, LocalizedError {
    case failedVerification
    case productNotFound
    case purchaseFailed

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return "Transaction verification failed"
        case .productNotFound:
            return "Subscription product not found"
        case .purchaseFailed:
            return "Purchase failed"
        }
    }
}

// MARK: - Type Alias

typealias RenewalState = VerificationResult<Product.SubscriptionInfo.RenewalInfo>
