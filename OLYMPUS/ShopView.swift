import StoreKit
import SwiftUI

// MARK: - ShopView

struct ShopView: View {
    @ObservedObject private var store = Store.shared
    @ObservedObject private var player = Player.shared

    private var offers: [Product] { Shop.offers (bought: player.purchases, level: player.profile.level).compactMap { store.products [$0] } }

    var body: some View {
        ScrollView {
            VStack (spacing: 14) {
                Text ("Faster XP and new looks. Every card and every league is earned by playing.")
                    .font (.subheadline).foregroundStyle (.white.opacity (0.75)).multilineTextAlignment (.center)
                ForEach (offers) { item ($0) }
                if offers.isEmpty { Text ("You own everything here. Thank you!").font (.headline).padding (.vertical, 30) }
                if player.hasBlessing {
                    Label ("The Blessing of Athena is active", systemImage: "checkmark.seal.fill").font (.subheadline.weight (.semibold)).foregroundStyle (Color.gold)
                }
                Button ("Restore Purchases") { Task { await store.restore () } }
                    .buttonStyle (OlympusButtonStyle (compact: true)).padding (.top, 6)
            }
            .padding ()
            .frame (maxWidth: 560)
            .frame (maxWidth: .infinity)
        }
        .foregroundStyle (.white)
        .background (Color.night)
        .disabled (store.isBusy)
        .overlay { if store.isBusy { ProgressView ().controlSize (.large).tint (.gold) } }
        .navigationTitle ("Shop")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .alert ("Shop", isPresented: Binding (get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button ("OK") {}
        } message: { Text (store.message ?? "") }
    }

    private func item (_ product: Product) -> some View {
        VStack (alignment: .leading, spacing: 12) {
            HStack (spacing: 12) {
                if let icon = [Shop.boosters: "bolt.circle.fill", Shop.blessing: "shield.lefthalf.filled", Shop.patron: "laurel.leading"] [product.id] {
                    Image (systemName: icon).font (.system (size: 34)).foregroundStyle (Color.gold).frame (width: 44)
                }
                VStack (alignment: .leading, spacing: 2) {
                    Text (product.displayName).font (.system (size: 18, weight: .bold, design: .serif))
                    Text (detail (product.id)).font (.footnote).foregroundStyle (.white.opacity (0.75)).fixedSize (horizontal: false, vertical: true)
                }
                Spacer (minLength: 0)
                Button (product.displayPrice) { Task { await store.buy (product) } }
                    .buttonStyle (OlympusButtonStyle (prominent: true, compact: true))
                    .fixedSize ()
                    .accessibilityLabel ("Buy \(product.displayName) for \(product.displayPrice)")
            }
            let looks = Look.all.filter { $0.product == product.id }
            if !looks.isEmpty { HStack (spacing: 14) { ForEach (looks) { LookView (look: $0).clipShape (RoundedRectangle (cornerRadius: 7)) } }.accessibilityHidden (true) }
        }
        .padding (14)
        .frame (maxWidth: .infinity, alignment: .leading)
        .background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
        .overlay { RoundedRectangle (cornerRadius: 12).strokeBorder (Color.gold.opacity (product.id == Shop.patron ? 0.7 : 0), lineWidth: 1.5) }
    }

    private func detail (_ id: String) -> String {
        switch id {
        case Shop.boosters: return "Each one doubles the XP of your next \(Profile.winsPerBooster) wins."
        case Shop.blessing: return "Twice the XP from every match, forever. Boosters you earn triple it."
        case Shop.patron:   return "The Blessing of Athena and all three look packs."
        default:            return "A card back, a board and a card frame."
        }
    }
}
