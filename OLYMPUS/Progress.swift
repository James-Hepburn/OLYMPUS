import Foundation

// What a player has earned, and the rules for earning it. No UI, storage or networking.

// MARK: - XP

nonisolated enum XP {
    static let maxLevel = 40
    /// After the last level, every so many XP adds a laurel.
    static let laurel = 500

    /// XP needed to go from `level` to the next one.
    static func needed (from level: Int) -> Int { 80 + 8 * level }

    /// Total XP at which `level` is reached.
    static func total (for level: Int) -> Int { (1..<max (1, level)).reduce (0) { $0 + needed (from: $1) } }

    static func level (for xp: Int) -> Int {
        var level = 1, left = xp
        while level < maxLevel && left >= needed (from: level) { left -= needed (from: level); level += 1 }
        return level
    }

    enum Opponent { case mortal, hero, god, online }

    /// XP for a finished match, before boosters.
    /// - Parameters:
    ///   - forfeited: someone quit. Losing that way gives nothing, and winning that way
    ///     only counts after four turns, so nobody can farm it.
    static func reward (won: Bool, against opponent: Opponent, turns: Int, forfeited: Bool) -> Int {
        if forfeited && (!won || turns < 4) { return 0 }
        switch opponent {
        case .mortal: return won ? 40 : 25
        case .hero:   return won ? 60 : 25
        case .god:    return won ? 90 : 25
        case .online: return won ? 100 : 40
        }
    }
}

// MARK: - Looks

/// Something that changes how the game looks and nothing else.
nonisolated struct Look: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Codable { case back, board, frame }
    let id: String
    let kind: Kind
    let name: String
    /// How to get it, for the ones a player doesn't have.
    let source: String
    /// Stars from the Labours needed for it, if that is how it's earned.
    var stars = 0
    /// The shop's product it comes with, if it's sold.
    var product: String?

    static let all: [Look] = [
        Look (id: "back_classic",   kind: .back,  name: "Classic",         source: ""),
        Look (id: "back_laurel",    kind: .back,  name: "Laurel",          source: "Reach level 10"),
        Look (id: "back_nemea",     kind: .back,  name: "Lion Pelt",       source: "Earn 12 stars", stars: 12),
        Look (id: "board_bg",       kind: .board, name: "Temple at Dusk",  source: ""),
        Look (id: "board_marble",   kind: .board, name: "Marble Hall",     source: "Reach level 20"),
        Look (id: "board_summit",   kind: .board, name: "Summit",          source: "Reach level 40"),
        Look (id: "board_garden",   kind: .board, name: "Golden Garden",   source: "Earn 24 stars", stars: 24),
        Look (id: "frame_classic",  kind: .frame, name: "Classic",         source: ""),
        Look (id: "frame_heroic",   kind: .frame, name: "Heroic Gold",     source: "Reach level 30"),
    ] + [(Shop.underworld, "underworld", "Underworld"), (Shop.sea, "sea", "Sunken Temple"), (Shop.golden, "golden", "Golden Age")].flatMap { product, id, name in
        Kind.allCases.map { Look (id: "\($0.rawValue)_\(id)", kind: $0, name: name, source: "In the shop", product: product) }
    }
    static func named (_ id: String) -> Look? { all.first { $0.id == id } }
    /// What everyone starts with, and falls back to.
    static func standard (_ kind: Kind) -> Look { all.first { $0.kind == kind }! }
}

// MARK: - Rewards

nonisolated enum Reward: Equatable {
    case card (String)
    case look (String)
    case title (String)

    /// What reaching `level` gives. Every fifth level also gives a booster.
    static func at (_ level: Int) -> Reward? { byLevel [level] }
    static func givesBooster (_ level: Int) -> Bool { level % 5 == 0 && level > 0 }

    private static let extras: [Int: Reward] = [
        5: .title ("Initiate"), 10: .look ("back_laurel"), 15: .title ("Spartan"), 20: .look ("board_marble"), 25: .title ("Argonaut"),
        30: .look ("frame_heroic"), 33: .title ("Demigod"), 35: .title ("Titan"), 40: .look ("board_summit"),
    ]
    /// Cheap, simple cards first, and something special every few levels.
    private static let cards = [
        "Centaur", "Atalanta", "Hermes",
        "Hector", "Shade", "Siren", "Artemis",
        "Pegasus", "Theseus", "Ajax", "Chimera",
        "Griffin", "Whirlpool", "Hera", "Charon",
        "Triton", "Orpheus", "Dionysus", "Sphinx",
        "River Styx", "Cetus", "Fury", "Aphrodite",
        "Jason", "Scylla",
        "Persephone", "Echidna", "Hephaestus", "Charybdis", "Thanatos",
    ]
    private static let byLevel: [Int: Reward] = {
        var rewards = extras, next = cards.makeIterator ()
        for level in 2...XP.maxLevel where rewards [level] == nil { rewards [level] = next.next ().map (Reward.card) }
        return rewards
    }()
}

/// What a finished match gave.
nonisolated struct Gain: Equatable {
    var xp: Int
    var from: Int
    var to: Int
    var laurels: Int
    /// The Labour's card and any looks its stars earned.
    var prizes: [Reward] = []
    /// 2 with a booster or the Blessing, 3 with both.
    var multiplier = 1
    /// League points gained or lost, in matches that count.
    var points: Int?
    /// A league reached for the first time.
    var league: League?
    var achievements: [Achievement] = []

    private var levels: [Int] { to > from ? Array (from + 1...to) : [] }
    var rewards: [Reward] { prizes + levels.compactMap (Reward.at) }
    var boosters: Int { levels.filter (Reward.givesBooster).count }
}

// MARK: - Deck

nonisolated struct Deck: Codable, Hashable, Identifiable {
    static let size = 28, maxGods = 6, slots = 5

    var id: Int
    var name: String
    var cards: [String]
    /// When it was last changed. The newer copy wins when devices disagree.
    var edited = Date.distantPast

    static let starter = Deck (id: 0, name: "Starter", cards: Card.starterCards.map (\.name))

    static func gods (in cards: [String]) -> Int { cards.filter { Card.named ($0)?.type == .god }.count }

    /// Why this deck can't be played, or `nil` if it can.
    func problem (owned: Set<String>) -> String? {
        if cards.count != Set (cards).count || !Set (cards).isSubset (of: owned) { return "It has cards you don't own." }
        if Deck.gods (in: cards) > Deck.maxGods { return "At most \(Deck.maxGods) gods." }
        if cards.count < Deck.size { return "Add \(Deck.size - cards.count) more." }
        return cards.count > Deck.size ? "Remove \(cards.count - Deck.size)." : nil
    }

    /// Fills the empty places with random owned cards, keeping the mana curve sensible.
    mutating func fill (from owned: Set<String>) {
        var pool = Card.allCards.filter { owned.contains ($0.name) && !cards.contains ($0.name) }.shuffled ()
        while cards.count < Deck.size, !pool.isEmpty {
            let costs = cards.compactMap { Card.named ($0)?.manaCost }
            // Aim for 9 cards up to 2 mana, 14 from 3 to 5, and 5 above.
            func room (_ cost: Int) -> Bool {
                cost <= 2 ? costs.filter { $0 <= 2 }.count < 9 : (cost <= 5 ? costs.filter { (3...5).contains ($0) }.count < 14 : costs.filter { $0 > 5 }.count < 5)
            }
            let full = Deck.gods (in: cards) >= Deck.maxGods
            pool.removeAll { full && $0.type == .god }
            guard let i = pool.firstIndex (where: { room ($0.manaCost) }) ?? pool.indices.first else { return }
            cards.append (pool.remove (at: i).name)
        }
    }

    /// The cards, shuffled and ready to play. Anything invalid becomes the starter deck,
    /// so a bad deck from another device can't break a match.
    static func deal (_ names: [String]) -> [Card] {
        let deck = Deck (id: 0, name: "", cards: names)
        guard deck.problem (owned: Set (Card.allCards.map (\.name))) == nil else { return Card.newDeck () }
        return Card.newDeck (names.compactMap (Card.named))
    }

    /// An opponent's deck. The Mortal always uses the starter deck. The others also use
    /// cards the player will earn soon, as a preview.
    static func opponent (_ difficulty: Difficulty, playerLevel: Int) -> [String] {
        guard difficulty != .mortal else { return starter.cards }
        let pool = Set (starter.cards + (2...(playerLevel + 5)).compactMap { if case .card (let name)? = Reward.at ($0) { return name }; return nil })
        var deck = Deck (id: 0, name: "", cards: [])
        deck.fill (from: pool)
        return deck.cards
    }
}

// MARK: - Profile

/// Everything saved about a player. Two copies from different devices can always be
/// merged without losing anything.
nonisolated struct Profile: Codable, Equatable {

    /// Numbers that only go up. Each device counts its own part, so matches played on two
    /// devices add up instead of overwriting each other.
    enum Counter: String, Codable { 
        case xp, wins, losses, boostersUsed, boostedWins, leagueWon, leagueLost
        case guided, beatHero, beatGod, onlineWins, deckWins, pigWins
    }

    static let winsPerBooster = 5

    private var counts: [String: [String: Int]] = [:]
    private(set) var bestStreak = 0
    /// The stars of each Labour won, one bit for each star. The keys are the Labours' numbers.
    private var labours: [String: Int] = [:]
    /// The best league ever reached. Players never drop out of it.
    private var bestLeague = 0
    /// Orders of boosters from the shop, by transaction, so none counts twice.
    private var boosterOrders: Set<String> = []
    private(set) var decks: [Deck] = []

    init () {}

    /// Missing parts are fine, so a later version can add some and still read this one's data.
    init (from decoder: Decoder) throws {
        let c = try decoder.container (keyedBy: CodingKeys.self)
        counts = try c.decodeIfPresent ([String: [String: Int]].self, forKey: .counts) ?? [:]
        bestStreak = try c.decodeIfPresent (Int.self, forKey: .bestStreak) ?? 0
        labours = try c.decodeIfPresent ([String: Int].self, forKey: .labours) ?? [:]
        bestLeague = try c.decodeIfPresent (Int.self, forKey: .bestLeague) ?? 0
        boosterOrders = try c.decodeIfPresent (Set<String>.self, forKey: .boosterOrders) ?? []
        decks = try c.decodeIfPresent ([Deck].self, forKey: .decks) ?? []
    }

    // MARK: Counting

    subscript (counter: Counter) -> Int { (counts [counter.rawValue] ?? [:]).values.reduce (0, +) }

    mutating func add (_ amount: Int, to counter: Counter, device: String) {
        counts [counter.rawValue, default: [:]] [device, default: 0] += max (0, amount)
    }

    mutating func reach (streak: Int) { bestStreak = max (bestStreak, streak) }

    func merged (with other: Profile) -> Profile {
        var all = self
        all.counts.merge (other.counts) { $0.merging ($1, uniquingKeysWith: max) }
        all.bestStreak = max (bestStreak, other.bestStreak)
        all.labours.merge (other.labours, uniquingKeysWith: |)
        all.bestLeague = max (bestLeague, other.bestLeague)
        all.boosterOrders.formUnion (other.boosterOrders)
        for deck in other.decks { all.save (deck) }
        return all
    }

    // MARK: Levels

    var xp: Int { self [.xp] }
    var level: Int { XP.level (for: xp) }
    var laurels: Int { max (0, xp - XP.total (for: XP.maxLevel)) / XP.laurel }

    /// XP into the current level, and the size of it.
    var step: (done: Int, of: Int) {
        let past = xp - XP.total (for: level)
        return level < XP.maxLevel ? (past, XP.needed (from: level)) : (past % XP.laurel, XP.laurel)
    }

    private var rewards: [Reward] { level < 2 ? [] : (2...level).compactMap (Reward.at) }

    /// The most recent title earned.
    var title: String { rewards.reversed ().lazy.compactMap { if case .title (let name) = $0 { return name }; return nil }.first ?? "Mortal" }

    var ownedCards: Set<String> {
        Set (Card.starterCards.map (\.name)).union (Labour.all.filter { stars (of: $0) > 0 }.map (\.card.name)).union (rewards.compactMap { if case .card (let name) = $0 { return name }; return nil })
    }

    func owns (_ look: Look) -> Bool {
        look.source.isEmpty || (look.stars > 0 && stars >= look.stars) || rewards.contains (.look (look.id))
    }

    // MARK: Labours

    func stars (of labour: Labour) -> Int { labours ["\(labour.id)"] ?? 0 }
    var stars: Int { labours.values.reduce (0) { $0 + $1.nonzeroBitCount } }
    /// How many have been won, in order.
    var laboursWon: Int { Labour.all.prefix { stars (of: $0) > 0 }.count }
    func isOpen (_ labour: Labour) -> Bool { labour.id <= laboursWon + 1 }

    /// Adds the stars from a win, and returns what they earned.
    mutating func win (_ labour: Labour, stars new: Int) -> [Reward] {
        let before = self
        labours ["\(labour.id)", default: 0] |= new
        return (before.stars (of: labour) == 0 ? [.card (labour.card.name)] : [])
            + Look.all.filter { $0.stars > 0 && !before.owns ($0) && owns ($0) }.map { .look ($0.id) }
    }

    // MARK: Boosters

    var boosters: Int { max (0, (level < 2 ? 0 : (2...level).filter (Reward.givesBooster).count) + boosterOrders.count * Shop.boostersPerOrder - self [.boostersUsed]) }
    /// Wins left that give extra XP.
    var boostedWinsLeft: Int { max (0, self [.boostersUsed] * Profile.winsPerBooster - self [.boostedWins]) }

    mutating func useBooster (device: String) -> Bool {
        guard boosters > 0, boostedWinsLeft == 0 else { return false }
        add (1, to: .boostersUsed, device: device)
        return true
    }

    mutating func addBoosters (order: String) { boosterOrders.insert (order) }

    /// Records a finished match and returns the XP it gave.
    /// - Parameters:
    ///   - isPrize: a Labour's one-time XP, which nothing multiplies.
    ///   - isBlessed: the player owns the Blessing of Athena.
    mutating func finish (won: Bool, xp base: Int, isPrize: Bool = false, isBlessed: Bool = false, device: String) -> Int {
        add (1, to: won ? .wins : .losses, device: device)
        var multiplier = isBlessed ? 2 : 1
        if isPrize { multiplier = 1 }
        else if won && base > 0 && boostedWinsLeft > 0 {
            add (1, to: .boostedWins, device: device)
            multiplier += 1
        }
        add (base * multiplier, to: .xp, device: device)
        return base * multiplier
    }

    // MARK: League

    var leaguePoints: Int { max (self [.leagueWon] - self [.leagueLost], League (rawValue: bestLeague)?.points ?? 0) }
    var league: League { League.at (leaguePoints) }

    /// Records a match that counts and returns the change in points.
    mutating func rank (won: Bool, against other: League, device: String) -> Int {
        let before = leaguePoints
        if won { add (league.reward (against: other), to: .leagueWon, device: device) }
        else { add (min (League.loss, before - league.points), to: .leagueLost, device: device) }
        bestLeague = max (bestLeague, league.rawValue)
        return leaguePoints - before
    }

    // MARK: Decks

    /// Adds or replaces a deck. An older copy never replaces a newer one.
    mutating func save (_ deck: Deck) {
        guard let i = decks.firstIndex (where: { $0.id == deck.id }) else {
            decks = (decks + [deck]).sorted { $0.id < $1.id }
            return
        }
        // Ties are settled the same way on every device.
        let old = decks [i]
        if (deck.edited, deck.name, deck.cards.joined ()) > (old.edited, old.name, old.cards.joined ()) { decks [i] = deck }
    }
}
