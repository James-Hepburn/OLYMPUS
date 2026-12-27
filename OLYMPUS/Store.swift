import Combine
import StoreKit

// MARK: - Store

/// Buys the things in `Shop` through the App Store.
final class Store: ObservableObject {
    static let shared = Store (player: .shared)

    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var isBusy = false
    /// Something to tell the player, such as a payment that didn't go through.
    @Published var message: String?

    private let player: Player
    private var updates: Task<Void, Never>?

    init (player: Player) { self.player = player }

    /// Cleaning up on the main actor, the compiler's default here, can crash on iOS 26.3.
    nonisolated deinit { updates?.cancel () }

    /// The shop stays hidden until the App Store can sell, so nobody meets one that doesn't work.
    var isOpen: Bool { !products.isEmpty }

    func start () {
        guard updates == nil else { return }
        // Purchases approved later, made on another device, refunded, or cut short by a crash.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified (let transaction) = result { await self?.accept (transaction) }
                await self?.refreshOwned ()
            }
        }
        Task { await refreshOwned () }
        Task { await loadProducts () }
    }

    /// Keeps asking for a while, because the first answer can come back empty.
    private func loadProducts () async {
        for delay in [0, 1, 2, 4, 8, 15] {
            try? await Task.sleep (for: .seconds (delay))
            guard products.count < Shop.all.count else { return }
            if let found = try? await Product.products (for: Shop.all), !found.isEmpty {
                products = Dictionary (found.map { ($0.id, $0) }) { first, _ in first }
            }
        }
    }

    /// Asks again if an earlier try failed, for example after a launch without a connection.
    func retry () { if products.isEmpty { Task { await loadProducts () } } }

    private func accept (_ transaction: Transaction) async {
        if transaction.productID == Shop.boosters && transaction.revocationDate == nil {
            // Each order counts once, however often the App Store repeats it.
            player.addBoosters (order: String (transaction.id))
        }
        await transaction.finish ()
    }

    private func refreshOwned () async {
        var current: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified (let transaction) = result, transaction.revocationDate == nil { current.insert (transaction.productID) }
        }
        player.setPurchases (current)
    }

    func buy (_ product: Product) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            switch try await product.purchase () {
            case .success (.verified (let transaction)):
                await accept (transaction)
                await refreshOwned ()
                Feedback.shared.play (.win)
            case .success (.unverified):
                message = "The App Store could not confirm this purchase."
            case .pending:
                message = "Your purchase needs approval. It arrives as soon as it is approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase didn't go through. Please try again."
        }
    }

    func restore () async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await AppStore.sync ()
        } catch StoreKitError.userCancelled {
            return
        } catch {
            message = "The App Store can't be reached. Please try again later."
            return
        }
        await refreshOwned ()
        message = player.purchases.isEmpty ? "There are no purchases to restore on this Apple Account." : "Your purchases are restored."
    }
}
