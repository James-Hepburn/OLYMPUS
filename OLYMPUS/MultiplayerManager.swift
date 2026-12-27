import Foundation
import Combine

// MARK: - MatchLink

/// A direct connection to one other player. `GameCenterLink` is the real one; tests use
/// an in-memory version. A link is used for one search and then thrown away.
@MainActor
protocol MatchLink: AnyObject {
    /// The opponent is reachable. Called again after a dropped connection comes back.
    var onConnected: (() -> Void)? { get set }
    var onDisconnected: (() -> Void)? { get set }
    var onData: ((Data) -> Void)? { get set }
    var onFailed: ((String) -> Void)? { get set }

    var opponentName: String? { get }
    /// `false` when this device itself has no network.
    var isOnline: Bool { get }

    /// Looks for a player searching in the same group.
    func search (group: Int)
    func send (_ data: Data)
    func close ()
}

// MARK: - Message

/// Everything the two devices say to each other.
nonisolated enum Message: Codable {
    /// Sent until the match starts. The lower id deals.
    case hello (id: String, version: Int, deck: [String], back: String, league: Int)
    case match (Match)
    case forfeit (Side)

    var data: Data? {
        guard let json = try? JSONEncoder ().encode (self) else { return nil }
        // A full match is about 20 KB of JSON and shrinks well. Game Center allows 87 KB.
        return try? (json as NSData).compressed (using: .zlib) as Data
    }

    init? (_ data: Data) {
        guard let json = try? (data as NSData).decompressed (using: .zlib) as Data,
              let message = try? JSONDecoder ().decode (Message.self, from: json) else { return nil }
        self = message
    }
}

// MARK: - MultiplayerManager

/// Finds an opponent and keeps two devices in step. There is no server: the devices talk
/// to each other through Game Center.
///
/// 1. Both devices search in the same group: everyone's, or one made from a friend's code.
/// 2. Once connected, both say hello. The lower id deals the match and sends it.
/// 3. The active player applies each action locally and sends the result.
/// 4. After a dropped connection, both send their latest state. The newer one wins.
@MainActor
final class MultiplayerManager: ObservableObject {

    enum State: Equatable {
        case idle
        case searching
        /// Waiting for a friend to enter `code`.
        case hosting (code: String)
        case joining (code: String)
        case matched
        case failed (String)
    }

    nonisolated struct Timing {
        var hello = 1.0
        /// How long a new opponent has to answer before the search starts again.
        var handshake = 15.0
        /// How long a friend's code is tried before giving up.
        var join = 45.0
        var turn = 90.0
        /// Extra time before an opponent who has stopped responding forfeits.
        var grace = 30.0
        var reconnect = 25.0
        /// Time for the last message to arrive before the connection closes.
        var close = 2.0
    }

    @Published private(set) var state: State = .idle
    /// When the current turn runs out.
    @Published private(set) var turnDeadline: Date?
    /// When the match ends unless the connection comes back.
    @Published private(set) var reconnectDeadline: Date?

    /// Called for every match update that came from the other device.
    var onRemoteMatch: ((Match) -> Void)?
    /// Called when the local player has run out of time.
    var onTurnExpired: (() -> Void)?

    private(set) var mySide: Side = .one
    private(set) var latest: Match?
    var opponentName: String? { link?.opponentName }

    /// The names of the cards this player brings.
    private let deck: [String]
    private let back: String
    /// The card back the opponent chose.
    private(set) var opponentBack = Look.standard (.back).id
    private(set) var opponentLeague = League.bronze
    private let league: League
    /// Matches by friend code don't count, so friends can't trade wins.
    var isRanked: Bool { group == Self.group (for: nil) }
    private let makeLink: @MainActor () -> MatchLink
    private let timing: Timing
    private var link: MatchLink?
    private var myID = ""
    private var group = 0
    private var helloTask: Task<Void, Never>?
    private var joinTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var awayTask: Task<Void, Never>?
    private var clockTurn = ""
    /// This player left the app during the current interruption.
    private var didLeaveApp = false

    init (deck: [String] = Deck.starter.cards, back: String = Look.standard (.back).id, league: League = .bronze, timing: Timing = Timing (), makeLink: @escaping @MainActor () -> MatchLink) {
        self.deck = deck
        self.back = back
        self.league = league
        self.timing = timing
        self.makeLink = makeLink
    }

    /// Cleaning up on the main actor, the compiler's default in the app, can crash on iOS 26.3.
    nonisolated deinit {}

    // MARK: Matchmaking

    func findMatch () {
        reset ()
        state = .searching
        search (group: Self.group (for: nil))
    }

    func hostPrivate () {
        reset ()
        // No 0/O or 1/I/L: codes get read out loud.
        let code = String ((0..<5).map { _ in "ABCDEFGHJKMNPQRSTUVWXYZ23456789".randomElement ()! })
        state = .hosting (code: code)
        search (group: Self.group (for: code))
    }

    func joinPrivate (code: String) {
        reset ()
        let code = String (code.uppercased ().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
        guard code.count == 5 else { state = .failed ("Codes have 5 letters or numbers."); return }
        state = .joining (code: code)
        search (group: Self.group (for: code))
        joinTask = after (timing.join) {
            $0.fail ("No answer for code \(code). Check the code, and that your friend still has it on screen.")
        }
    }

    /// Players only meet inside the same group. The group includes the rules version, so
    /// different versions of the app never meet.
    nonisolated static func group (for code: String?) -> Int {
        guard let code else { return Match.version }
        // FNV-1a, because Swift's own hashes differ between devices.
        let hash = "\(Match.version)-\(code)".utf8.reduce (UInt32 (2_166_136_261)) { ($0 ^ UInt32 ($1)) &* 16_777_619 }
        return 1_000 + Int (hash % 2_000_000_000)
    }

    /// Stops searching or waiting. Does nothing to a match in progress.
    func cancelSearch () {
        guard latest == nil else { return }
        reset ()
    }

    /// Call when the player leaves the app. iOS drops the connection while it's in the background.
    func didEnterBackground () {
        if latest != nil { awayTask?.cancel (); didLeaveApp = true }
        else if state == .searching { cancelSearch () }
    }

    /// Call when the player returns.
    func willEnterForeground () {
        // People leave the app to send their code, which stalls the search.
        if case .hosting = state { search (group: group) }
        // A drop caused by leaving can be noticed a moment after coming back.
        guard latest != nil else { return }
        awayTask = after (10) { if $0.reconnectDeadline == nil { $0.didLeaveApp = false } }
    }

    private func reset () {
        [helloTask, joinTask, clockTask, reconnectTask, awayTask].forEach { $0?.cancel () }
        turnDeadline = nil
        reconnectDeadline = nil
        clockTurn = ""
        didLeaveApp = false
        drop ()
        latest = nil
        state = .idle
    }

    private func fail (_ reason: String) {
        reset ()
        state = .failed (reason)
    }

    /// Forgets the current link. A link to an opponent stays open briefly so a last
    /// message can arrive.
    private func drop () {
        guard let old = link else { return }
        link = nil
        old.onConnected = nil; old.onDisconnected = nil; old.onData = nil; old.onFailed = nil
        guard latest != nil else { old.close (); return }
        let delay = timing.close
        Task { @MainActor in
            try? await Task.sleep (for: .seconds (delay))
            old.close ()
        }
    }

    private func search (group: Int) {
        helloTask?.cancel ()
        drop ()
        self.group = group
        myID = UUID ().uuidString
        let link = makeLink ()
        self.link = link
        link.onConnected    = { [weak self] in self?.connected () }
        link.onDisconnected = { [weak self] in self?.disconnected () }
        link.onData         = { [weak self] in if let message = Message ($0) { self?.receive (message) } }
        link.onFailed       = { [weak self] reason in
            guard let self else { return }
            if self.latest == nil { self.fail (reason) } else { self.disconnected () }
        }
        link.search (group: group)
    }

    // MARK: Connection

    private func connected () {
        guard latest == nil else {
            reconnectTask?.cancel ()
            reconnectDeadline = nil
            didLeaveApp = false
            sendLatest ()
            return
        }
        helloTask?.cancel ()
        let tries = max (1, Int (timing.handshake / timing.hello)), pause = timing.hello
        helloTask = Task { [weak self] in
            for _ in 0..<tries {
                guard !Task.isCancelled, let self, self.latest == nil else { return }
                self.post (.hello (id: self.myID, version: Match.version, deck: self.deck, back: self.back, league: self.league.rawValue))
                try? await Task.sleep (for: .seconds (pause))
            }
            guard !Task.isCancelled, let self, self.latest == nil else { return }
            self.search (group: self.group)
        }
    }

    private func disconnected () {
        guard let match = latest else {
            // Lost them before the match began. Look for someone else.
            search (group: group)
            return
        }
        guard match.winner == nil, reconnectDeadline == nil else { return }
        reconnectDeadline = Date ().addingTimeInterval (timing.reconnect)
        reconnectTask?.cancel ()
        reconnectTask = after (timing.reconnect) { me in
            me.reconnectDeadline = nil
            // Whoever dropped out loses. Both devices reach the same answer on their own.
            let mine = me.didLeaveApp || me.link?.isOnline == false
            me.end (forfeitedBy: mine ? me.mySide : me.mySide.other)
        }
    }

    private func receive (_ message: Message) {
        switch message {
        case .hello (let id, let version, let theirDeck, let theirBack, let theirLeague):
            opponentLeague = League (rawValue: theirLeague) ?? .bronze
            if Look.named (theirBack)?.kind == .back { opponentBack = theirBack }
            guard version == Match.version, id != myID else { return }
            if latest != nil {
                // Our opening deal went missing.
                if latest?.sequence == 0 && mySide == .one { sendLatest () }
            } else if myID < id {
                begin (Match (first: Bool.random () ? .one : .two, decks: (Deck.deal (deck), Deck.deal (theirDeck))), side: .one)
                sendLatest ()
            }
        case .match (let match):
            guard match.version == Match.version else { return }
            guard let latest else { begin (match, side: .two); return }
            guard latest.winner == nil, match.sequence > latest.sequence else { return }
            accept (match)
        case .forfeit (let side):
            end (forfeitedBy: side)
        }
    }

    private func post (_ message: Message) {
        if let data = message.data { link?.send (data) }
    }

    private func sendLatest () {
        if let latest { post (.match (latest)) }
    }

    // MARK: Playing

    private func begin (_ match: Match, side: Side) {
        helloTask?.cancel ()
        joinTask?.cancel ()
        mySide = side
        latest = match
        state = .matched
        restartClock ()
    }

    /// Takes over a state that wasn't produced by this player's own action.
    private func accept (_ match: Match) {
        latest = match
        settle ()
        onRemoteMatch? (match)
    }

    private func end (forfeitedBy side: Side) {
        guard var match = latest, match.winner == nil else { return }
        match.forfeit (by: side)
        accept (match)
    }

    /// Sends the result of a local action.
    func send (_ match: Match) {
        guard latest?.winner == nil else { return }
        latest = match
        sendLatest ()
        settle ()
    }

    private func settle () {
        if latest?.winner != nil {
            clockTask?.cancel ()
            reconnectTask?.cancel ()
            turnDeadline = nil
            reconnectDeadline = nil
        } else {
            restartClock ()
        }
    }

    /// Leaves the match, forfeiting if it isn't over.
    func leave () {
        if let latest, latest.winner == nil { post (.forfeit (mySide)) }
        reset ()
    }

    // MARK: Turn clock

    private func restartClock () {
        guard let match = latest else { return }
        // Only a new turn restarts the clock, not every card played.
        let turn = "\(match.active.rawValue)\(match [match.active].turnsTaken)"
        guard turn != clockTurn else { return }
        clockTurn = turn
        clockTask?.cancel ()
        turnDeadline = Date ().addingTimeInterval (timing.turn)
        let mine = match.active == mySide
        clockTask = after (mine ? timing.turn : timing.turn + timing.grace) { me in
            if mine { me.onTurnExpired? () }
            else {
                me.post (.forfeit (me.mySide.other))
                me.end (forfeitedBy: me.mySide.other)
            }
        }
    }

    private func after (_ seconds: Double, _ work: @escaping @MainActor (MultiplayerManager) -> Void) -> Task<Void, Never> {
        Task { [weak self] in
            try? await Task.sleep (for: .seconds (seconds))
            guard !Task.isCancelled, let self else { return }
            work (self)
        }
    }
}
