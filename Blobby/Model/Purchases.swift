import StoreKit
import SwiftUI

/// Free Blobby keeps a few habits; one non-consumable purchase unlocks unlimited habits forever.
/// Apple handles payment, refunds and receipts; nothing leaves the phone.
@MainActor
final class Purchases: ObservableObject {
    static let productID = "com.futureautomate.blobby.unlimited"
    static let freeHabitLimit = 3

    @Published private(set) var product: Product?
    @Published private(set) var isUnlocked: Bool
    @Published private(set) var busy = false
    @Published var message: String?

    private var updates: Task<Void, Never>?
    private var storefrontUpdates: Task<Void, Never>?
    private let cacheKey = "unlimitedUnlocked"
    private let devKey = "devUnlocked"

    /// The "pretend it's bought" switch exists only in sideload test builds (CI adds BLOBBY_DEV).
    /// TestFlight and App Store builds never have it, so nobody can unlock for free.
    #if BLOBBY_DEV
    static let devToolsAvailable = true
    #else
    static let devToolsAvailable = false
    #endif

    /// One wording for the free limit everywhere (paywall, Settings, backup restore).
    static func spotsUsed(_ count: Int) -> String {
        "\(min(count, freeHabitLimit)) of \(freeHabitLimit) free buddy spots used"
    }

    init() {
        // Cached so the app knows instantly at launch; refreshed from StoreKit right after.
        // Demo/CI runs are unlocked so screenshots can show more than the free limit.
        isUnlocked = UserDefaults.standard.bool(forKey: cacheKey)
            || (Self.devToolsAvailable && UserDefaults.standard.bool(forKey: devKey))
            || LaunchOptions.demo != nil
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refresh()
            }
        }
        // The price must match the country of the Apple ID (₹299 in India, $4.99 in the US).
        // Re-fetch when the App Store country changes so the button never shows a stale currency.
        storefrontUpdates = Task { [weak self] in
            for await _ in Storefront.updates { await self?.load(force: true) }
        }
        Task { await load() }
    }


    /// Can another habit be added without unlocking?
    func canAdd(currentCount: Int) -> Bool {
        isUnlocked || currentCount < Self.freeHabitLimit
    }

    /// Fetches the product (price in the current storefront's currency). The paywall calls this
    /// with `force` each time it opens, so the price shown is the one Apple will charge.
    func load(force: Bool = false) async {
        if product == nil || force,
           let fresh = try? await Product.products(for: [Self.productID]).first {
            product = fresh
        }
        await refresh()
    }

    /// Re-reads what this Apple ID owns.
    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil { owned = true }
        }
        let dev = Self.devToolsAvailable && UserDefaults.standard.bool(forKey: devKey)
        UserDefaults.standard.set(owned, forKey: cacheKey)
        isUnlocked = owned || dev || LaunchOptions.demo != nil
    }

    func buy() async {
        guard let product else {
            message = "The store isn't reachable right now. Check your connection and try again."
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result { await t.finish() }
                await refresh()
            case .pending:
                message = "Waiting for approval (e.g. Ask to Buy). Blobby unlocks as soon as it's approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase didn't go through. Nothing was charged."
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        message = isUnlocked ? "Welcome back! Blobby Unlimited is restored." : "No earlier purchase found for this Apple ID."
    }

    /// Hidden developer switch (testing before the product exists in App Store Connect).
    func setDevUnlocked(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: devKey)
        Task { await refresh() }
    }
    var devUnlocked: Bool { Self.devToolsAvailable && UserDefaults.standard.bool(forKey: devKey) }
}
