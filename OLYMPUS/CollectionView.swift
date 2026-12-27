import SwiftUI

// MARK: - CollectionView

/// Every card in the game, and the player's decks.
struct CollectionView: View {
    private enum Tab: String, CaseIterable { case cards = "Cards", decks = "Decks" }

    @ObservedObject private var player = Player.shared
    @State private var tab = Tab.cards
    @State private var type: CardType?
    @State private var inspected: Card?
    @State private var editing: Deck?

    var body: some View {
        VStack (spacing: 0) {
            Picker ("Show", selection: $tab) { ForEach (Tab.allCases, id: \.self) { Text ($0.rawValue) } }
                .pickerStyle (.segmented)
                .padding (.horizontal).padding (.top, 8)
            switch tab {
            case .cards: cards
            case .decks: decks
            }
        }
        .frame (maxWidth: .infinity, maxHeight: .infinity)
        .background (Color.night)
        .navigationTitle ("Cards & Decks")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .sheet (item: $inspected) { CardDetailView (card: $0) }
        .navigationDestination (item: $editing) { DeckEditor (deck: $0) }
    }

    // MARK: Cards

    private var cards: some View {
        let owned = player.profile.ownedCards
        return VStack (spacing: 0) {
            TypeFilter (type: $type)
            ScrollView {
                Text ("\(owned.count) of \(Card.allCards.count) cards")
                    .font (.subheadline.weight (.semibold)).foregroundStyle (.white.opacity (0.7))
                    .padding (.top, 10)
                LazyVGrid (columns: [GridItem (.adaptive (minimum: 108), spacing: 8)], spacing: 14) {
                    ForEach (Card.allCards.filter { type == nil || $0.type == type }) { card in
                        let isOwned = owned.contains (card.name)
                        CardView (card: card, width: 108, isDimmed: !isOwned)
                            .saturation (isOwned ? 1 : 0.25)
                            .overlay (alignment: .top) { if !isOwned { LockBadge (text: card.source).padding (.top, 38) } }
                            .onTapGesture { inspected = card }
                            .accessibilityHint (isOwned ? "" : "Locked. \(card.source)")
                    }
                }
                .padding (12)
            }
        }
    }

    // MARK: Decks

    private var decks: some View {
        ScrollView {
            VStack (spacing: 12) {
                row (.starter)
                ForEach (player.decks) { row ($0) }
                if player.decks.count < Deck.slots {
                    Button ("New Deck") { editing = player.newDeck () }
                        .buttonStyle (OlympusButtonStyle (prominent: true))
                        .padding (.top, 8)
                }
                Text ("You use the chosen deck in every match, online too.")
                    .font (.footnote).foregroundStyle (.white.opacity (0.6))
            }
            .padding ()
            .frame (maxWidth: 560)
            .frame (maxWidth: .infinity)
        }
    }

    private func row (_ deck: Deck) -> some View {
        let problem = deck.problem (owned: player.profile.ownedCards)
        let isChosen = player.deck.id == deck.id
        return HStack (spacing: 4) {
            Button { player.choose (deck) } label: {
                HStack (spacing: 12) {
                    Image (systemName: isChosen ? "checkmark.circle.fill" : "circle")
                        .font (.title2).foregroundStyle (isChosen ? Color.gold : .white.opacity (0.35))
                    VStack (alignment: .leading, spacing: 2) {
                        Text (deck.name).font (.system (size: 18, weight: .bold, design: .serif)).lineLimit (1)
                        Text (problem ?? (isChosen ? "In use" : "Ready")).font (.footnote)
                            .foregroundStyle (problem == nil ? .white.opacity (0.6) : .orange)
                    }
                    Spacer ()
                }
                .frame (minHeight: 44)
                .contentShape (Rectangle ())
            }
            .buttonStyle (.plain)
            .disabled (problem != nil)
            .accessibilityAddTraits (isChosen ? .isSelected : [])
            if deck.id != Deck.starter.id {
                Button ("Edit") { editing = deck }
                    .buttonStyle (OlympusButtonStyle (compact: true))
                    .accessibilityLabel ("Edit \(deck.name)")
            }
        }
        .foregroundStyle (.white)
        .padding (12)
        .background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
        .overlay { RoundedRectangle (cornerRadius: 12).strokeBorder (Color.gold.opacity (isChosen ? 0.7 : 0), lineWidth: 1.5) }
    }
}

// MARK: - DeckEditor

/// Tap a card to put it in the deck or take it out. Changes save themselves.
struct DeckEditor: View {
    @ObservedObject private var player = Player.shared
    @Environment(\.dismiss) private var dismiss
    @State var deck: Deck
    @State private var type: CardType?
    @State private var inspected: Card?
    @State private var isConfirmingDelete = false
    @State private var isDeleted = false

    init (deck: Deck) { _deck = State (initialValue: deck) }

    private var owned: Set<String> { player.profile.ownedCards }
    private var problem: String? { deck.problem (owned: owned) }
    private var gods: Int { Deck.gods (in: deck.cards) }

    var body: some View {
        VStack (spacing: 0) {
            header
            TypeFilter (type: $type)
            ScrollView {
                LazyVGrid (columns: [GridItem (.adaptive (minimum: 108), spacing: 8)], spacing: 14) {
                    ForEach (Card.allCards.filter { owned.contains ($0.name) && (type == nil || $0.type == type) }
                        .sorted { ($0.manaCost, $0.name) < ($1.manaCost, $1.name) }) { tile ($0) }
                }
                .padding (12)
            }
        }
        .background (Color.night)
        .navigationTitle ("Edit Deck")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .toolbar {
            Menu {
                Button ("Take Out All Cards", systemImage: "tray") { deck.cards = [] }
                Button ("Delete Deck", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            } label: { Image (systemName: "ellipsis.circle") }
                .accessibilityLabel ("More")
        }
        .confirmationDialog ("Delete \(deck.name)?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button ("Delete", role: .destructive) { isDeleted = true; player.delete (deck); dismiss () }
        }
        .sheet (item: $inspected) { CardDetailView (card: $0) }
        .onChange (of: deck.cards) { store () }
        .onDisappear { store () }
    }

    private var header: some View {
        VStack (spacing: 10) {
            HStack (spacing: 10) {
                TextField ("Name", text: $deck.name)
                    .font (.system (size: 18, weight: .bold, design: .serif))
                    .submitLabel (.done)
                    .onSubmit (store)
                    .onChange (of: deck.name) { _, name in if name.count > 20 { deck.name = String (name.prefix (20)) } }
                    .padding (.horizontal, 12).frame (height: 44)
                    .background (.white.opacity (0.08), in: RoundedRectangle (cornerRadius: 8))
                Button ("Auto-fill") { withAnimation { deck.fill (from: owned) } }
                    .buttonStyle (OlympusButtonStyle (compact: true))
                    .disabled (deck.cards.count >= Deck.size)
            }
            HStack (alignment: .bottom, spacing: 16) {
                VStack (alignment: .leading, spacing: 3) {
                    Text ("\(deck.cards.count)/\(Deck.size) cards").font (.system (size: 17, weight: .heavy, design: .rounded))
                    Text ("\(gods)/\(Deck.maxGods) gods").font (.subheadline.weight (.semibold))
                        .foregroundStyle (gods > Deck.maxGods ? .orange : .white.opacity (0.7))
                    Text (problem ?? "Ready to play").font (.footnote.weight (.semibold)).foregroundStyle (problem == nil ? .green : .orange)
                }
                .fixedSize ()
                Spacer (minLength: 0)
                ManaCurve (cards: deck.cards.compactMap (Card.named))
            }
        }
        .foregroundStyle (.white)
        .padding (.horizontal).padding (.top, 8)
    }

    private func tile (_ card: Card) -> some View {
        let isIn = deck.cards.contains (card.name)
        return CardView (card: card, width: 108, isDimmed: !isIn)
            .opacity (isIn ? 1 : 0.6)
            .overlay (alignment: .topTrailing) {
                if isIn {
                    Image (systemName: "checkmark.circle.fill").font (.title2)
                        .symbolRenderingMode (.palette).foregroundStyle (Color.night, Color.gold)
                        .padding (4)
                }
            }
            .onTapGesture { toggle (card) }
            .onLongPressGesture (minimumDuration: 0.35) { inspected = card }
            .accessibilityValue (isIn ? "In the deck" : "Not in the deck")
            .accessibilityAction { toggle (card) }
            .accessibilityAction (named: "Read card") { inspected = card }
    }

    private func toggle (_ card: Card) {
        if let i = deck.cards.firstIndex (of: card.name) { deck.cards.remove (at: i) }
        else if deck.cards.count >= Deck.size || (card.type == .god && gods >= Deck.maxGods) { Feedback.shared.play (.error); return }
        else { deck.cards.append (card.name) }
        Feedback.shared.play (.tap)
    }

    private func store () {
        guard !isDeleted else { return }
        var saved = deck
        saved.name = deck.name.trimmingCharacters (in: .whitespaces)
        // An empty name marks a deleted deck.
        if saved.name.isEmpty { saved.name = "Deck \(deck.id)" }
        let old = player.decks.first { $0.id == deck.id }
        if old?.name != saved.name || old?.cards != saved.cards { player.save (saved) }
    }
}

/// How many cards the deck has at each cost.
private struct ManaCurve: View {
    let cards: [Card]

    var body: some View {
        let counts = (1...8).map { cost in cards.filter { cost == 8 ? $0.manaCost >= 8 : max ($0.manaCost, 1) == cost }.count }
        HStack (alignment: .bottom, spacing: 4) {
            ForEach (counts.indices, id: \.self) { i in
                VStack (spacing: 2) {
                    Text (counts [i] > 0 ? "\(counts [i])" : " ").font (.system (size: 10, weight: .bold))
                    RoundedRectangle (cornerRadius: 2).fill (Color.mana)
                        .frame (width: 16, height: max (2, 32 * CGFloat (counts [i]) / CGFloat (max (counts.max () ?? 1, 1))))
                    Text (i == 7 ? "8+" : "\(i + 1)").font (.system (size: 10, weight: .semibold)).foregroundStyle (.white.opacity (0.6))
                }
            }
        }
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("Cards by cost: " + counts.enumerated ().map { "\($0.offset + 1) mana, \($0.element)" }.joined (separator: ". "))
    }
}

// MARK: - Shared parts

private struct TypeFilter: View {
    @Binding var type: CardType?

    var body: some View {
        ScrollView (.horizontal, showsIndicators: false) {
            HStack (spacing: 8) {
                tab ("All", nil, .white)
                tab ("Gods", .god, Color (hex: "FFD700"))
                tab ("Heroes", .hero, Color (hex: "C0C0C0"))
                tab ("Monsters", .monster, Color (hex: "CD7F32"))
                tab ("Spells", .spell, Color (hex: "C27BE0"))
            }
            .padding (.horizontal).padding (.vertical, 10)
        }
        .centeredWhenShort ()
        .fixedSize (horizontal: false, vertical: true)
        .overlay (alignment: .bottom) { Rectangle ().fill (.white.opacity (0.12)).frame (height: 1) }
    }

    private func tab (_ label: String, _ value: CardType?, _ color: Color) -> some View {
        let isOn = type == value
        return Button { withAnimation { type = value } } label: {
            Text (label)
                .font (.system (size: 13, weight: .semibold))
                .foregroundStyle (isOn ? .black : color)
                .padding (.horizontal, 11).padding (.vertical, 7)
                .background (color.opacity (isOn ? 1 : 0.15), in: RoundedRectangle (cornerRadius: 8))
                .overlay { RoundedRectangle (cornerRadius: 8).strokeBorder (color, lineWidth: 1) }
        }
        .accessibilityAddTraits (isOn ? .isSelected : [])
    }
}

struct LockBadge: View {
    let text: String

    var body: some View {
        Label (text, systemImage: "lock.fill")
            .font (.system (size: 13, weight: .bold))
            .foregroundStyle (.white)
            .padding (.horizontal, 9).padding (.vertical, 6)
            .background (.black.opacity (0.8), in: Capsule ())
            .fixedSize ()
            .allowsHitTesting (false)
            .accessibilityHidden (true)
    }
}

extension Card {
    /// Where a card that isn't in the starter deck comes from.
    var source: String {
        (2...XP.maxLevel).first { Reward.at ($0) == .card (name) }.map { "Level \($0)" } ?? "Labour \((Labour.all.first { $0.card.name == name }?.id ?? 1))"
    }
}

/// One card at a readable size.
struct CardDetailView: View {
    let card: Card
    @ObservedObject private var player = Player.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack (spacing: 20) {
            CardView (card: card, width: 230).padding (.top, 36)
            if !card.isToken && !player.profile.ownedCards.contains (card.name) {
                Label (card.source.hasPrefix ("Labour") ? "Win \(card.source) to earn it" : "Yours at level \(card.source.dropFirst (6))", systemImage: "lock.fill")
                    .font (.subheadline.weight (.semibold)).foregroundStyle (Color.gold)
            }
            Spacer (minLength: 0)
            Button ("Close") { dismiss () }
                .buttonStyle (OlympusButtonStyle (compact: true))
                .padding (.bottom, 24)
        }
        .frame (maxWidth: .infinity, maxHeight: .infinity)
        .background (Color.night)
        .presentationDetents ([.height (520)])
        .preferredColorScheme (.dark)
    }
}

#Preview { NavigationStack { CollectionView () } }
