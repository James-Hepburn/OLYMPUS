import SwiftUI
import Combine

// MARK: - GameSession

/// Runs one match on screen: turns taps into actions, plays events back at a readable
/// pace, and drives whoever is on the other side (the AI or an online opponent).
///
/// The rules live in `Match`. Nothing here decides what a card does.
final class GameSession: ObservableObject {

    enum Mode {
        case ai (Difficulty)
        case online (MultiplayerManager)
        case guided
        case labour (Labour)
    }

    /// A card waiting for a target.
    struct Pending: Equatable {
        var card: Card
        var requirement: PlayRequirement
    }

    // MARK: Published state

    /// The position on screen. Trails the real one briefly while events play out.
    @Published private(set) var match: Match
    @Published private(set) var selectedCardID: String?
    @Published private(set) var attackerID: String?
    @Published private(set) var pending: Pending?
    @Published private(set) var message = ""
    @Published private(set) var log: [String] = []
    /// `true` while events are playing or the opponent is acting.
    @Published private(set) var isBusy = false

    // Animation state
    /// The card the opponent just played, shown large.
    @Published private(set) var showcase: Card?
    @Published private(set) var lungingID: String?
    @Published private(set) var hits: [String: Int] = [:]
    @Published private(set) var shieldHits: Set<String> = []
    @Published private(set) var heroHits: [Side: Int] = [:]

    private(set) var mode: Mode
    /// How far through the guided match the player is.
    @Published private(set) var lesson = 0
    let mySide: Side

    private var incoming: [Match] = []
    private var worker: Task<Void, Never>?
    private var hasRecordedResult = false
    /// What the finished match gave. `nil` for the guided one.
    @Published private(set) var gain: Gain?
    /// The stars earned in the finished Labour, one bit for each.
    private(set) var stars = 0

    var labour: Labour? { if case .labour (let labour) = mode { return labour }; return nil }
    /// How the computer plays, or `nil` if it isn't the opponent.
    private var computer: Difficulty? {
        switch mode {
        case .ai (let difficulty): return difficulty
        case .labour (let labour): return labour.difficulty
        default:                   return nil
        }
    }
    var isOnline: Bool { if case .online = mode { return true }; return false }
    var me: PlayerState { match [mySide] }
    var them: PlayerState { match [mySide.other] }
    var isMyTurn: Bool { match.active == mySide && match.winner == nil }
    var canAct: Bool { isMyTurn && !isBusy }

    // MARK: Lifecycle

    /// `position` starts a match part-way through. Used for the store screenshots.
    init (mode: Mode, position: Match? = nil) {
        self.mode = mode
        switch mode {
        case .ai, .labour:
            mySide = .one
            match = GameSession.newMatch (mode)
        case .online (let manager):
            mySide = manager.mySide
            match = manager.latest ?? Match ()
        case .guided:
            mySide = .one
            match = Guide.newMatch ()
        }
        if let position { match = position }
        connect ()
    }

    /// Cleaning up on the main actor, the compiler's default here, can crash on iOS 26.3.
    nonisolated deinit {}

    /// Easier opponents let you go first. Against the God it's a coin toss.
    private static func newMatch (_ mode: Mode) -> Match {
        let player = Player.shared
        if case .labour (let labour) = mode { return Match (labour: labour, deck: Deck.deal (player.deck.cards)) }
        guard case .ai (let difficulty) = mode else { return Match () }
        return Match (first: difficulty == .god && Bool.random () ? .two : .one,
                      decks: (Deck.deal (player.deck.cards), Deck.deal (Deck.opponent (difficulty, playerLevel: player.profile.level))))
    }

    private func connect () {
        guard case .online (let manager) = mode else { return }
        manager.onRemoteMatch = { [weak self] match in
            self?.incoming.append (match)
            self?.work ()
        }
        manager.onTurnExpired = { [weak self] in
            guard let self, self.match.winner == nil else { return }
            self.clearSelection ()
            // Ending the turn uses the manager's latest state, in case a move is still animating.
            guard var next = manager.latest, next.active == self.mySide, next.apply (.endTurn) else { return }
            manager.send (next)
            self.incoming.append (next)
            self.work ()
        }
    }

    /// Called when the board appears.
    func start () {
        guard log.isEmpty else { return }
        if case .online (let manager) = mode, manager.isRanked { Player.shared.startRanked () }
        announce (match.events)
        work ()
    }

    func restart () {
        guard computer != nil else { return }
        stop ()
        clearSelection ()
        showcase = nil; lungingID = nil; hits = [:]; shieldHits = []; heroHits = [:]
        log = []
        hasRecordedResult = false
        gain = nil
        match = GameSession.newMatch (mode)
        start ()
    }

    /// Follows the guided match with one against the easiest opponent.
    func playForReal () {
        mode = .ai (.mortal)
        restart ()
    }

    /// Stops all pending work. Quitting an online match forfeits it.
    func quit () {
        stop ()
        guard case .online (let manager) = mode else { return }
        // Leaving is a loss, unless the opponent has just given up too.
        if !hasRecordedResult { record (won: manager.latest?.winner == mySide, forfeited: true) }
        manager.leave ()
    }

    private func stop () {
        worker?.cancel ()
        worker = nil
        incoming = []
        isBusy = false
    }

    // MARK: Guided match

    /// What the guide says now, or `nil` outside the guided match.
    var guideText: String? {
        guard case .guided = mode else { return nil }
        guard match.winner == nil else { return "" }
        return isMyTurn && !isBusy ? Guide.steps [lesson].text : (isMyTurn ? "" : "The Mortal's turn…")
    }

    /// The only move the guide accepts, or `nil` when anything goes.
    private var goal: Guide.Goal? {
        guard case .guided = mode, Guide.steps.indices.contains (lesson) else { return nil }
        return Guide.steps [lesson].goal
    }

    /// The card in hand the guide wants played now, so the hand can bring it into view.
    var wantedHandCardID: Card.ID? {
        guard isMyTurn, !isBusy, case .play (let name, _) = goal else { return nil }
        return me.hand.first { $0.name == name }?.id
    }

    /// `true` if `card` is what the guide wants played or used to attack.
    private func isWanted (_ card: Card, toAttack: Bool) -> Bool {
        switch goal {
        case nil:                    return true
        case .play (let name, _):    return !toAttack && name == card.name
        case .attack (let name, _):  return toAttack && name == card.name
        case .endTurn:               return false
        }
    }

    /// `true` if the guide wants this target. `nil` is the enemy hero.
    private func isWantedTarget (_ name: String?) -> Bool {
        switch goal {
        case nil: return true
        case .play (_, let target), .attack (_, let target): return target == name
        case .endTurn: return false
        }
    }

    // MARK: Taps

    func tapHand (_ card: Card) {
        guard canAct else { return }
        if pending != nil { clearSelection (); return }
        guard isWanted (card, toAttack: false) else { refuse (""); return }
        attackerID = nil
        guard selectedCardID == card.id else {
            selectedCardID = card.id
            if case .blocked (let reason) = match.requirement (for: card, side: mySide) { message = reason }
            Feedback.shared.play (.tap)
            return
        }
        switch match.requirement (for: card, side: mySide) {
        case .blocked (let reason): refuse (reason)
        case .none:                 perform (.play (cardID: card.id))
        case let requirement:
            pending = Pending (card: card, requirement: requirement)
            Feedback.shared.play (.tap)
        }
    }

    func tapCreature (_ card: Card, side: Side) {
        guard canAct else { return }
        if let pending {
            if isTarget (card, side: side) {
                perform (.play (cardID: pending.card.id, target: .creature (card.id)))
            } else {
                refuse ("\(pending.card.name) can't target \(card.name).")
            }
            return
        }
        if side == mySide {
            selectedCardID = nil
            if attackerID == card.id { attackerID = nil }
            else if mayAttack (card) { attackerID = card.id; Feedback.shared.play (.tap) }
            else { refuse ("\(card.name) can't attack this turn.") }
        } else if let attackerID {
            if isTarget (card, side: side) { perform (.attack (attackerID: attackerID, target: .creature (card.id))) }
            else if let guardian = them.board.first (where: { isTarget ($0, side: side) }) { refuse ("\(guardian.name) must be attacked first.") }
        }
    }

    func tapEnemyHero () {
        guard canAct else { return }
        if isHeroTarget {
            if let pending { perform (.play (cardID: pending.card.id, target: .hero)) }
            else if let attackerID { perform (.attack (attackerID: attackerID, target: .hero)) }
        } else if attackerID != nil {
            refuse ("Defeat the enemy creatures first.")
        }
    }

    func choose (_ card: Card) {
        guard canAct, let pending else { return }
        perform (.play (cardID: pending.card.id, choice: card.id))
    }

    func endTurn () {
        guard canAct else { return }
        guard goal == nil || goal == .endTurn else { refuse (""); return }
        perform (.endTurn)
    }

    func clearSelection () {
        selectedCardID = nil
        attackerID = nil
        pending = nil
    }

    // MARK: Highlights

    func mayAttack (_ card: Card) -> Bool { card.canAttack && isWanted (card, toAttack: true) }

    func isTarget (_ card: Card, side: Side) -> Bool {
        guard canAct, isWantedTarget (card.name) else { return false }
        if let pending {
            switch pending.requirement {
            case .friendlyCreature: return side == mySide
            case .enemyCreature (let ids), .enemyAny (let ids): return side != mySide && ids.contains (card.id)
            default: return false
            }
        }
        guard let attackerID, side != mySide else { return false }
        return match.attackTargets (for: attackerID, side: mySide).contains (.creature (card.id))
    }

    var isHeroTarget: Bool {
        guard canAct, isWantedTarget (nil) else { return false }
        if let pending { if case .enemyAny = pending.requirement { return true }; return false }
        guard let attackerID else { return false }
        return match.attackTargets (for: attackerID, side: mySide).contains (.hero)
    }

    func isPlayable (_ card: Card) -> Bool {
        guard canAct, isWanted (card, toAttack: false) else { return false }
        if case .blocked = match.requirement (for: card, side: mySide) { return false }
        return true
    }

    /// `true` when there is nothing useful left to do, so End Turn can stand out.
    var hasNoMoves: Bool { canAct && (goal == .endTurn || match.legalActions () == [.endTurn]) }

    /// What to do next, in a few words.
    var hint: String {
        guard isMyTurn else { return match.winner == nil ? "Opponent is thinking…" : "" }
        if isBusy { return "" }
        if let pending {
            switch pending.requirement {
            case .friendlyCreature: return "Tap one of your creatures"
            case .enemyCreature:    return "Tap a highlighted enemy"
            case .enemyAny:         return "Tap an enemy or their hero"
            default:                return ""
            }
        }
        if attackerID != nil { return isHeroTarget ? "Tap the enemy hero to attack" : "Tap an enemy to attack" }
        if let id = selectedCardID, let card = me.hand.first (where: { $0.id == id }) {
            return isPlayable (card) ? "Tap again to play" : "Can't be played right now"
        }
        if goal != nil { return "" }
        if me.hand.contains (where: isPlayable) { return "Tap a glowing card to play it" }
        if me.board.contains (where: \.canAttack) { return "Tap a glowing creature to attack" }
        return "Nothing left to do. End your turn."
    }

    // MARK: Acting

    private func perform (_ action: GameAction) {
        var next = match
        guard next.apply (action) else { refuse ("That isn't allowed."); return }
        if goal != nil && lesson < Guide.steps.count - 1 { lesson += 1 }
        clearSelection ()
        if case .online (let manager) = mode { manager.send (next) }
        incoming.append (next)
        work ()
    }

    private func refuse (_ reason: String) {
        message = reason
        Feedback.shared.play (.error)
    }

    // MARK: Playback

    /// Plays queued updates in order, then lets the AI act if it's the AI's turn.
    private func work () {
        guard worker == nil else { return }
        isBusy = true
        worker = Task { [weak self] in
            while let self, !Task.isCancelled {
                if !self.incoming.isEmpty {
                    await self.show (self.incoming.removeFirst ())
                } else if let difficulty = self.computer, self.match.active != self.mySide, self.match.winner == nil {
                    guard await self.pause (0.55) else { return }
                    let position = self.match
                    let action = await Task.detached { AIPlayer.nextAction (in: position, difficulty: difficulty) }.value
                    guard !Task.isCancelled else { return }
                    var next = position
                    if !next.apply (action) { next.apply (.endTurn) }
                    self.incoming.append (next)
                } else if case .guided = self.mode, self.match.active != self.mySide, self.match.winner == nil {
                    guard await self.pause (0.7) else { return }
                    var next = self.match
                    next.apply (Guide.opponentAction (in: next))
                    self.incoming.append (next)
                } else {
                    break
                }
            }
            guard !Task.isCancelled else { return }
            self?.worker = nil
            self?.isBusy = false
        }
    }

    /// Returns `false` if the session was stopped meanwhile.
    private func pause (_ seconds: Double) async -> Bool {
        try? await Task.sleep (for: .seconds (seconds))
        return !Task.isCancelled
    }

    private func show (_ next: Match) async {
        guard next.sequence > match.sequence || next.winner != match.winner else { return }
        let events = next.events
        func first (_ kind: GameEvent.Kind) -> GameEvent? { events.first { $0.kind == kind } }
        announce (events)

        // 1. Show what the opponent played, or the creature that attacks.
        if let played = first (.played) {
            let card = Card.allCards.first { $0.name == played.card }
            Feedback.shared.play (card?.type == .spell ? .spell : .card)
            if played.side != mySide {
                withAnimation (.spring (duration: 0.3)) { showcase = card }
                guard await pause (1.1) else { return }
                withAnimation (.easeIn (duration: 0.15)) { showcase = nil }
            }
        }
        if let attack = first (.attacked) {
            Feedback.shared.play (.attack)
            withAnimation (.easeIn (duration: 0.16)) { lungingID = attack.cardID }
            guard await pause (0.17) else { return }
        }

        // 2. Damage lands while the victims are still on the board.
        for event in events {
            switch event.kind {
            case .damaged:      if let id = event.cardID { hits [id, default: 0] += event.amount ?? 0 }
            case .shieldBroken: if let id = event.cardID { shieldHits.insert (id) }
            case .heroDamaged:  heroHits [event.side, default: 0] += event.amount ?? 0
            default: break
            }
        }
        if !shieldHits.isEmpty { Feedback.shared.play (.shield) }
        if !hits.isEmpty || !heroHits.isEmpty { Feedback.shared.play (.hit) }
        if first (.attacked) != nil || !hits.isEmpty || !heroHits.isEmpty || !shieldHits.isEmpty {
            withAnimation (.spring (duration: 0.25)) { lungingID = nil }
            guard await pause (0.45) else { return }
        }

        // 3. The new position.
        withAnimation (.spring (duration: 0.35)) {
            match = next
            hits = [:]; shieldHits = []; heroHits = [:]
        }
        if first (.died) != nil { Feedback.shared.play (.death) }
        else if first (.heroHealed) != nil { Feedback.shared.play (.heal) }
        else if first (.turnStarted)?.side == mySide { Feedback.shared.play (.turn) }

        if let winner = next.winner { finish (won: winner == mySide) }
        if next.active != mySide { _ = await pause (0.25) }
    }

    private func finish (won: Bool) {
        guard !hasRecordedResult else { return }
        hasRecordedResult = true
        clearSelection ()
        record (won: won, forfeited: isOnline && me.health > 0 && them.health > 0)
        Feedback.shared.play (won ? .win : .lose)
    }

    private func record (won: Bool, forfeited: Bool) {
        hasRecordedResult = true
        if let opponent {
            // An online match that ends with both heroes alive was forfeited.
            let xp = XP.reward (won: won, against: opponent, turns: me.turnsTaken, forfeited: forfeited)
            var outcome = Outcome (won: won, xp: xp, opponent: opponent, labour: labour)
            if let labour, won, Player.shared.profile.stars (of: labour) == 0 { outcome.xp = labour.xp; outcome.isPrize = true }
            stars = labour?.stars (in: match) ?? 0
            outcome.stars = stars
            outcome.hasPig = me.has ("Pig")
            // A win against someone who left at once gives no points, like XP.
            if case .online (let manager) = mode, manager.isRanked, !won || xp > 0 { outcome.rival = manager.opponentLeague }
            gain = Player.shared.finish (outcome)
        } else if won {
            Player.shared.finishGuide ()
        }
        GameCenter.shared.report ()
    }

    /// Who the player is up against, or `nil` in the guided match.
    private var opponent: XP.Opponent? {
        switch mode {
        case .guided:       return nil
        case .online:       return .online
        case .ai (.mortal): return .mortal
        case .ai (.hero), .labour: return .hero
        case .ai (.god):    return .god
        }
    }

    private func announce (_ events: [GameEvent]) {
        let lines = events.compactMap { $0.text (for: mySide) }
        guard !lines.isEmpty else { return }
        log.append (contentsOf: lines)
        message = lines.suffix (2).joined (separator: " ")
    }
}
