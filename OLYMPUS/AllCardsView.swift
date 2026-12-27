import SwiftUI

// MARK: - AllCardsView
/// The card library screen, accessible from the main menu.
/// Displays the full collection of 28 cards in a responsive grid and supports
/// filtering by card type (Gods, Heroes, Monsters, Spells).
///
/// Tapping any card presents a `CardDetailView` modal with an enlarged card
/// rendering and full stat breakdown.
struct AllCardsView: View {

    // MARK: State

    /// The currently active type filter. When `nil`, all cards are shown.
    @State private var selectedType: CardType? = nil

    /// The card the user has tapped, used to drive the detail sheet presentation.
    /// Setting this to a non-nil value automatically triggers the `.sheet` modifier.
    @State private var selectedCard: Card? = nil

    // MARK: Layout

    /// A single adaptive column definition that allows SwiftUI to fit as many
    /// 120 pt-wide cards per row as the screen width permits, spacing them 16 pt apart.
    /// This keeps the grid readable on both iPhone and iPad without any manual
    /// breakpoint logic.
    let columns = [
        GridItem (.adaptive (minimum: 120), spacing: 16)
    ]

    // MARK: Computed Properties

    /// Returns the subset of cards that match the active filter, or the full
    /// collection when no filter is selected. This is recomputed automatically
    /// whenever `selectedType` changes, keeping the grid in sync with the filter bar.
    var filteredCards: [Card] {
        guard let type = selectedType else { return Card.allCards }
        return Card.allCards.filter { $0.type == type }
    }

    // MARK: Body

    var body: some View {
        ZStack {
            // Full-bleed dark background consistent with the app's visual theme.
            Color.night.ignoresSafeArea ()

            VStack (spacing: 0) {

                // MARK: Filter Bar
                // A horizontal row of toggle buttons — one per card type plus "All".
                // Tapping an already-selected filter deselects it, restoring the full grid.
                // Each tap is wrapped in `withAnimation` so the grid transition is smooth.
                HStack (spacing: 10) {
                    FilterTab (label: "All", isSelected: selectedType == nil) {
                        withAnimation { selectedType = nil }
                    }
                    FilterTab (label: "Gods", color: "FFD700", isSelected: selectedType == .god) {
                        withAnimation { selectedType = selectedType == .god ? nil : .god }
                    }
                    FilterTab (label: "Heroes", color: "C0C0C0", isSelected: selectedType == .hero) {
                        withAnimation { selectedType = selectedType == .hero ? nil : .hero }
                    }
                    FilterTab (label: "Monsters", color: "CD7F32", isSelected: selectedType == .monster) {
                        withAnimation { selectedType = selectedType == .monster ? nil : .monster }
                    }
                    FilterTab (label: "Spells", color: "9B59B6", isSelected: selectedType == .spell) {
                        withAnimation { selectedType = selectedType == .spell ? nil : .spell }
                    }
                }
                .padding (.horizontal)
                .padding (.vertical, 12)

                // Subtle red-tinted divider that visually separates the filter bar
                // from the card grid below without breaking the dark aesthetic.
                Divider ().background (Color.red.opacity (0.4))

                // MARK: Card Grid
                // `LazyVGrid` with `LazyVGrid` ensures only visible cards are rendered,
                // keeping memory usage low even as the full card set grows over time.
                ScrollView {
                    LazyVGrid (columns: columns, spacing: 20) {
                        ForEach (filteredCards) { card in
                            CardView (card: card)
                                .onTapGesture {
                                    // Assigning to `selectedCard` triggers the `.sheet`
                                    // modifier below, opening the detail view for this card.
                                    selectedCard = card
                                }
                        }
                    }
                    .padding ()
                }
            }
        }
        .navigationTitle ("Card Collection")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        // Sheet is bound to `selectedCard` — SwiftUI presents it automatically when
        // the value becomes non-nil and dismisses it when the binding is cleared.
        .sheet (item: $selectedCard) { card in
            CardDetailView (card: card)
        }
    }
}

// MARK: - FilterTab
/// A compact toggle button used in the `AllCardsView` filter bar.
///
/// Each tab has a theme colour matching its card type. When selected, the tab
/// fills with that colour and inverts the label to black for contrast. When
/// deselected, it shows a low-opacity tinted background with a coloured border,
/// keeping all options visible at a glance.
struct FilterTab: View {
    let label: String

    /// Hex colour string for the tab's accent colour. Defaults to the app's
    /// primary red so the "All" tab requires no explicit colour argument.
    var color: String = "FF3B30"

    /// Whether this tab is the currently active filter.
    let isSelected: Bool

    /// Callback invoked when the user taps the tab.
    let action: () -> Void

    var body: some View {
        Button (action: action) {
            Text (label)
                .font (.system (size: 12, weight: .semibold))
                // Invert text colour on selection so it remains legible against
                // the filled background.
                .foregroundColor (isSelected ? .black : Color(hex: color))
                .padding (.horizontal, 10)
                .padding (.vertical, 6)
                // Solid fill when selected; subtle tinted fill when idle.
                .background (isSelected ? Color (hex: color) : Color (hex: color).opacity (0.15))
                .cornerRadius (8)
                .overlay (
                    // Always-visible border reinforces the type colour even when unselected.
                    RoundedRectangle (cornerRadius: 8)
                        .stroke (Color (hex: color), lineWidth: 1)
                )
        }
    }
}

// MARK: - CardDetailView
/// A full-screen modal that presents an enlarged view of a single card alongside
/// its complete stat block and flavour description.
///
/// Presented as a `.sheet` from `AllCardsView` when the user taps a card in the grid.
/// The card artwork is scaled to 2× its normal size so artwork and text are
/// comfortably readable without navigating away from the library.
struct CardDetailView: View {
    let card: Card

    /// Provides the programmatic dismiss action so the "Close" button can
    /// pop this sheet without needing a binding passed down from the parent.
    @Environment(\.dismiss) var dismiss

    // MARK: Computed Properties


    // MARK: Body

    var body: some View {
        ZStack {
            // Consistent dark background matching the rest of the app.
            Color.night.ignoresSafeArea ()

            VStack (spacing: 24) {

                // MARK: Enlarged Card Preview
                // Reuses the same `CardView` component from the game board, scaled up
                // to 2× so the artwork and inline stats are clearly visible.
                // Extra bottom padding compensates for the scale transform expanding
                // the card's visual footprint downward.
                CardView (card: card, width: 230)
                    .padding (.top, 36)

                Spacer ()

                Button ("Close") { dismiss () }
                    .buttonStyle (OlympusButtonStyle (compact: true))
                    .padding (.bottom, 30)
            }
        }
        .presentationDetents ([.height (520)])
        .preferredColorScheme (.dark)
    }
}

// MARK: - Preview
#Preview {
    NavigationStack {
        AllCardsView ()
    }
}
