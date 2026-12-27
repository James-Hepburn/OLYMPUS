import Foundation

// MARK: - PlayerStats

/// The player's record, kept on the device.
struct PlayerStats {
    private(set) var wins: Int
    private(set) var losses: Int
    private(set) var streak: Int
    private(set) var bestStreak: Int

    private static let store = UserDefaults.standard

    static var current: PlayerStats {
        PlayerStats (wins: store.integer (forKey: "stats.wins"), losses: store.integer (forKey: "stats.losses"),
                     streak: store.integer (forKey: "stats.streak"), bestStreak: store.integer (forKey: "stats.bestStreak"))
    }

    var played: Int { wins + losses }

    @discardableResult
    static func record (won: Bool) -> PlayerStats {
        var s = current
        if won { s.wins += 1; s.streak += 1 } else { s.losses += 1; s.streak = 0 }
        s.bestStreak = max (s.bestStreak, s.streak)
        store.set (s.wins, forKey: "stats.wins")
        store.set (s.losses, forKey: "stats.losses")
        store.set (s.streak, forKey: "stats.streak")
        store.set (s.bestStreak, forKey: "stats.bestStreak")
        return s
    }
}
