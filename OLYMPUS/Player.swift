import Foundation
import Combine

// MARK: - CloudStore

/// The part of iCloud's key-value storage the game uses, so tests can stand in for it.
protocol CloudStore: AnyObject {
    func data (forKey key: String) -> Data?
    func set (_ value: Any?, forKey key: String)
    @discardableResult func synchronize () -> Bool
}

extension NSUbiquitousKeyValueStore: CloudStore {}

// MARK: - Outcome

/// How a finished match went.
nonisolated struct Outcome {
    var won: Bool
    var xp: Int
    var opponent = XP.Opponent.mortal
    var labour: Labour?
    /// The stars earned in this match, if it was a Labour.
    var stars = 0
    /// The XP is a Labour's one-time prize.
    var isPrize = false
    /// The opponent's league, if the match counts for the league.
    var rival: League?
    /// There was a pig on the player's side at the end.
    var hasPig = false
}

// MARK: - Player

/// The person playing: their saved progress, decks and looks. Saved on the device and
/// shared between their devices through their own iCloud account.
final class Player: ObservableObject {
    static let shared = Player.standard ()

    /// Choices that stay on this device.
    private struct Local: Codable {
        var streak = 0, deck = 0, looks: [String: String] = [:]
        /// What the App Store last said this player owns, so it works offline.
        var purchases: Set<String>?
        /// A match that counts has started and not finished.
        var isRanked: Bool?
    }

    @Published private(set) var profile = Profile ()
    @Published private var local = Local ()

    private let defaults: UserDefaults?
    private let cloud: CloudStore?
    private let device: String
    private var observer: NSObjectProtocol?

    // MARK: Lifecycle

    /// Without `defaults`, nothing is saved.
    init (defaults: UserDefaults?, cloud: CloudStore?) {
        self.defaults = defaults
        self.cloud = cloud
        device = defaults?.string (forKey: "device") ?? UUID ().uuidString
        defaults?.set (device, forKey: "device")
        if let data = defaults?.data (forKey: "local"), let saved = try? JSONDecoder ().decode (Local.self, from: data) { local = saved }
        if let data = defaults?.data (forKey: "profile"), let saved = try? JSONDecoder ().decode (Profile.self, from: data) { profile = saved }
        else { bringOldRecord () }
        // The app was closed during a match that counts. The opponent has won it.
        if local.isRanked == true { _ = finish (Outcome (won: false, xp: 0, opponent: .online, rival: .bronze)) }
        guard let cloud else { return }
        observer = NotificationCenter.default.addObserver (
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync () }
            }
        cloud.synchronize ()
        sync ()
    }

    /// Cleaning up on the main actor, the compiler's default here, can crash on iOS 26.3.
    nonisolated deinit {}

    private static func standard () -> Player {
        #if DEBUG
        // Screen tests start from a known amount of XP and save nothing.
        if let xp = UserDefaults.standard.string (forKey: "testXP").flatMap (Int.init) {
            let player = Player (defaults: nil, cloud: nil)
            player.profile.add (xp, to: .xp, device: player.device)
            if xp > 0 {
                player.profile.add (18, to: .wins, device: player.device)
                player.profile.add (5, to: .losses, device: player.device)
                player.profile.reach (streak: 6)
                player.local.streak = 4
                for labour in Labour.all.prefix (UserDefaults.standard.integer (forKey: "testLabours")) { _ = player.profile.win (labour, stars: labour.id % 3 == 0 ? 3 : 7) }
                if UserDefaults.standard.bool (forKey: "testBoost") { player.useBooster () }
                for _ in 0..<UserDefaults.standard.integer (forKey: "testRanked") { _ = player.profile.rank (won: true, against: .bronze, device: player.device) }
            }
            return player
        }
        #endif
        return Player (defaults: .standard, cloud: NSUbiquitousKeyValueStore.default)
    }

    /// Versions before 4.0 only kept a record. Each win from then is worth a win against
    /// the Mortal, up to level 10.
    private func bringOldRecord () {
        guard let defaults else { return }
        let wins = defaults.integer (forKey: "stats.wins")
        profile.add (wins, to: .wins, device: device)
        profile.add (defaults.integer (forKey: "stats.losses"), to: .losses, device: device)
        profile.add (min (wins * 40, XP.total (for: 10)), to: .xp, device: device)
        profile.reach (streak: defaults.integer (forKey: "stats.bestStreak"))
        local.streak = defaults.integer (forKey: "stats.streak")
        save ()
    }

    // MARK: Saving

    private func save () {
        saveLocally ()
        sync ()
    }

    private func saveLocally () {
        guard let defaults else { return }
        if let data = try? JSONEncoder ().encode (profile) { defaults.set (data, forKey: "profile") }
        if let data = try? JSONEncoder ().encode (local) { defaults.set (data, forKey: "local") }
    }

    /// Takes in what iCloud has, then sends back anything it is missing.
    private func sync () {
        guard let cloud else { return }
        var remote = Profile ()
        if let data = cloud.data (forKey: "profile") {
            // Unreadable data may come from a newer version of the app. Leave it alone.
            guard let saved = try? JSONDecoder ().decode (Profile.self, from: data) else { return }
            remote = saved
        }
        let merged = profile.merged (with: remote)
        if merged != profile { profile = merged; saveLocally () }
        if merged != remote, let data = try? JSONEncoder ().encode (merged) { cloud.set (data, forKey: "profile") }
    }

    // MARK: Matches

    var streak: Int { local.streak }
    var played: Int { profile [.wins] + profile [.losses] }

    /// Call when a match that counts begins, so that closing the app doesn't avoid a loss.
    func startRanked () { local.isRanked = true; save () }

    func finishGuide () {
        guard profile [.guided] == 0 else { return }
        profile.add (1, to: .guided, device: device)
        save ()
    }

    func finish (_ outcome: Outcome) -> Gain {
        let before = profile, won = outcome.won, labour = outcome.labour
        var prizes: [Reward] = []
        if let labour, won { prizes = profile.win (labour, stars: outcome.stars) }
        let gained = profile.finish (won: won, xp: outcome.xp, isPrize: outcome.isPrize, isBlessed: hasBlessing, device: device)
        let points = outcome.rival.map { profile.rank (won: won, against: $0, device: device) }
        local.isRanked = nil
        if won {
            var counters: [Profile.Counter] = []
            switch outcome.opponent {
            case .hero where labour == nil: counters.append (.beatHero)
            case .god:    counters.append (.beatGod)
            case .online: counters.append (.onlineWins)
            default: break
            }
            if deck.id != Deck.starter.id && Set (deck.cards) != Set (Deck.starter.cards) { counters.append (.deckWins) }
            if outcome.hasPig { counters.append (.pigWins) }
            for counter in counters { profile.add (1, to: counter, device: device) }
        }
        local.streak = won ? local.streak + 1 : 0
        profile.reach (streak: local.streak)
        save ()
        return Gain (xp: gained, from: before.level, to: profile.level, laurels: profile.laurels - before.laurels, prizes: prizes,
                     multiplier: outcome.xp > 0 ? gained / outcome.xp : 1, points: points,
                     league: profile.league > before.league ? profile.league : nil,
                     achievements: Achievement.all.filter { !$0.isDone (before) && $0.isDone (profile) })
    }

    func useBooster () {
        if profile.useBooster (device: device) { save () }
    }

    // MARK: Decks

    /// The player's own decks. A deleted deck stays in the profile with no name, so that
    /// another device can't bring it back.
    var decks: [Deck] { profile.decks.filter { !$0.name.isEmpty } }

    /// The chosen deck, or the starter deck if that one can't be played.
    var deck: Deck { decks.first { $0.id == local.deck && $0.problem (owned: profile.ownedCards) == nil } ?? .starter }

    func choose (_ deck: Deck) { local.deck = deck.id; save () }

    func save (_ deck: Deck) {
        var deck = deck
        deck.edited = .now
        profile.save (deck)
        save ()
    }

    func delete (_ deck: Deck) { save (Deck (id: deck.id, name: "", cards: [])) }

    /// Starts a new deck as a copy of the current one, or returns `nil` if all slots are full.
    func newDeck () -> Deck? {
        guard let id = (1...Deck.slots).first (where: { id in !decks.contains { $0.id == id } }) else { return nil }
        let new = Deck (id: id, name: "Deck \(id)", cards: deck.cards)
        save (new)
        return new
    }

    // MARK: Purchases

    var purchases: Set<String> { Shop.expand (local.purchases ?? []) }
    var hasBlessing: Bool { purchases.contains (Shop.blessing) }

    func setPurchases (_ ids: Set<String>) {
        guard ids != local.purchases ?? [] else { return }
        local.purchases = ids
        save ()
    }

    func addBoosters (order: String) { profile.addBoosters (order: order); save () }

    // MARK: Looks

    func owns (_ look: Look) -> Bool { look.product.map (purchases.contains) ?? profile.owns (look) }

    func look (_ kind: Look.Kind) -> Look {
        guard let look = local.looks [kind.rawValue].flatMap (Look.named), owns (look) else { return .standard (kind) }
        return look
    }

    func choose (_ look: Look) {
        guard owns (look) else { return }
        local.looks [look.kind.rawValue] = look.id
        save ()
    }
}
