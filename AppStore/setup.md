# App Store Connect setup for OLYMPUS 4.0

## 1. App ID

In Certificates, IDs & Profiles, open `emre.OLYMPUS` and turn on **Game Center**, **In-App Purchase** and **iCloud** (key-value storage only, no CloudKit container). Xcode can do this for you when you run the app on a device.

## 2. Shop

These need an active Paid Apps agreement. Until the products can be bought, the app hides the shop, so 4.0 can be released without them.

The IDs must match exactly and can't be reused later.

| Product ID | Type | Name | Description | Price |
|---|---|---|---|---|
| `emre.OLYMPUS.boosters3` | Consumable | 3 Boosters | Double XP for 15 wins | $0.99 |
| `emre.OLYMPUS.blessing` | Non-Consumable | Blessing of Athena | Double match XP forever | $4.99 |
| `emre.OLYMPUS.looks.underworld` | Non-Consumable | Underworld Looks | A card back, a board and a frame | $1.99 |
| `emre.OLYMPUS.looks.sea` | Non-Consumable | Sunken Temple Looks | A card back, a board and a frame | $1.99 |
| `emre.OLYMPUS.looks.golden` | Non-Consumable | Golden Age Looks | A card back, a board and a frame | $1.99 |
| `emre.OLYMPUS.patron` | Non-Consumable | Patron of Olympus | The Blessing and all three look packs | $7.99 |

- Each needs a review screenshot. Use `AppStore/shop_review.png` for all six.
- Attach all six to the app version when submitting. The first purchases of an app are reviewed together with a version.
- To buy for free while testing, run the app from Xcode. The scheme uses `OLYMPUS.storekit`.

## 3. Game Center leaderboard

Create one **Classic** leaderboard. The ID can't be changed later.

| Setting | Value |
|---|---|
| Reference name | League points |
| Leaderboard ID | `olympus.league` |
| Score format | Integer |
| Score submission type | Most Recent Score |
| Sort order | High to Low |
| Score range | 0 to 1000000 |
| English name | League Points |
| Score format suffix | point / points |
| Description | Win online matches to climb from Bronze to Olympian. |
| Image | `AppStore/leaderboard.png` |

"Most Recent Score" matters, because points can go down after a loss.

## 4. Game Center achievements

For each: Hidden **No**, Achievable More Than Once **No**. Add an English localization with the name, the description (for both the pre-earned and earned text) and the image from `AppStore/achievements/`. The IDs can't be changed later.

| Achievement ID | Name | Points | Description | Image |
|---|---|---|---|---|
| `olympus.first_win` | First Blood | 10 | Win a match. | `first_win.png` |
| `olympus.guided` | Student of Odysseus | 10 | Finish the guided match. | `guided.png` |
| `olympus.beat_hero` | Hero Slayer | 20 | Beat the Hero. | `beat_hero.png` |
| `olympus.beat_god` | Godslayer | 50 | Beat the God. | `beat_god.png` |
| `olympus.streak_5` | Unstoppable | 50 | Win 5 matches in a row. | `streak_5.png` |
| `olympus.wins_50` | Veteran | 60 | Win 50 matches. | `wins_50.png` |
| `olympus.wins_200` | Legend | 100 | Win 200 matches. | `wins_200.png` |
| `olympus.labour_1` | First Labour | 20 | Finish a Labour. | `labour_1.png` |
| `olympus.labour_6` | Halfway to Glory | 60 | Finish 6 Labours. | `labour_6.png` |
| `olympus.labour_12` | The Twelve Labours | 100 | Finish all 12 Labours. | `labour_12.png` |
| `olympus.stars_36` | Perfect Hero | 100 | Earn all 36 stars. | `stars_36.png` |
| `olympus.own_deck` | Deck Builder | 20 | Win with a deck you built. | `own_deck.png` |
| `olympus.cards_50` | Collector | 80 | Own 50 cards. | `cards_50.png` |
| `olympus.cards_70` | The Whole Pantheon | 100 | Own all 70 cards. | `cards_70.png` |
| `olympus.online_win` | Challenger | 40 | Win an online match. | `online_win.png` |
| `olympus.olympian` | Olympian | 100 | Reach the Olympian league. | `olympian.png` |
| `olympus.pig` | Circe's Pet | 80 | Win with a pig on your side of the board. | `pig.png` |

Then turn on Game Center for the version, and add the leaderboard and all 17 achievements.

## 5. App Privacy

The app sends nothing to the developer. Progress goes to the player's own iCloud account. Achievements, league points and online matches go through Apple's Game Center.

## 6. Test before releasing

1. **Online play:** two devices with two different Apple Accounts. Play one match with Find an Opponent and one with a friend's code. Only the first should change league points.
2. **iCloud:** two devices with the same Apple Account. Win on one, then open the app on the other.
