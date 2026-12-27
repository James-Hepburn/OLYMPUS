import SwiftUI
import StoreKit

// MARK: - GameBoardView

/// The board, used for both VS AI and online matches.
///
/// Top to bottom: enemy hero, enemy creatures, message bar, your creatures, your hero,
/// your hand, controls. Hold any card to read it at full size.
struct GameBoardView: View {
    @StateObject private var session: GameSession
    @Environment(\.dismiss) private var dismiss
    @State private var inspected: Card?
    @State private var isConfirmingQuit = false
    @State private var isShowingLog = false

    init (mode: GameSession.Mode, position: Match? = nil) {
        _session = StateObject (wrappedValue: GameSession (mode: mode, position: position))
    }

    var body: some View {
        ZStack {
            Backdrop (name: Player.shared.look (.board).id)

            VStack (spacing: 6) {
                HeroBar (session: session, side: session.mySide.other)
                BoardRow (session: session, side: session.mySide.other, inspected: $inspected)
                if let text = session.guideText { GuideBar (text: text) }
                else { MessageBar (session: session) { isShowingLog = true } }
                BoardRow (session: session, side: session.mySide, inspected: $inspected)
                HeroBar (session: session, side: session.mySide)
                HandView (session: session, inspected: $inspected)
                controls
            }
            .frame (maxWidth: 940)

            if let card = session.showcase {
                CardView (card: card, width: 200)
                    .shadow (color: .black, radius: 30)
                    .transition (.scale (scale: 0.6).combined (with: .opacity))
                    .allowsHitTesting (false)
            }
            if let pending = session.pending, case .pick (let cards) = pending.requirement {
                CardPicker (card: pending.card, options: cards,
                            onPick: { session.choose ($0) },
                            onCancel: pending.card.name == "Odysseus" ? nil : { session.clearSelection () })
            }
            if let card = inspected {
                CardInspector (card: card) { inspected = nil }
            }
            if session.match.winner != nil && !session.isBusy {
                GameOverView (session: session) { leave () }
            }
        }
        .preferredColorScheme (.dark)
        .statusBarHidden ()
        .onAppear {
            session.start ()
            // Turns can be long. Don't let the screen lock mid-match.
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet (isPresented: $isShowingLog) { LogView (lines: session.log, labour: session.labour) }
        .confirmationDialog ("Leave this match?", isPresented: $isConfirmingQuit, titleVisibility: .visible) {
            Button (session.isOnline ? "Forfeit" : "Quit", role: .destructive) { leave () }
            Button ("Keep Playing", role: .cancel) {}
        } message: {
            Text (session.isOnline ? "Your opponent will win the match." : "Your progress in this match will be lost.")
        }
    }

    private var controls: some View {
        HStack (spacing: 10) {
            Button { isConfirmingQuit = true } label: { Image (systemName: "xmark") }
                .accessibilityLabel ("Quit match")
            Text (session.hint)
                .font (.footnote.weight (.semibold))
                .foregroundStyle (.white.opacity (0.85))
                .multilineTextAlignment (.center)
                .lineLimit (2)
                .minimumScaleFactor (0.8)
                .frame (maxWidth: .infinity)
            if session.pending != nil || session.attackerID != nil {
                Button ("Cancel") { session.clearSelection () }
            } else {
                Button (session.isMyTurn ? "End Turn" : "Waiting") { session.endTurn () }
                    .buttonStyle (OlympusButtonStyle (prominent: session.hasNoMoves, compact: true))
                    .disabled (!session.canAct)
            }
        }
        .buttonStyle (OlympusButtonStyle (compact: true))
        .padding (.horizontal, 12)
        .padding (.bottom, 6)
    }

    private func leave () {
        session.quit ()
        dismiss ()
    }
}

// MARK: - HeroBar

/// One player's health, mana and cards. The enemy's bar is also the target for attacks
/// on their hero.
struct HeroBar: View {
    @ObservedObject var session: GameSession
    let side: Side

    private var player: PlayerState { session.match [side] }
    private var isMine: Bool { side == session.mySide }
    private var isTarget: Bool { !isMine && session.isHeroTarget }

    var body: some View {
        Button { if !isMine { session.tapEnemyHero () } } label: {
            HStack (spacing: 10) {
                HStack (spacing: 5) {
                    Image (systemName: "heart.fill").foregroundStyle (Color.life)
                    Text ("\(player.health)")
                        .font (.system (size: 24, weight: .black, design: .rounded))
                        .contentTransition (.numericText ())
                }
                .overlay (alignment: .trailing) {
                    if let hit = session.heroHits [side] { DamageBadge (amount: hit).offset (x: 26, y: -4) }
                }
                Text (isMine ? "You" : opponentName)
                    .font (.system (size: 14, weight: .bold, design: .serif))
                    .foregroundStyle (.white.opacity (0.8))
                    .lineLimit (1)
                    .truncationMode (.tail)
                    .frame (maxWidth: 130, alignment: .leading)
                    .fixedSize (horizontal: opponentName.count < 14, vertical: true)
                if isTarget {
                    Label ("Attack", systemImage: "scope").font (.caption.bold ()).foregroundStyle (.red).fixedSize ()
                }
                Spacer (minLength: 4)
                manaRow
                HStack (spacing: 4) {
                    Image (back).interpolation (.none).resizable ().frame (width: 20, height: 30)
                        .clipShape (RoundedRectangle (cornerRadius: 2))
                    Text ("\(player.hand.count)")
                }
                    .font (.system (size: 14, weight: .bold))
                    .foregroundStyle (.white.opacity (0.85))
                    .fixedSize ()
            }
            .padding (.horizontal, 12)
            .frame (height: 44)
            .background { RoundedRectangle (cornerRadius: 10).fill (Color.panel.opacity (0.92)) }
            .overlay {
                RoundedRectangle (cornerRadius: 10)
                    .strokeBorder (isTarget ? Color.red : (session.match.active == side ? Color.gold.opacity (0.7) : .white.opacity (0.12)),
                                   lineWidth: isTarget ? 3 : 1.5)
            }
            .shadow (color: isTarget ? .red : .clear, radius: 10)
            .foregroundStyle (.white)
        }
        .buttonStyle (.plain)
        .padding (.horizontal, 12)
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("\(isMine ? "You" : opponentName). Health \(player.health). Mana \(player.mana) of \(player.maxMana). \(player.hand.count) cards in hand.")
        .accessibilityHint (isTarget ? "Attacks the enemy hero" : "")
        .accessibilityAddTraits (isTarget ? .isButton : [])
    }

    /// The card back shown next to the number of cards in hand.
    private var back: String {
        if isMine { return Player.shared.look (.back).id }
        if case .online (let manager) = session.mode { return manager.opponentBack }
        return Look.standard (.back).id
    }

    private var opponentName: String {
        if case .ai (let difficulty) = session.mode { return "The \(difficulty.title)" }
        if case .guided = session.mode { return "The Mortal" }
        if let labour = session.labour { return labour.foe }
        if case .online (let manager) = session.mode, let name = manager.opponentName { return name }
        return "Opponent"
    }

    /// The number, plus one gem per mana when there is room for them.
    private var manaRow: some View {
        ViewThatFits (in: .horizontal) {
            HStack (spacing: 5) { manaCount; manaGems }
            HStack (spacing: 3) { Image (systemName: "drop.fill").font (.caption).foregroundStyle (Color.mana); manaCount }
        }
    }

    private var manaCount: some View {
        Text ("\(player.mana)/\(player.maxMana)")
            .font (.system (size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle (Color.mana)
            .fixedSize ()
    }

    private var manaGems: some View {
        HStack (spacing: 1) {
            ForEach (0..<max (player.maxMana, 1), id: \.self) { i in
                Rectangle ()
                    .fill (i < player.mana ? Color.mana : .white.opacity (0.15))
                    .frame (width: 6, height: 6)
                    .rotationEffect (.degrees (45))
                    .frame (width: 9)
            }
        }
    }
}

// MARK: - BoardRow

struct BoardRow: View {
    @ObservedObject var session: GameSession
    let side: Side
    @Binding var inspected: Card?
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var player: PlayerState { session.match [side] }
    private var isLarge: Bool { sizeClass == .regular }

    var body: some View {
        GeometryReader { geo in
            // Always fits all seven creatures without scrolling.
            let count = CGFloat (max (player.board.count, 3))
            let width = min (isLarge ? 170 : 112, (geo.size.width - 20 - (count - 1) * 6) / count, geo.size.height - 30)
            HStack (spacing: 6) {
                ForEach (Array (player.board.enumerated ()), id: \.element.id) { i, card in
                    CreatureTile (card: card, attack: session.match.attack (side, at: i), width: max (width, 30),
                                  state: state (of: card), hit: session.hits [card.id],
                                  shieldHit: session.shieldHits.contains (card.id))
                        .offset (y: session.lungingID == card.id ? (side == session.mySide ? -34 : 34) : 0)
                        .zIndex (session.lungingID == card.id ? 1 : 0)
                        .transition (.scale (scale: 0.4).combined (with: .opacity))
                        .onTapGesture { session.tapCreature (card, side: side) }
                        .onLongPressGesture (minimumDuration: 0.35) { inspected = card }
                        .accessibilityAction { session.tapCreature (card, side: side) }
                        .accessibilityAction (named: "Read card") { inspected = card }
                }
            }
            .frame (width: geo.size.width, height: geo.size.height)
            .overlay {
                if player.board.isEmpty {
                    Text (side == session.mySide ? "Your creatures will stand here" : "No creatures. The hero is exposed!")
                        .font (.footnote)
                        .foregroundStyle (.white.opacity (0.7))
                        .shadow (color: .black, radius: 3)
                }
            }
        }
        .frame (minHeight: 84, maxHeight: isLarge ? 260 : 200)
    }

    private func state (of card: Card) -> CreatureTile.State {
        if session.isTarget (card, side: side) { return side == session.mySide ? .friendlyTarget : .enemyTarget }
        guard side == session.mySide, session.isMyTurn else { return .idle }
        if session.attackerID == card.id { return .selected }
        guard card.canAttack else { return .resting }
        return session.canAct && session.pending == nil && session.mayAttack (card) ? .ready : .idle
    }
}

// MARK: - CreatureTile

struct CreatureTile: View {
    enum State { case idle, ready, resting, selected, friendlyTarget, enemyTarget }

    let card: Card
    let attack: Int
    let width: CGFloat
    let state: State
    let hit: Int?
    let shieldHit: Bool

    private var border: Color {
        switch state {
        case .enemyTarget:               return .red
        case .selected, .friendlyTarget: return .white
        case .ready:                     return .green
        default:                         return Color (hex: card.type.borderColors [0]).opacity (0.8)
        }
    }

    var body: some View {
        VStack (spacing: 2) {
            Image (card.imageName)
                .interpolation (.none)
                .resizable ()
                .frame (width: width, height: width)
                .overlay { if state == .resting { Color.black.opacity (0.5) } }
                .overlay { if hit != nil { Color.red.opacity (0.4) } }
                .overlay (alignment: .topTrailing) { badges }
                .clipShape (RoundedRectangle (cornerRadius: 7))
                .overlay {
                    if card.isShielded || shieldHit {
                        RoundedRectangle (cornerRadius: 10).strokeBorder (Color.gold, lineWidth: 2).padding (-4)
                            .opacity (shieldHit ? 0.4 : 1)
                    }
                }
                .overlay { RoundedRectangle (cornerRadius: 7).strokeBorder (border, lineWidth: state == .idle || state == .resting ? 1.5 : 3) }
                .shadow (color: state == .idle || state == .resting ? .clear : border.opacity (0.8), radius: 7)
                .overlay { if let hit { DamageBadge (amount: hit) } }
            HStack (spacing: 0) {
                stat (attack, color: attack > (card.attack ?? 0) ? .green : .attack)
                Spacer (minLength: 0)
                stat (card.currentHealth, color: card.damage > 0 ? .life : (card.healthBonus > 0 ? .green : .white))
            }
            .frame (width: width)
        }
        .contentShape (Rectangle ())
        .accessibilityElement (children: .ignore)
        .accessibilityLabel (label)
        .accessibilityAddTraits (.isButton)
    }

    private func stat (_ value: Int, color: Color) -> some View {
        Text ("\(value)")
            .font (.system (size: max (13, min (18, width * 0.24)), weight: .black, design: .rounded))
            .foregroundStyle (color)
            .frame (minWidth: width * 0.36)
            .background { RoundedRectangle (cornerRadius: 4).fill (.black.opacity (0.75)) }
    }

    @ViewBuilder private var badges: some View {
        let icon = card.isBurdened ? "lock.fill" : (card.fireBonus > 0 ? "flame.fill" : (state == .resting ? "zzz" : nil))
        if let icon {
            Image (systemName: icon)
                .font (.system (size: 11, weight: .bold))
                .foregroundStyle (card.isBurdened ? .white : .orange)
                .padding (3)
                .background (.black.opacity (0.65), in: RoundedRectangle (cornerRadius: 4))
                .padding (3)
        }
    }

    private var label: String {
        var parts = ["\(card.name), attack \(attack), health \(card.currentHealth)"]
        if card.isShielded { parts.append ("Divine Shield") }
        if card.isBurdened { parts.append ("can't attack next turn") }
        switch state {
        case .ready:                        parts.append ("ready to attack")
        case .selected:                     parts.append ("selected")
        case .friendlyTarget, .enemyTarget: parts.append ("valid target")
        default: break
        }
        return parts.joined (separator: ", ")
    }
}

/// The number that pops up when something is hit.
struct DamageBadge: View {
    let amount: Int
    @State private var isShown = false

    var body: some View {
        Text ("-\(amount)")
            .font (.system (size: 26, weight: .black, design: .rounded))
            .foregroundStyle (.white)
            .shadow (color: .red, radius: 1).shadow (color: .black, radius: 2)
            .scaleEffect (isShown ? 1 : 1.8)
            .fixedSize ()
            .onAppear { withAnimation (.spring (duration: 0.2)) { isShown = true } }
            .accessibilityHidden (true)
    }
}

// MARK: - GuideBar

/// What to do next in the guided match.
struct GuideBar: View {
    let text: String

    var body: some View {
        HStack (spacing: 12) {
            Image ("odysseus")
                .interpolation (.none).resizable ()
                .frame (width: 56, height: 56)
                .clipShape (RoundedRectangle (cornerRadius: 8))
            Text (text)
                .font (.system (size: 15, weight: .semibold))
                .foregroundStyle (.white)
                .minimumScaleFactor (0.75)
                .frame (maxWidth: .infinity, alignment: .leading)
                .contentTransition (.opacity)
        }
        .padding (.horizontal, 12)
        .frame (height: 84)
        .background { RoundedRectangle (cornerRadius: 12).fill (Color.panel) }
        .overlay { RoundedRectangle (cornerRadius: 12).strokeBorder (Color.gold, lineWidth: 2) }
        .padding (.horizontal, 12)
        .animation (.easeInOut (duration: 0.2), value: text)
        .accessibilityElement (children: .combine)
        .accessibilityIdentifier ("guide")
    }
}

// MARK: - MessageBar

struct MessageBar: View {
    @ObservedObject var session: GameSession
    let onTap: () -> Void

    var body: some View {
        Button (action: onTap) {
            HStack (spacing: 8) {
                Text (session.isMyTurn ? "YOUR TURN" : "ENEMY TURN")
                    .font (.system (size: 11, weight: .black))
                    .foregroundStyle (session.isMyTurn ? Color.night : .white)
                    .padding (.horizontal, 8).padding (.vertical, 5)
                    .background (session.isMyTurn ? Color.gold : Color (hex: "8a1a34"), in: RoundedRectangle (cornerRadius: 5))
                    .fixedSize ()
                Text (session.message)
                    .font (.footnote)
                    .lineLimit (2)
                    .minimumScaleFactor (0.8)
                    .multilineTextAlignment (.leading)
                    .frame (maxWidth: .infinity, alignment: .leading)
                if let status = session.match.labourStatus {
                    Text (status).font (.footnote.bold ().monospacedDigit ()).foregroundStyle (Color.gold).fixedSize ()
                }
                if case .online (let manager) = session.mode { TurnClock (manager: manager) }
                Image (systemName: "list.bullet").font (.caption).foregroundStyle (.white.opacity (0.5))
            }
            .foregroundStyle (.white)
            .padding (.horizontal, 10)
            .frame (height: 42)
            .background (.black.opacity (0.55))
        }
        .buttonStyle (.plain)
        .accessibilityHint ("Shows the match log")
    }
}

/// Counts down the last 30 seconds of an online turn, or the wait for a lost connection.
struct TurnClock: View {
    @ObservedObject var manager: MultiplayerManager

    var body: some View {
        TimelineView (.periodic (from: .now, by: 1)) { context in
            if let deadline = manager.reconnectDeadline {
                Label ("Reconnecting \(max (0, Int (deadline.timeIntervalSince (context.date).rounded (.up))))", systemImage: "wifi.exclamationmark")
                    .font (.footnote.bold ().monospacedDigit ())
                    .foregroundStyle (.red)
                    .fixedSize ()
            } else if let deadline = manager.turnDeadline {
                let left = max (0, Int (deadline.timeIntervalSince (context.date).rounded (.up)))
                if left <= 30 {
                    Label ("\(left)", systemImage: "hourglass")
                        .font (.footnote.bold ().monospacedDigit ())
                        .foregroundStyle (left <= 10 ? .red : Color.gold)
                }
            }
        }
    }
}

// MARK: - HandView

struct HandView: View {
    @ObservedObject var session: GameSession
    @Binding var inspected: Card?
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Bigger cards on iPad.
    private var cardWidth: CGFloat { sizeClass == .regular ? 158 : 116 }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView (.horizontal, showsIndicators: false) {
                HStack (spacing: 8) {
                    ForEach (session.me.hand) { card in
                        let playable = session.isPlayable (card)
                        let selected = session.selectedCardID == card.id
                        CardView (card: card, width: cardWidth, isSelected: selected, isDimmed: session.canAct && !playable,
                                  isGlowing: playable && !selected, cost: session.match.cost (of: card, for: session.mySide))
                            .offset (y: selected ? -8 : 0)
                            .animation (.spring (duration: 0.2), value: selected)
                            .transition (.move (edge: .bottom).combined (with: .opacity))
                            .onTapGesture { session.tapHand (card) }
                            .onLongPressGesture (minimumDuration: 0.35) { inspected = card }
                            .accessibilityAction { session.tapHand (card) }
                            .accessibilityAction (named: "Read card") { inspected = card }
                    }
                }
                .padding (.horizontal, 14)
                .padding (.top, 14)
                .padding (.bottom, 6)
            }
            .centeredWhenShort ()
            // On a small iPhone the card the guide talks about can be past the edge.
            .onChange (of: session.wantedHandCardID, initial: true) { _, card in
                if let card { withAnimation { scroll.scrollTo (card, anchor: .center) } }
            }
        }
        .frame (height: cardWidth * 1.5 + 22)
    }
}

// MARK: - Overlays

struct CardPicker: View {
    let card: Card
    let options: [Card]
    let onPick: (Card) -> Void
    /// `nil` when the choice can't be taken back, because hidden cards were revealed.
    let onCancel: (() -> Void)?

    var body: some View {
        ZStack {
            Color.black.opacity (0.75).ignoresSafeArea ()
            VStack (spacing: 16) {
                Text (card.name).font (.system (size: 24, weight: .black, design: .serif)).foregroundStyle (Color.gold)
                Text (card.name == "Odysseus" ? "Keep one card. The other is discarded." : "Choose a creature to bring back.")
                    .font (.subheadline).foregroundStyle (.white.opacity (0.8))
                ScrollView (.horizontal, showsIndicators: false) {
                    HStack (spacing: 12) {
                        ForEach (options) { option in
                            Button { onPick (option) } label: { CardView (card: option, width: 134) }.buttonStyle (.plain)
                        }
                    }
                    .padding (8)
                }
                .centeredWhenShort ()
                if let onCancel { Button ("Cancel", action: onCancel).buttonStyle (OlympusButtonStyle (compact: true)) }
            }
            .olympusPanel ()
        }
    }
}

struct CardInspector: View {
    let card: Card
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity (0.8).ignoresSafeArea ()
            VStack (spacing: 16) {
                CardView (card: card, width: 260)
                Text ("Tap to close").font (.footnote).foregroundStyle (.white.opacity (0.6))
            }
        }
        .contentShape (Rectangle ())
        .onTapGesture (perform: onClose)
        .accessibilityAction (.escape, onClose)
    }
}

struct LogView: View {
    let lines: [String]
    var labour: Labour?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let labour {
                    Section (labour.name) {
                        Text (labour.twist).font (.subheadline)
                        Label (labour.goal, systemImage: "star").font (.subheadline).foregroundStyle (Color.gold)
                    }
                }
                Section { ForEach (Array (lines.enumerated ().reversed ()), id: \.offset) { Text ($0.element).font (.subheadline) } }
            }
                .navigationTitle ("Match Log")
                .navigationBarTitleDisplayMode (.inline)
                .toolbar { Button ("Done") { dismiss () } }
        }
        .presentationDetents ([.medium, .large])
        .preferredColorScheme (.dark)
    }
}

struct GameOverView: View {
    @ObservedObject var session: GameSession
    let onLeave: () -> Void
    @Environment(\.requestReview) private var requestReview
    @ObservedObject private var player = Player.shared

    private var won: Bool { session.match.winner == session.mySide }
    private var isGuided: Bool { if case .guided = session.mode { return true }; return false }

    var body: some View {
        ZStack {
            Color.black.opacity (0.7).ignoresSafeArea ()
            // Scrolls only if a small screen can't fit the rewards.
            ViewThatFits (in: .vertical) {
                panel
                ScrollView { panel }
            }
        }
        .task {
            // Ask for a rating at a happy moment. iOS limits how often this appears.
            guard won, [3, 15].contains (player.profile [.wins]) else { return }
            try? await Task.sleep (for: .seconds (1.5))
            if !Task.isCancelled { requestReview () }
        }
    }

    private var panel: some View {
        VStack (spacing: 14) {
            Text (won ? "VICTORY" : "DEFEAT")
                .font (.system (size: 48, weight: .black, design: .serif))
                .foregroundStyle (won ? Color.gold : Color.life)
                .shadow (color: won ? .orange : .red, radius: 18)
                .lineLimit (1).minimumScaleFactor (0.6)
            Text (reason).foregroundStyle (.white.opacity (0.8)).multilineTextAlignment (.center)
            if let labour = session.labour {
                StarRow (stars: session.stars, size: 34)
                if won && session.stars != 7 {
                    Text (session.stars & 4 == 0 ? "Another star: \(labour.goal.prefix (1).lowercased () + labour.goal.dropFirst ())." : "Another star: win with \(Labour.healthGoal) or more health.")
                        .font (.footnote).foregroundStyle (.white.opacity (0.7)).multilineTextAlignment (.center)
                }
            }
            if let gain = session.gain { GainView (gain: gain, profile: player.profile) }
            if !isGuided && session.labour == nil {
                HStack (spacing: 26) {
                    stat ("Wins", player.profile [.wins])
                    stat ("Streak", player.streak)
                    stat ("Best", player.profile.bestStreak)
                }
            }
            if isGuided {
                Button ("Fight for Real") { session.playForReal () }.buttonStyle (OlympusButtonStyle (prominent: true))
            } else if !session.isOnline {
                Button (session.labour != nil && !won ? "Try Again" : "Play Again") { session.restart () }.buttonStyle (OlympusButtonStyle (prominent: true))
            }
            Button (session.labour == nil ? "Main Menu" : "Back to the Map", action: onLeave).buttonStyle (OlympusButtonStyle ())
        }
        .olympusPanel ()
    }

    private var reason: String {
        if isGuided { return "You know the basics. In a real match, both heroes start with 30 health." }
        if let labour = session.labour {
            if labour.id == 3, !won, session.me.health > 0 { return "The hind escaped. Be quicker next time." }
            if labour.id == 11, won, session.them.health > 0 { return "You held up the sky." }
            return won ? "Labour \(labour.id) is done." : "Heracles would try again."
        }
        // A match that ends with both heroes alive was forfeited.
        if session.me.health > 0 && session.them.health > 0 { return won ? "Your opponent left the field." : "You forfeited the match." }
        return won ? "The gods smile upon you." : "You have fallen in battle."
    }

    private func stat (_ title: String, _ value: Int) -> some View {
        VStack (spacing: 2) {
            Text ("\(value)").font (.system (size: 24, weight: .black, design: .rounded))
            Text (title).font (.caption).foregroundStyle (.white.opacity (0.6))
        }
        .foregroundStyle (.white)
        .accessibilityElement (children: .combine)
    }
}

#Preview { GameBoardView (mode: .ai (.hero)) }
