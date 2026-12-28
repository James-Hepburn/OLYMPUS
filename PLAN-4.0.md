# OLYMPUS 4.0 plan

Status: approved 27 December 2026. All five steps were built. On 28 December the shop was taken out of the first release and kept on the `shop` branch for a later update. The card tables show the final numbers.

**The rule:** XP earns cards. Leagues depend only on online results. Boosters only speed up XP.

**The update in one paragraph:** the game grows from 28 cards to 70. Players build their own 28-card deck. They earn new cards by gaining XP and by completing the Twelve Labours. Online wins move them up six leagues. The shop sells faster XP and new looks, never a card or a rank.

## 1. XP and levels

| Match | Win | Loss |
|---|---|---|
| The Mortal | 40 | 25 |
| The Hero | 60 | 25 |
| The God | 90 | 25 |
| Online | 100 | 40 |

- Quitting gives no XP. A match won because the opponent quit gives XP only after four turns, so nobody can farm it.
- There are 40 levels. Going from level *n* to the next costs **80 + 8*n* XP**: 88 for the first step, 392 for the last, 9,360 in total.
- The Twelve Labours give 3,150 XP of that.

**Matches needed to reach level 40, on top of finishing the Labours**

| Player | Normal | With 2x XP |
|---|---|---|
| Beats the Mortal 80% of the time | 168 | 84 |
| Beats the Hero half the time | 146 | 73 |
| Beats the God half the time | 108 | 54 |
| Wins half their online matches | 89 | 44 |

Skipping the Labours adds about half again. These numbers are easy to change after testing.

**Rewards**
- 30 of the 39 level-ups give a new card.
- The other nine give looks or a title. Levels 10, 20, 30 and 40 are always looks, so the milestones are visible to opponents.
- Every fifth level also gives a free booster.
- After level 40, every 500 XP adds a laurel next to the player's name. It's for show.

## 2. Cards and decks

- A deck has **28 cards, one copy of each, with at most 6 gods**. Today's 28 cards are the starter deck, and everyone owns them from the start.
- 42 cards are new: **30 from levels and 12 from the Labours**.
- Players can save five decks. An "auto-fill" button completes a half-built one.
- New cards must be **different, not stronger**. Test: the computer plays thousands of matches with random decks. When a player draws the card, their chance of winning must stay within 5 points of the average card. Every new card passes.
- Two current cards were far too strong, so they cost more now: **Zeus 6 mana** (was 5) and **Heracles 5** (was 4). Zeus is still the best card in the game, at about 7 points above average.

### From levels (30)

| Card | Type | Mana | Attack / Health | Effect |
|---|---|---|---|---|
| **Olympians** | | | | |
| Hermes | God | 4 | 3 / 3 | When played, draw a card. |
| Artemis | God | 5 | 3 / 4 | When played, deal 3 damage to an enemy creature. |
| Hephaestus | God | 5 | 3 / 5 | When your turn ends, a random other creature of yours gains +1 health. |
| Dionysus | God | 6 | 3 / 4 | When played, shuffle a random enemy creature into its owner's deck. |
| Hera | God | 5 | 4 / 6 | When played, your other gods gain +2 health. |
| Aphrodite | God | 6 | 2 / 6 | Enemy creatures have -1 attack. |
| **Heroes** | | | | |
| Atalanta | Hero | 2 | 2 / 2 | Can attack immediately the turn she's played. |
| Theseus | Hero | 3 | 3 / 3 | Deals double damage to monsters. |
| Orpheus | Hero | 3 | 1 / 4 | When played, return a creature costing 3 or less from your discard pile to your hand. |
| Jason | Hero | 4 | 3 / 3 | When played, draw a card for each other hero you have, up to 2. |
| Hector | Hero | 4 | 3 / 5 | Taunt: enemies must attack him first. |
| Ajax | Hero | 5 | 3 / 8 | A wall of a man with no special ability. |
| **Beasts** | | | | |
| Pegasus | Monster | 1 | 1 / 1 | Can attack immediately the turn he's played. |
| Centaur | Monster | 2 | 2 / 3 | A sturdy archer with no special ability. |
| Griffin | Monster | 3 | 4 / 2 | Ignores Taunt. |
| Sphinx | Monster | 4 | 2 / 5 | Enemy spells cost 1 more mana. |
| Chimera | Monster | 5 | 5 / 4 | When played, deal 2 damage to a random enemy creature. |
| Echidna | Monster | 6 | 3 / 6 | Your other monsters have +1 attack. |
| **Underworld** | | | | |
| Shade | Monster | 1 | 1 / 1 | When destroyed, draw a card. |
| Charon | Monster | 3 | 2 / 4 | When another creature of yours dies, heal your hero for 1. |
| River Styx | Spell | 2 | | The next time a creature of yours would die, it survives with 1 health. |
| Fury | Monster | 4 | 3 / 4 | Gains +1 attack whenever another creature of yours dies. |
| Persephone | God | 5 | 3 / 5 | At the start of your turn, a random creature returns from your discard pile to your hand. |
| Thanatos | God | 8 | 4 / 4 | When played, destroy an enemy creature. |
| **Sea** | | | | |
| Siren | Monster | 3 | 2 / 3 | When played, an enemy creature can't attack next turn. |
| Triton | Hero | 3 | 2 / 4 | Your damage spells deal 1 more. |
| Whirlpool | Spell | 4 | | Return an enemy creature to its owner's hand. |
| Scylla | Monster | 5 | 3 / 5 | When she attacks, deal 1 damage to all other enemy creatures. |
| Charybdis | Monster | 5 | 2 / 7 | When your turn ends, deal 1 damage to all enemy creatures. |
| Cetus | Monster | 7 | 7 / 7 | The biggest beast of all. No special ability. |

### From the Labours (12)

| Card | Type | Mana | Attack / Health | Effect |
|---|---|---|---|---|
| Nemean Lion | Monster | 4 | 4 / 4 | Enemy spells can't affect him. |
| Hydra's Lair | Spell | 2 | | Summon two 2/1 Hydra Heads. |
| Ceryneian Hind | Monster | 2 | 1 / 3 | When played, draw a card. |
| Erymanthian Boar | Monster | 3 | 5 / 2 | Hits hard, dies easily. |
| River Alpheus | Spell | 6 | | Return every creature to its owner's hand. |
| Stymphalian Birds | Monster | 3 | 2 / 1 | Arrives as two separate 2/1 birds. |
| Cretan Bull | Monster | 5 | 3 / 5 | At the start of your turn, gains +1 attack. |
| Mares of Diomedes | Monster | 4 | 3 / 4 | When they destroy a creature in a fight, heal your hero for 2. |
| Hippolyta | Hero | 4 | 3 / 3 | Your other heroes can attack the turn they're played. |
| Geryon | Monster | 6 | 4 / 4 | When destroyed, returns as a 3/3, then as a 2/2. |
| Golden Apple | Spell | 2 | | Heal your hero for 3 and draw a card. |
| Heracles's Leash | Spell | 5 | | Take control of an enemy creature with 2 or less attack. |

All 42 are drawn in the style of the current sprites. **Perseus has new art**, because his old picture was a winged horse. Pegasus now has his own card and uses that picture.

## 3. The Twelve Labours

A map with 12 fights that open in order. Each uses the player's own deck, plays offline, and is free.

| # | Labour | The twist | First-win XP |
|---|---|---|---|
| 1 | The Nemean Lion | A lion guards the enemy but never attacks. Spells can't touch him, and he must be attacked first. | 125 |
| 2 | The Lernaean Hydra | The enemy grows a new Hydra Head every turn. | 150 |
| 3 | The Ceryneian Hind | Win within 10 turns, or the hind escapes. | 175 |
| 4 | The Erymanthian Boar | Deep snow: all creatures rest one extra turn. | 200 |
| 5 | The Augean Stables | Three Filth cards clog your hand. Pay 1 mana to clear each. | 225 |
| 6 | The Stymphalian Birds | The enemy starts with three birds in play. | 250 |
| 7 | The Cretan Bull | A bull starts in play and grows every turn. | 275 |
| 8 | The Mares of Diomedes | Each creature you lose heals the enemy for 2. | 300 |
| 9 | The Belt of Hippolyta | Enemy creatures can attack the turn they arrive. | 325 |
| 10 | The Cattle of Geryon | Three bodies: beat him three times, at 12 health each. | 350 |
| 11 | The Golden Apples | You hold up the sky: survive 8 turns with 1 less mana each turn. | 375 |
| 12 | Cerberus | The first three creatures the enemy loses come back. | 400 |

- **Three stars each:** win, win with 15 or more health, and a goal special to that fight. For the third Labour, for example, it's winning in 7 turns.
- Difficulty, measured by the computer playing both sides (`sh Tests/labours.sh`): a careful player wins about 85% of the first Labour and 45 to 75% of the later ones.
- Stars earn looks only: a card back at 12, a board at 24, and gold frames for the Labour cards at all 36.
- Winning again gives normal XP for a match against the Hero.

## 4. Leagues

| League | Points |
|---|---|
| Bronze | 0 |
| Silver | 100 |
| Gold | 250 |
| Hero | 450 |
| Titan | 700 |
| Olympian | 1,000 |

- A win gives **30 points** and a loss costs **15**. Beating someone in a higher league gives 40. Beating someone in a lower league gives 20.
- Players never drop out of a league they've reached.
- Someone who wins half their matches reaches Olympian in about 130 matches.
- Matches by friend code don't count, so friends can't trade wins.
- **Everyone searches in one pool.** I suggested pairing nearby leagues earlier, but with few players online that would mean long waits. The point bonus handles mismatches instead.
- A Game Center leaderboard shows the top players.

**Two limits to know about**
1. There's no server, so a determined cheater could change their own points. That's acceptable for a game with no prizes.
2. Boosters don't touch league points, but they do bring new cards sooner. That's why the card strength test matters.

## 5. Achievements

17 in Game Center, 1,000 points in total. Anything a player has already done counts.

| Achievement | Goal | Points |
|---|---|---|
| First Blood | Win a match | 10 |
| Student of Odysseus | Finish the guided match | 10 |
| Hero Slayer | Beat the Hero | 20 |
| Godslayer | Beat the God | 50 |
| Unstoppable | Win 5 in a row | 50 |
| Veteran | Win 50 matches | 60 |
| Legend | Win 200 matches | 100 |
| First Labour | Finish a Labour | 20 |
| Halfway to Glory | Finish 6 Labours | 60 |
| The Twelve Labours | Finish all 12 | 100 |
| Perfect Hero | Earn all 36 stars | 100 |
| Deck Builder | Win with a deck you built | 20 |
| Collector | Own 50 cards | 80 |
| The Whole Pantheon | Own all 70 cards | 100 |
| Challenger | Win an online match | 40 |
| Olympian | Reach the Olympian league | 100 |
| Circe's Pet | Win with a pig on your side of the board | 80 |

## 6. The shop

US prices. Apple sets the equivalents in other countries.

| Item | Price | Type |
|---|---|---|
| **3 boosters.** Each gives 2x XP for your next 5 wins. | $0.99 | Repeat purchase |
| **Blessing of Athena.** 2x match XP forever. | $4.99 | One time |
| **Look packs.** A card back, a board and a card frame. Three at launch: Underworld, Sea, Golden Age. | $1.99 each | One time |
| **Patron of Olympus.** The Blessing and all three look packs. | $7.99, instead of $10.96 | One time |
| **The Odyssey.** A second campaign, in a later update. | $3.99 | One time |

**Fairness rules**
- No random packs, no coins, no ads, no countdown offers and no notifications.
- Every card can be earned without paying.
- 2x applies to match XP only, not the one-time Labour rewards.
- For Blessing owners, free boosters give 3x, so they still matter. The shop stops selling boosters to them.
- The shop also stops selling boosters at level 40, when XP no longer earns cards.
- Everything except used-up boosters can be restored on a new phone.

The shop stays hidden until your Paid Apps agreement with Apple is active, as in PICTA, so 4.0 can ship without waiting for it.

## 7. Saving progress

XP, cards, decks, stars and purchases sync through iCloud, with no account to create. League points and achievements also go to Game Center.

## 8. Build order

Each step ends with something you can play and approve.

1. **Cards:** the 42 new cards, their rules, art, a smarter computer player and balance testing.
2. **Decks and XP:** the deck builder, levels, rewards and iCloud sync.
3. **The Twelve Labours:** the map, the 12 twists and stars.
4. **Leagues, achievements and the shop.**
5. **Store update:** new screenshots, description and TestFlight.

Before step 1, online play in 3.1 needs its test on two real devices. Leagues depend on it.

## 9. Decisions for you

1. **Prices:** are $0.99, $1.99, $4.99 and $7.99 right?
2. **Pace:** is about 90 to 170 matches for every card a good length?
3. **Cards:** which ones would you change, drop or add?
4. **Art:** should I draw all 42, or do you want to draw some yourself?
