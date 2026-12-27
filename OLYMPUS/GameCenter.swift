import GameKit
import Network
import Combine

// MARK: - GameCenter

/// Signs the player in. Nothing happens until they open online play.
final class GameCenter: ObservableObject {
    static let shared = GameCenter ()

    enum Status: Equatable {
        case checking, signedIn
        case signedOut
        /// Screen Time or an age limit forbids multiplayer.
        case restricted
    }

    @Published private(set) var status: Status = .checking
    private var signInSheet: UIViewController?
    private var hasStarted = false

    nonisolated deinit {}

    func start () {
        guard !hasStarted else { return }
        hasStarted = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] sheet, _ in
            guard let self else { return }
            signInSheet = sheet
            let player = GKLocalPlayer.local
            if player.isAuthenticated { status = player.isMultiplayerGamingRestricted ? .restricted : .signedIn }
            else { status = .signedOut }
        }
        // Without a connection Game Center may never answer.
        Task { [weak self] in
            try? await Task.sleep (for: .seconds (10))
            if let self, status == .checking { status = .signedOut }
        }
    }

    /// Shows Apple's sign-in sheet. Returns `false` if iOS doesn't offer one, which
    /// happens after a player has dismissed it several times.
    func signIn () -> Bool {
        guard let signInSheet, var top = UIApplication.shared.connectedScenes
            .compactMap ({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else { return false }
        while let next = top.presentedViewController { top = next }
        top.present (signInSheet, animated: true)
        return true
    }
}

// MARK: - GameCenterLink

/// `MatchLink` over a Game Center real-time match.
final class GameCenterLink: NSObject, MatchLink {
    var onConnected: (() -> Void)?
    var onDisconnected: (() -> Void)?
    var onData: ((Data) -> Void)?
    var onFailed: ((String) -> Void)?

    private(set) var opponentName: String?
    var isOnline: Bool { network.currentPath.status == .satisfied }

    private let network = NWPathMonitor ()
    private var match: GKMatch?
    private var isSearching = false
    private var isClosed = false

    override init () {
        super.init ()
        network.start (queue: .main)
    }

    nonisolated deinit {}

    func search (group: Int) {
        let request = GKMatchRequest ()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.playerGroup = group
        isSearching = true
        GKMatchmaker.shared ().findMatch (for: request) { [weak self] match, error in
            DispatchQueue.main.async {
                guard let self, !self.isClosed else { match?.disconnect (); return }
                self.isSearching = false
                if let match { self.use (match) } else { self.searchFailed (error, group: group) }
            }
        }
    }

    private func use (_ match: GKMatch) {
        self.match = match
        match.delegate = self
        // The opponent may have connected before there was a delegate to tell.
        if match.expectedPlayerCount == 0, let player = match.players.first { greet (player.displayName) }
    }

    private func greet (_ name: String) {
        opponentName = name
        if let match { GKMatchmaker.shared ().finishMatchmaking (for: match) }
        onConnected? ()
    }

    private func searchFailed (_ error: Error?, group: Int) {
        switch (error as? GKError)?.code {
        case .cancelled: return
        case .notAuthenticated: onFailed? ("Sign in to Game Center to play online.")
        default:
            guard isOnline else { onFailed? ("You're offline. Check your internet connection."); return }
            // Game Center gives up after a while when nobody is around. Keep looking.
            DispatchQueue.main.asyncAfter (deadline: .now () + 3) { [weak self] in
                guard let self, !self.isClosed else { return }
                self.search (group: group)
            }
        }
    }

    func send (_ data: Data) {
        try? match?.sendData (toAllPlayers: data, with: .reliable)
    }

    func close () {
        guard !isClosed else { return }
        isClosed = true
        if isSearching { GKMatchmaker.shared ().cancel () }
        match?.delegate = nil
        match?.disconnect ()
        match = nil
        network.cancel ()
    }
}

extension GameCenterLink: GKMatchDelegate {
    // Game Center doesn't promise which thread these arrive on.
    nonisolated func match (_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        DispatchQueue.main.async { self.onData? (data) }
    }

    nonisolated func match (_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        let name = player.displayName
        DispatchQueue.main.async {
            guard !self.isClosed else { return }
            switch state {
            case .connected:    self.greet (name)
            case .disconnected: self.onDisconnected? ()
            default:            break
            }
        }
    }

    nonisolated func match (_ match: GKMatch, didFailWithError error: Error?) {
        DispatchQueue.main.async { if !self.isClosed { self.onDisconnected? () } }
    }

    nonisolated func match (_ match: GKMatch, shouldReinviteDisconnectedPlayer player: GKPlayer) -> Bool { true }
}
