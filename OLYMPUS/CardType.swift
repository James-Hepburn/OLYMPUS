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
/// be serialised to JSON for online play and local persistence.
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
    /// Deep snow (the fourth Labour): will also sit out its owner's next turn.
    var isSnowed: Bool = false
    /// Permanent extra attack, from the Fury's and the Cretan Bull's own abilities.
    var attackBonus: Int = 0
    /// River Styx: survives the next time it would die.
    var isDipped: Bool = false
    /// Who this creature belongs to, if the other player has taken control of it.
    var owner: Side?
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
        c.attackBonus = 0
        c.isDipped = false
        c.owner = nil
        c.canAttack = false
        c.isBurdened = false
        c.isSnowed = false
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
    static func bird () -> Card {
        Card (name: "Stymphalian Birds", type: .monster, manaCost: 3, imageName: "birds", description: "One of two 2/1 birds.", attack: 2, health: 1, isToken: true)
    }
    /// Clogs the hand in the fifth Labour.
    static func filth () -> Card {
        Card (name: "Filth", type: .spell, manaCost: 1, imageName: "spell_filth", description: "Does nothing. Play it to clear it out of your hand.", isToken: true)
    }
    /// Geryon's second and third bodies.
    static func geryon (_ size: Int) -> Card {
        Card (name: "Geryon", type: .monster, manaCost: 6, imageName: "geryon",
              description: size > 2 ? "Returns once more, as a 2/2." : "His last body.", attack: size, health: size, isToken: true)
    }
}

// MARK: - Card Collection
nonisolated extension Card {

    /// Every card in the game.
    static let allCards = starterCards + levelCards + labourCards

    static func named (_ name: String) -> Card? { byName [name] }
    private static let byName = Dictionary (uniqueKeysWithValues: allCards.map { ($0.name, $0) })

    /// The 28 cards everyone owns from the start, which are also the starter deck:
    /// - **6 Gods** — High mana cost (5–8), powerful passive or triggered abilities.
    /// - **6 Heroes** — Mid-range cost (3–4), strong individual effects.
    /// - **6 Monsters** — Low-to-mid cost (1–4), efficient bodies with situational abilities.
    /// - **10 Spells** — Instant effects with no board presence; range from removal to healing.
    ///
    /// Decks must be built with `newDeck ()`, which gives every copy its own id.
    static let starterCards: [Card] = [

        // MARK: Gods (6 cards)
        // The rarest tier. High mana investment is offset by board-wide or
        // persistent effects that can swing the game when played at the right moment.
        Card (name: "Zeus",     type: .god,     manaCost: 6, imageName: "zeus",     description: "When played, deal 2 damage to all enemy creatures.", attack: 4, health: 6),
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
        Card (name: "Heracles", type: .hero,    manaCost: 5, imageName: "heracles", description: "When played, destroy an enemy with 2 or less health.",     attack: 4, health: 4),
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

    /// The 30 cards earned by gaining levels.
    static let levelCards: [Card] = [

        // MARK: Olympians
        Card (name: "Hermes",       type: .god,     manaCost: 4, imageName: "hermes",       description: "When played, draw a card.",                                   attack: 3, health: 3),
        Card (name: "Artemis",      type: .god,     manaCost: 5, imageName: "artemis",      description: "When played, deal 3 damage to an enemy creature.",            attack: 3, health: 4),
        Card (name: "Hephaestus",   type: .god,     manaCost: 5, imageName: "hephaestus",   description: "When your turn ends, a random other creature of yours gains +1 health.", attack: 3, health: 5),
        Card (name: "Dionysus",     type: .god,     manaCost: 6, imageName: "dionysus",     description: "When played, shuffle a random enemy creature into its owner's deck.", attack: 3, health: 4),
        Card (name: "Hera",         type: .god,     manaCost: 5, imageName: "hera",         description: "When played, your other gods gain +2 health.",                attack: 4, health: 6),
        Card (name: "Aphrodite",    type: .god,     manaCost: 6, imageName: "aphrodite",    description: "Enemy creatures have -1 attack.",                             attack: 2, health: 6),

        // MARK: Heroes
        Card (name: "Atalanta",     type: .hero,    manaCost: 2, imageName: "atalanta",     description: "Can attack immediately the turn she's played.",               attack: 2, health: 2),
        Card (name: "Theseus",      type: .hero,    manaCost: 3, imageName: "theseus",      description: "Deals double damage to monsters.",                            attack: 3, health: 3),
        Card (name: "Orpheus",      type: .hero,    manaCost: 3, imageName: "orpheus",      description: "When played, return a creature costing 3 or less from your discard pile to your hand.", attack: 1, health: 4),
        Card (name: "Jason",        type: .hero,    manaCost: 4, imageName: "jason",        description: "When played, draw a card for each other hero you have, up to 2.", attack: 3, health: 3),
        Card (name: "Hector",       type: .hero,    manaCost: 4, imageName: "hector",       description: "Taunt: enemies must attack him first.",                       attack: 3, health: 5),
        Card (name: "Ajax",         type: .hero,    manaCost: 5, imageName: "ajax",         description: "A wall of a man with no special ability.",                    attack: 3, health: 8),

        // MARK: Beasts
        Card (name: "Pegasus",      type: .monster, manaCost: 1, imageName: "pegasus",      description: "Can attack immediately the turn he's played.",                attack: 1, health: 1),
        Card (name: "Centaur",      type: .monster, manaCost: 2, imageName: "centaur",      description: "A sturdy archer with no special ability.",                    attack: 2, health: 3),
        Card (name: "Griffin",      type: .monster, manaCost: 3, imageName: "griffin",      description: "Ignores Taunt.",                                              attack: 4, health: 2),
        Card (name: "Sphinx",       type: .monster, manaCost: 4, imageName: "sphinx",       description: "Enemy spells cost 1 more mana.",                              attack: 2, health: 5),
        Card (name: "Chimera",      type: .monster, manaCost: 5, imageName: "chimera",      description: "When played, deal 2 damage to a random enemy creature.",      attack: 5, health: 4),
        Card (name: "Echidna",      type: .monster, manaCost: 6, imageName: "echidna",      description: "Your other monsters have +1 attack.",                         attack: 3, health: 6),

        // MARK: Underworld
        Card (name: "Shade",        type: .monster, manaCost: 1, imageName: "shade",        description: "When destroyed, draw a card.",                                attack: 1, health: 1),
        Card (name: "Charon",       type: .monster, manaCost: 3, imageName: "charon",       description: "When another creature of yours dies, heal your hero for 1.",  attack: 2, health: 4),
        Card (name: "River Styx",   type: .spell,   manaCost: 2, imageName: "spell_styx",   description: "The next time a creature of yours would die, it survives with 1 health."),
        Card (name: "Fury",         type: .monster, manaCost: 4, imageName: "fury",         description: "Gains +1 attack whenever another creature of yours dies.",    attack: 3, health: 4),
        Card (name: "Persephone",   type: .god,     manaCost: 5, imageName: "persephone",   description: "At the start of your turn, a random creature returns from your discard pile to your hand.", attack: 3, health: 5),
        Card (name: "Thanatos",     type: .god,     manaCost: 8, imageName: "thanatos",     description: "When played, destroy an enemy creature.",                     attack: 4, health: 4),

        // MARK: Sea
        Card (name: "Siren",        type: .monster, manaCost: 3, imageName: "siren",        description: "When played, an enemy creature can't attack next turn.",      attack: 2, health: 3),
        Card (name: "Triton",       type: .hero,    manaCost: 3, imageName: "triton",       description: "Your damage spells deal 1 more.",                             attack: 2, health: 4),
        Card (name: "Whirlpool",    type: .spell,   manaCost: 4, imageName: "spell_whirlpool", description: "Return an enemy creature to its owner's hand."),
        Card (name: "Scylla",       type: .monster, manaCost: 5, imageName: "scylla",       description: "When she attacks, deal 1 damage to all other enemy creatures.", attack: 3, health: 5),
        Card (name: "Charybdis",    type: .monster, manaCost: 5, imageName: "charybdis",    description: "When your turn ends, deal 1 damage to all enemy creatures.",  attack: 2, health: 7),
        Card (name: "Cetus",        type: .monster, manaCost: 7, imageName: "cetus",        description: "The biggest beast of all. No special ability.",               attack: 7, health: 7),
    ]

    /// The rewards for the Twelve Labours, in order.
    static let labourCards: [Card] = [
        Card (name: "Nemean Lion",       type: .monster, manaCost: 4, imageName: "nemean_lion", description: "Enemy spells can't affect him.",                       attack: 4, health: 4),
        Card (name: "Hydra's Lair",      type: .spell,   manaCost: 2, imageName: "spell_lair",  description: "Summon two 2/1 Hydra Heads."),
        Card (name: "Ceryneian Hind",    type: .monster, manaCost: 2, imageName: "hind",        description: "When played, draw a card.",                            attack: 1, health: 3),
        Card (name: "Erymanthian Boar",  type: .monster, manaCost: 3, imageName: "boar",        description: "Hits hard, dies easily.",                              attack: 5, health: 2),
        Card (name: "River Alpheus",     type: .spell,   manaCost: 6, imageName: "spell_alpheus", description: "Return every creature to its owner's hand."),
        Card (name: "Stymphalian Birds", type: .monster, manaCost: 3, imageName: "birds",       description: "Arrives as two separate 2/1 birds.",                   attack: 2, health: 1),
        Card (name: "Cretan Bull",       type: .monster, manaCost: 5, imageName: "bull",        description: "At the start of your turn, gains +1 attack.",          attack: 3, health: 5),
        Card (name: "Mares of Diomedes", type: .monster, manaCost: 4, imageName: "mares",       description: "When they destroy a creature in a fight, heal your hero for 2.", attack: 3, health: 4),
        Card (name: "Hippolyta",         type: .hero,    manaCost: 4, imageName: "hippolyta",   description: "Your other heroes can attack the turn they're played.", attack: 3, health: 3),
        Card (name: "Geryon",            type: .monster, manaCost: 6, imageName: "geryon",      description: "When destroyed, returns as a 3/3, then as a 2/2.",     attack: 4, health: 4),
        Card (name: "Golden Apple",      type: .spell,   manaCost: 2, imageName: "spell_apple", description: "Heal your hero for 3 and draw a card."),
        Card (name: "Heracles's Leash",  type: .spell,   manaCost: 5, imageName: "spell_leash", description: "Take control of an enemy creature with 2 or less attack."),
    ]

    /// A shuffled deck, by default the starter deck. Each copy gets a new id so the two
    /// players' cards can never be confused with each other.
    static func newDeck (_ cards: [Card] = starterCards) -> [Card] {
        cards.map { card in
            var c = card
            c.id = UUID ().uuidString
            return c
        }.shuffled ()
    }
}
