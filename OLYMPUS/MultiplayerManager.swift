import Foundation
import Combine

// MARK: - Room

/// A lobby entry: someone waiting for an opponent.
nonisolated struct Room: Equatable {
    var id: String
    var version: Int
    var isPrivate: Bool
    /// Seconds since 1970, from the host's clock.
    var createdAt: Double
    /// Set by whoever claims the room.
    var guest: String?
}

// MARK: - MatchTransport

/// The network operations online play needs. `FirebaseTransport` is the real one;
/// tests use an in-memory version. All callbacks arrive on the main actor.
@MainActor
protocol MatchTransport: AnyObject {
    func fetchRooms (_ done: @escaping @MainActor (Result<[Room], Error>) -> Void)
    /// Publishes a room that removes itself if this device disconnects.
    func createRoom (_ room: Room, _ done: @escaping @MainActor (Error?) -> Void)
    /// Atomically claims a room. Exactly one guest can succeed.
    func claimRoom (_ id: String, guest: String, _ done: @escaping @MainActor (Bool) -> Void)
    func observeRoom (_ id: String, _ onChange: @escaping @MainActor (Room?) -> Void)
    func stopObservingRoom (_ id: String)
    func removeRoom (_ id: String)

    func publish (_ match: Match, room: String)
    func observeMatch (_ id: String, _ onChange: @escaping @MainActor (Match) -> Void)
    func observeForfeit (_ id: String, _ onChange: @escaping @MainActor (Side) -> Void)
    func setForfeit (_ side: Side, room: String)
    /// Asks the server to record a forfeit for `side` if this device disconnects.
    func armForfeit (_ side: Side, room: String)
    func disarmForfeit (room: String)
    func stopObservingMatch (_ id: String)
    func removeMatch (_ id: String)
}

// MARK: - MultiplayerManager

/// Finds an opponent and keeps two devices in step.
///
/// 1. A host puts a room in the lobby and watches it.
/// 2. A guest claims the room in a transaction, so two guests can't share it.
/// 3. The host sees the claim, deals the match and publishes it. This also proves the
///    host is still there. If nothing arrives, the guest moves on.
/// 4. The active player applies each action locally and publishes the result.
///
/// Forfeits live in their own field, so a late move can never overwrite one.
@MainActor
final class MultiplayerManager: ObservableObject {

    enum State: Equatable {
        case idle
        case searching
        /// Waiting for a friend to enter `code`.
        case hosting (code: String)
        case joining
        case matched
        case failed (String)
    }

    nonisolated struct Timing {
        var hostReply = 10.0
        var rescan = 6.0
        var turn = 90.0
        /// Extra time before an opponent who has stopped responding forfeits.
        var grace = 30.0
        var cleanup = 5.0
    }

    @Published private(set) var state: State = .idle
    /// When the current turn runs out.
    @Published private(set) var turnDeadline: Date?

    /// Called for every match update that came from the other device.
    var onRemoteMatch: ((Match) -> Void)?
    /// Called when the local player has run out of time.
    var onTurnExpired: (() -> Void)?

    private(set) var mySide: Side = .one
    private(set) var latest: Match?

    private let transport: MatchTransport
    private let timing: Timing
    private let myID = UUID ().uuidString
    /// Rooms whose host never answered. Not tried again this session.
    private var deadRooms: Set<String> = []
    private var myRoom: Room?
    private var roomID: String?
    private var waitTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?
    private var clockTurn = ""
    /// Changes whenever a search starts or stops, so late callbacks can be ignored.
    private var attempt = 0

    init (transport: MatchTransport, timing: Timing = Timing ()) {
        self.transport = transport
        self.timing = timing
    }

    // MARK: Matchmaking

    func findMatch () {
        reset ()
        state = .searching
        search ()
    }

    func hostPrivate () {
        reset ()
        // No 0/O or 1/I/L: codes get read out loud.
        let code = String ((0..<5).map { _ in "ABCDEFGHJKMNPQRSTUVWXYZ23456789".randomElement ()! })
        state = .hosting (code: code)
        host (Room (id: code, version: Match.version, isPrivate: true, createdAt: Date ().timeIntervalSince1970))
    }

    func joinPrivate (code: String) {
        reset ()
        let id = String (code.uppercased ().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
        guard id.count == 5 else { state = .failed ("Codes have 5 letters or numbers."); return }
        state = .joining
        claim (id, orElse: { [weak self] in
            self?.state = .failed ("No game found with code \(id). Check the code and that your friend is still waiting.")
        })
    }

    /// Stops searching or waiting. Does nothing to a match in progress.
    func cancelSearch () {
        guard latest == nil else { return }
        reset ()
    }

    private func reset () {
        attempt += 1
        waitTask?.cancel ()
        clockTask?.cancel ()
        turnDeadline = nil
        clockTurn = ""
        closeMyRoom ()
        if let roomID {
            transport.stopObservingMatch (roomID)
            transport.disarmForfeit (room: roomID)
        }
        roomID = nil
        latest = nil
        state = .idle
    }

    private func search () {
        let attempt = attempt
        transport.fetchRooms { [weak self] result in
            guard let self, attempt == self.attempt else { return }
            switch result {
            case .failure (let error):
                self.state = .failed (error.localizedDescription)
            case .success (let rooms):
                if let room = self.bestRoom (in: rooms) {
                    self.claim (room.id, orElse: { [weak self] in
                        self?.deadRooms.insert (room.id)
                        self?.search ()
                    })
                } else if self.myRoom == nil {
                    self.host (Room (id: UUID ().uuidString, version: Match.version, isPrivate: false, createdAt: Date ().timeIntervalSince1970))
                } else {
                    self.rescanLater ()
                }
            }
        }
    }

    private func bestRoom (in rooms: [Room]) -> Room? {
        rooms.filter { room in
            guard room.version == Match.version, !room.isPrivate, room.guest == nil,
                  !deadRooms.contains (room.id), room.id != myRoom?.id else { return false }
            // Two people who search at the same moment both end up hosting. Only the
            // newer host moves, so they can't swap places forever.
            guard let mine = myRoom else { return true }
            return (room.createdAt, room.id) < (mine.createdAt, mine.id)
        }.min { $0.createdAt < $1.createdAt }
    }

    private func rescanLater () {
        after (timing.rescan) { $0.search () }
    }

    // MARK: Hosting

    private func host (_ room: Room) {
        let attempt = attempt
        myRoom = room
        transport.createRoom (room) { [weak self] error in
            guard let self, attempt == self.attempt, self.myRoom == room else { return }
            if let error { self.myRoom = nil; self.state = .failed (error.localizedDescription); return }
            self.transport.observeRoom (room.id) { [weak self] current in
                guard let self, attempt == self.attempt, self.myRoom?.id == room.id else { return }
                if let current {
                    if current.guest != nil { self.beginAsHost (room) }
                } else {
                    // Version 2 of the app joins by deleting the room. It can't play by
                    // these rules, so put up a new room and keep waiting.
                    self.closeMyRoom ()
                    self.host (Room (id: room.isPrivate ? room.id : UUID ().uuidString, version: room.version,
                                     isPrivate: room.isPrivate, createdAt: room.createdAt))
                }
            }
            if !room.isPrivate { self.rescanLater () }
        }
    }

    private func closeMyRoom () {
        guard let room = myRoom else { return }
        myRoom = nil
        transport.stopObservingRoom (room.id)
        transport.removeRoom (room.id)
    }

    private func beginAsHost (_ room: Room) {
        waitTask?.cancel ()
        closeMyRoom ()
        let match = Match (first: Bool.random () ? .one : .two)
        transport.publish (match, room: room.id)
        begin (match, room: room.id, side: .one)
    }

    // MARK: Joining

    private func claim (_ id: String, orElse giveUp: @escaping @MainActor () -> Void) {
        let attempt = attempt
        transport.claimRoom (id, guest: myID) { [weak self] claimed in
            guard let self, attempt == self.attempt else { return }
            guard claimed else { giveUp (); return }
            // If someone just claimed *our* room they'll time out and search again.
            self.closeMyRoom ()
            self.transport.observeMatch (id) { [weak self] match in
                guard let self, attempt == self.attempt, self.latest == nil else { return }
                self.waitTask?.cancel ()
                self.begin (match, room: id, side: .two)
            }
            self.after (self.timing.hostReply) {
                $0.transport.stopObservingMatch (id)
                $0.transport.removeRoom (id)
                giveUp ()
            }
        }
    }

    // MARK: Playing

    private func begin (_ match: Match, room: String, side: Side) {
        attempt += 1
        roomID = room
        mySide = side
        latest = match
        transport.stopObservingMatch (room)
        transport.armForfeit (side, room: room)
        state = .matched
        restartClock ()

        transport.observeMatch (room) { [weak self] match in
            guard let self, self.roomID == room, let latest = self.latest,
                  latest.winner == nil, match.sequence > latest.sequence else { return }
            self.receive (match)
        }
        transport.observeForfeit (room) { [weak self] side in
            guard let self, self.roomID == room, var match = self.latest, match.winner == nil else { return }
            match.forfeit (by: side)
            self.receive (match)
        }
    }

    private func receive (_ match: Match) {
        latest = match
        settle ()
        onRemoteMatch? (match)
    }

    /// Publishes the result of a local action.
    func send (_ match: Match) {
        guard let roomID else { return }
        latest = match
        transport.publish (match, room: roomID)
        settle ()
    }

    private func settle () {
        if latest?.winner != nil {
            clockTask?.cancel ()
            turnDeadline = nil
            if let roomID { transport.disarmForfeit (room: roomID) }
        } else {
            restartClock ()
        }
    }

    /// Leaves the match, forfeiting if it isn't over.
    func leave () {
        guard let id = roomID, let match = latest else { cancelSearch (); return }
        if match.winner == nil { transport.setForfeit (mySide, room: id) }
        let transport = transport, delay = timing.cleanup, finished = match.winner != nil
        reset ()
        // Give the other device time to read the ending before deleting it. After a
        // forfeit the opponent does the deleting when they leave.
        if finished {
            Task { @MainActor in
                try? await Task.sleep (for: .seconds (delay))
                transport.removeMatch (id)
            }
        }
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
        let seconds = mine ? timing.turn : timing.turn + timing.grace
        clockTask = Task { [weak self] in
            try? await Task.sleep (for: .seconds (seconds))
            guard !Task.isCancelled, let self, let roomID = self.roomID else { return }
            if mine { self.onTurnExpired? () }
            else    { self.transport.setForfeit (self.mySide.other, room: roomID) }
        }
    }

    private func after (_ seconds: Double, _ work: @escaping @MainActor (MultiplayerManager) -> Void) {
        let attempt = attempt
        waitTask?.cancel ()
        waitTask = Task { [weak self] in
            try? await Task.sleep (for: .seconds (seconds))
            guard !Task.isCancelled, let self, attempt == self.attempt else { return }
            work (self)
        }
    }
}
