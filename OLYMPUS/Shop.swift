import Foundation

// MARK: - Shop

/// What can be bought, and when it is offered. `Store` talks to the App Store.
/// Nothing here is ever a card, a rank, or a surprise.
nonisolated enum Shop {
    static let boosters = "emre.OLYMPUS.boosters3"
    static let blessing = "emre.OLYMPUS.blessing"
    static let patron = "emre.OLYMPUS.patron"
    static let underworld = "emre.OLYMPUS.looks.underworld", sea = "emre.OLYMPUS.looks.sea", golden = "emre.OLYMPUS.looks.golden"

    static let looks = [underworld, sea, golden]
    static let all = [boosters, blessing] + looks + [patron]
    static let boostersPerOrder = 3

    /// The Patron owns everything that is bought once.
    static func expand (_ bought: Set<String>) -> Set<String> {
        bought.contains (patron) ? bought.union ([blessing] + looks) : bought
    }

    /// What to show this player. Never something they already have or that would do nothing for them.
    static func offers (bought: Set<String>, level: Int) -> [String] {
        let owned = expand (bought)
        return all.filter { id in
            switch id {
            case boosters: return level < XP.maxLevel && !owned.contains (blessing)
            // Buying the bundle after one of its parts would mean paying twice.
            case patron:   return owned.isDisjoint (with: [blessing] + looks)
            default:       return !owned.contains (id)
            }
        }
    }
}
