import Foundation

// MARK: - League

/// How far a player has climbed by winning online matches against strangers.
nonisolated enum League: Int, CaseIterable, Comparable {
    case bronze, silver, gold, hero, titan, olympian

    static let loss = 15

    var name: String { ["Bronze", "Silver", "Gold", "Hero", "Titan", "Olympian"] [rawValue] }
    /// The points needed to reach it.
    var points: Int { [0, 100, 250, 450, 700, 1_000] [rawValue] }
    var next: League? { League (rawValue: rawValue + 1) }

    static func at (_ points: Int) -> League { allCases.last { $0.points <= points } ?? .bronze }
    static func < (a: League, b: League) -> Bool { a.rawValue < b.rawValue }

    /// Points for beating someone in league `other`.
    func reward (against other: League) -> Int { other > self ? 40 : (other < self ? 20 : 30) }
}

// MARK: - Achievement

nonisolated struct Achievement: Identifiable, Equatable {
    let id: String
    let name: String
    /// What to do, for a player who hasn't done it yet.
    let task: String
    let goal: Int
    /// Game Center points. All of them add up to 1,000.
    let points: Int
    /// A sprite that stands for it.
    let picture: String
    let count: (Profile) -> Int

    var gameCenterID: String { "olympus." + id }

    func value (_ profile: Profile) -> Int { min (goal, count (profile)) }
    func isDone (_ profile: Profile) -> Bool { count (profile) >= goal }
    static func == (a: Achievement, b: Achievement) -> Bool { a.id == b.id }

    static let all: [Achievement] = [
        Achievement (id: "first_win",   name: "First Blood",         task: "Win a match",                   goal: 1,   points: 10,  picture: "perseus")        { $0 [.wins] },
        Achievement (id: "guided",      name: "Student of Odysseus", task: "Finish the guided match",       goal: 1,   points: 10,  picture: "odysseus")       { $0 [.guided] },
        Achievement (id: "beat_hero",   name: "Hero Slayer",         task: "Beat the Hero",                 goal: 1,   points: 20,  picture: "heracles")       { $0 [.beatHero] },
        Achievement (id: "beat_god",    name: "Godslayer",           task: "Beat the God",                  goal: 1,   points: 50,  picture: "zeus")           { $0 [.beatGod] },
        Achievement (id: "streak_5",    name: "Unstoppable",         task: "Win 5 matches in a row",        goal: 5,   points: 50,  picture: "achilles")       { $0.bestStreak },
        Achievement (id: "wins_50",     name: "Veteran",             task: "Win 50 matches",                goal: 50,  points: 60,  picture: "ajax")           { $0 [.wins] },
        Achievement (id: "wins_200",    name: "Legend",              task: "Win 200 matches",               goal: 200, points: 100, picture: "ares")           { $0 [.wins] },
        Achievement (id: "labour_1",    name: "First Labour",        task: "Finish a Labour",               goal: 1,   points: 20,  picture: "nemean_lion")    { $0.laboursWon },
        Achievement (id: "labour_6",    name: "Halfway to Glory",    task: "Finish 6 Labours",              goal: 6,   points: 60,  picture: "birds")          { $0.laboursWon },
        Achievement (id: "labour_12",   name: "The Twelve Labours",  task: "Finish all 12 Labours",         goal: 12,  points: 100, picture: "cerberus")       { $0.laboursWon },
        Achievement (id: "stars_36",    name: "Perfect Hero",        task: "Earn all 36 stars",             goal: 36,  points: 100, picture: "spell_apple")    { $0.stars },
        Achievement (id: "own_deck",    name: "Deck Builder",        task: "Win with a deck you built",     goal: 1,   points: 20,  picture: "hephaestus")     { $0 [.deckWins] },
        Achievement (id: "cards_50",    name: "Collector",           task: "Own 50 cards",                  goal: 50,  points: 80,  picture: "spell_oracle")   { $0.ownedCards.count },
        Achievement (id: "cards_70",    name: "The Whole Pantheon",  task: "Own all 70 cards",              goal: 70,  points: 100, picture: "athena")         { $0.ownedCards.count },
        Achievement (id: "online_win",  name: "Challenger",          task: "Win an online match",           goal: 1,   points: 40,  picture: "hermes")         { $0 [.onlineWins] },
        Achievement (id: "olympian",    name: "Olympian",            task: "Reach the Olympian league",     goal: 1,   points: 100, picture: "apollo")         { $0.league == .olympian ? 1 : 0 },
        Achievement (id: "pig",         name: "Circe's Pet",         task: "Win with a pig on your side of the board", goal: 1, points: 80, picture: "pig")   { $0 [.pigWins] },
    ]
}
