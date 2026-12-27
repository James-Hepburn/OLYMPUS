import Foundation

// MARK: - CardType
/// Enumerates the four distinct card classifications in OLYMPUS.
///
/// `CardType` is the single source of truth for a card's visual identity and
/// role in gameplay. Every piece of type-dependent UI — border colours, filter
/// tabs, placeholder icons — derives from this enum, ensuring that adding a new
/// card type in the future requires changes in only one place.
///
/// Conforms to `Codable` so that `Card` values (which embed a `CardType`) can
/// be serialised to JSON for Firebase multiplayer sync and local persistence.
/// Conforms to `RawRepresentable` (via `String`) so the encoded value is a
/// human-readable string rather than an opaque integer.
nonisolated enum CardType: String, Codable, CaseIterable {
    case god, hero, monster, spell

    // MARK: Display

    /// A capitalised, human-readable name for the type, used in the card's
    /// type-badge label and the `AllCardsView` filter bar.
    var label: String {
        switch self {
        case .god:     return "God"
        case .hero:    return "Hero"
        case .monster: return "Monster"
        case .spell:   return "Spell"
        }
    }

    // MARK: Visual Identity

    /// A pair of hex colour strings that define the card's border gradient,
    /// running from the primary colour (index 0) to the secondary colour (index 1).
    ///
    /// Using two colours per type allows `LinearGradient` to give each category
    /// a distinctive shimmering border without needing separate asset catalogue
    /// entries. The primary colour (index 0) is also reused standalone for type
    /// badges, filter tabs, and stat text throughout the UI.
    ///
    /// - Gold   (`FFD700` → `FFA500`) — Gods: connotes divinity and rarity.
    /// - Silver (`C0C0C0` → `808080`) — Heroes: reflects their mortal-but-mighty status.
    /// - Bronze (`CD7F32` → `8B4513`) — Monsters: earthy tones signal danger and wildness.
    /// - Purple (`9B59B6` → `6C3483`) — Spells: arcane violet is a classic magic signifier.
    var borderColors: [String] {
        switch self {
        case .god:     return ["FFD700", "FFA500"]
        case .hero:    return ["C0C0C0", "808080"]
        case .monster: return ["CD7F32", "8B4513"]
        case .spell:   return ["9B59B6", "6C3483"]
        }
    }
}

// MARK: - Card
/// A single card instance.
///
/// The printed values (`attack`, `health`, ...) never change. Everything that can
/// happen to a card during a match is stored as a separate modifier, so putting a
/// card back in the discard pile is just `fresh ()`. Nothing has to be undone by hand.
nonisolated struct Card: Identifiable, Codable, Equatable {

    // MARK: Printed values

    /// Unique per card *instance*, so two Soldiers on the same board are distinct.
    var id: String
    let name: String
    let type: CardType
    let manaCost: Int
    let imageName: String
    let description: String
    let attack: Int?
    let health: Int?

    // MARK: Match modifiers

    /// Damage taken this turn. Creatures heal fully at the end of every turn.
    var damage: Int = 0
    /// Permanent extra health from Shield of Sparta.
    var healthBonus: Int = 0
    /// Temporary attack from Prometheus's Fire. Cleared at the end of the turn.
    var fireBonus: Int = 0
    /// `true` when the creature may attack this turn.
    var canAttack: Bool = false
    /// Athena's Divine Shield is up.
    var isShielded: Bool = false
    /// Sisyphus's Burden: this creature sits out its owner's next turn.
    var isBurdened: Bool = false
    /// Tokens (soldiers, pigs, extra heads) vanish on death instead of entering the discard pile.
    var isToken: Bool = false

    init (name: String, type: CardType, manaCost: Int, imageName: String, description: String,
          attack: Int? = nil, health: Int? = nil, isToken: Bool = false) {
        self.id = UUID ().uuidString
        self.name = name
        self.type = type
        self.manaCost = manaCost
        self.imageName = imageName
        self.description = description
        self.attack = attack
        self.health = health
        self.isToken = isToken
        self.isShielded = name == "Athena"
    }

    // MARK: Derived values

    var isCreature: Bool { type != .spell }
    var maxHealth: Int { (health ?? 0) + healthBonus }
    var currentHealth: Int { maxHealth - damage }

    /// The same card with every match modifier removed.
    func fresh () -> Card {
        var c = self
        c.damage = 0
        c.healthBonus = 0
        c.fireBonus = 0
        c.canAttack = false
        c.isBurdened = false
        c.isShielded = name == "Athena"
        return c
    }
}

// MARK: - Tokens
nonisolated extension Card {
    static func soldier () -> Card {
        Card (name: "Soldier", type: .monster, manaCost: 1, imageName: "soldier", description: "A 1/1 Trojan soldier.", attack: 1, health: 1, isToken: true)
    }
    static func pig () -> Card {
        Card (name: "Pig", type: .monster, manaCost: 1, imageName: "pig", description: "A transformed 1/1 pig.", attack: 1, health: 1, isToken: true)
    }
    static func hydraHead () -> Card {
        Card (name: "Hydra Head", type: .monster, manaCost: 1, imageName: "hydra_head", description: "A 2/1 Hydra Head.", attack: 2, health: 1, isToken: true)
    }
    static func cerberusHead () -> Card {
        Card (name: "Cerberus", type: .monster, manaCost: 4, imageName: "cerberus", description: "One of three 2/2 heads.", attack: 2, health: 2, isToken: true)
    }
}

// MARK: - Card Collection
nonisolated extension Card {

    /// The complete, canonical set of 28 cards available in OLYMPUS.
    ///
    /// Both players draw from this shared pool, so balance is purely a function
    /// of card design rather than deck-building. The distribution is:
    /// - **6 Gods** — High mana cost (5–8), powerful passive or triggered abilities.
    /// - **6 Heroes** — Mid-range cost (3–4), strong individual effects.
    /// - **6 Monsters** — Low-to-mid cost (1–4), efficient bodies with situational abilities.
    /// - **10 Spells** — Instant effects with no board presence; range from removal to healing.
    ///
    /// Decks must be built with `newDeck ()`, which gives every copy its own id.
    static let allCards: [Card] = [

        // MARK: Gods (6 cards)
        // The rarest tier. High mana investment is offset by board-wide or
        // persistent effects that can swing the game when played at the right moment.
        Card (name: "Zeus",     type: .god,     manaCost: 5, imageName: "zeus",     description: "When played, deal 2 damage to all enemy creatures.", attack: 4, health: 6),
        Card (name: "Poseidon", type: .god,     manaCost: 6, imageName: "poseidon", description: "Enemy spells can't affect your creatures.",          attack: 3, health: 8),
        Card (name: "Ares",     type: .god,     manaCost: 7, imageName: "ares",     description: "Your other creatures have +1 attack.",                   attack: 6, health: 5),
        Card (name: "Athena",   type: .god,     manaCost: 5, imageName: "athena",   description: "Divine Shield: ignores the first hit she takes.",        attack: 3, health: 7),
        Card (name: "Hades",    type: .god,     manaCost: 8, imageName: "hades",    description: "When an enemy creature dies, heal your hero for 2.",           attack: 5, health: 5),
        Card (name: "Apollo",   type: .god,     manaCost: 6, imageName: "apollo",   description: "At the start of your turn, heal your hero for 2.",      attack: 2, health: 6),

        // MARK: Heroes (6 cards)
        // Mid-game power plays. Each hero has a unique ability that rewards
        // strategic timing — whether that's immediate removal, card advantage, or aggression.
        Card (name: "Achilles", type: .hero,    manaCost: 4, imageName: "achilles", description: "Deals double damage but takes double damage.",          attack: 5, health: 3),
        Card (name: "Odysseus", type: .hero,    manaCost: 3, imageName: "odysseus", description: "When played, look at the top 2 cards and pick one.",    attack: 2, health: 4),
        Card (name: "Heracles", type: .hero,    manaCost: 4, imageName: "heracles", description: "When played, destroy an enemy with 2 or less health.",     attack: 4, health: 4),
        Card (name: "Perseus",  type: .hero,    manaCost: 3, imageName: "perseus",  description: "Can attack immediately the turn he's played.",          attack: 3, health: 3),
        Card (name: "Leonidas", type: .hero,    manaCost: 4, imageName: "leonidas", description: "Adjacent creatures take half combat damage.",                  attack: 2, health: 6),
        Card (name: "Medea",    type: .hero,    manaCost: 3, imageName: "medea",    description: "Spells you cast cost 1 less mana.",                     attack: 2, health: 3),

        // MARK: Monsters (6 cards)
        // Efficient early-to-mid game threats. Several have mechanics that
        // punish opponents for ignoring them (Minotaur taunt, Medusa retaliation).
        Card (name: "Minotaur", type: .monster, manaCost: 3, imageName: "minotaur", description: "Taunt: enemies must attack him first.",              attack: 3, health: 4),
        Card (name: "Cerberus", type: .monster, manaCost: 4, imageName: "cerberus", description: "Arrives as three separate 2/2 heads.",     attack: 2, health: 2),
        Card (name: "Medusa",   type: .monster, manaCost: 3, imageName: "medusa",   description: "Any creature that attacks her is destroyed.",           attack: 1, health: 4),
        Card (name: "Hydra",    type: .monster, manaCost: 4, imageName: "hydra",    description: "When destroyed, summons two 2/1 Hydra Heads.",          attack: 4, health: 3),
        Card (name: "Cyclops",  type: .monster, manaCost: 2, imageName: "cyclops",  description: "A powerful brute with no special ability.",             attack: 3, health: 2),
        Card (name: "Harpy",    type: .monster, manaCost: 1, imageName: "harpy",    description: "Fast and cheap, good for early turns.",                 attack: 1, health: 2),

        // MARK: Spells (10 cards)
        // Instant-speed effects with no board presence. The largest category by
        // count, providing answers for nearly every board state: targeted removal,
        // area damage, healing, card draw, buffs, debuffs, and reanimation.
        Card (name: "Lightning Bolt",      type: .spell, manaCost: 2, imageName: "spell_bolt",       description: "Deal 3 damage to any target."),
        Card (name: "Poseidon's Tide",     type: .spell, manaCost: 3, imageName: "spell_tide",       description: "Deal 2 damage to all enemy creatures."),
        Card (name: "Trojan Horse",        type: .spell, manaCost: 4, imageName: "spell_trojan",     description: "Summon three 1/1 soldiers onto your board."),
        Card (name: "Oracle's Vision",     type: .spell, manaCost: 1, imageName: "spell_oracle",     description: "Draw 2 cards."),
        Card (name: "Prometheus's Fire",   type: .spell, manaCost: 2, imageName: "spell_fire",       description: "Give a creature +2 attack until end of turn."),
        Card (name: "Shield of Sparta",    type: .spell, manaCost: 2, imageName: "spell_shield",     description: "Give a creature +3 health."),
        Card (name: "Curse of Circe",      type: .spell, manaCost: 3, imageName: "spell_circe",      description: "Transform an enemy creature into a 1/1 pig."),
        Card (name: "Sisyphus's Burden",   type: .spell, manaCost: 2, imageName: "spell_sisyphus",   description: "An enemy creature can't attack next turn."),
        Card (name: "Necromancy",          type: .spell, manaCost: 5, imageName: "spell_necromancy", description: "Bring back any creature from your discard pile."),
        Card (name: "Olympian Blessing",   type: .spell, manaCost: 3, imageName: "spell_blessing",   description: "Heal your hero for 5."),
    ]

    /// A shuffled deck holding one copy of every card. Each copy gets a new id so
    /// the two players' cards can never be confused with each other.
    static func newDeck () -> [Card] {
        allCards.map { card in
            var c = card
            c.id = UUID ().uuidString
            return c
        }.shuffled ()
    }
}
