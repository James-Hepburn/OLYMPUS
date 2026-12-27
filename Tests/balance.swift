// Measures how strong each card is. From the project folder:
//   sh Tests/balance.sh [seconds]
//
// Two computer players of equal skill meet with random 28-card decks. For every card:
// how often does a player win when they draw it, compared with the average card?
import Foundation

let seconds = Double (CommandLine.arguments.dropFirst ().first ?? "50") ?? 50
let names = Card.allCards.map (\.name), index = Dictionary (uniqueKeysWithValues: names.enumerated ().map { ($1, $0) })
let lock = NSLock ()
var drawn = [Int] (repeating: 0, count: names.count), won = drawn, games = 0, turns = 0, unfinished = 0
let end = Date ().addingTimeInterval (seconds)

DispatchQueue.concurrentPerform (iterations: max (2, ProcessInfo.processInfo.activeProcessorCount - 2)) { _ in
    while Date () < end {
        func deck () -> [Card] {
            var gods = 0
            return Card.newDeck (Array (Card.allCards.shuffled ().filter { card in
                if card.type == .god { gods += 1; return gods <= 6 }
                return true
            }.prefix (28)))
        }
        let decks = (one: deck (), two: deck ())
        let ids: [Side: [String: Int]] = [.one: Dictionary (uniqueKeysWithValues: decks.one.map { ($0.id, index [$0.name]!) }),
                                          .two: Dictionary (uniqueKeysWithValues: decks.two.map { ($0.id, index [$0.name]!) })]
        var seen: [Side: Set<Int>] = [.one: [], .two: []]
        var m = Match (first: Bool.random () ? .one : .two, decks: decks), steps = 0
        while m.winner == nil && steps < 800 {
            for s in [Side.one, .two] { for c in m [s].hand { if let i = ids [s]! [c.id] { seen [s]!.insert (i) } } }
            m.apply (AIPlayer.nextAction (in: m, difficulty: .god)); steps += 1
        }
        lock.lock ()
        games += 1; turns += max (m.one.turnsTaken, m.two.turnsTaken)
        if let winner = m.winner {
            for s in [Side.one, .two] { for i in seen [s]! { drawn [i] += 1; if s == winner { won [i] += 1 } } }
        } else { unfinished += 1 }
        lock.unlock ()
    }
}

let average = Double (won.reduce (0, +)) / Double (drawn.reduce (0, +))
print ("\(games) matches, \(unfinished) unfinished, \(turns / max (1, games)) turns on average, average card \(String (format: "%.1f", average * 100))%")
let starters = Set (Card.starterCards.map (\.name))
for i in names.indices.sorted (by: { Double (won [$0]) / Double (max (1, drawn [$0])) > Double (won [$1]) / Double (max (1, drawn [$1])) }) {
    let n = Double (max (1, drawn [i])), p = Double (won [i]) / n, error = 196 * (p * (1 - p) / n).squareRoot ()
    print (String (format: "%+5.1f ±%.1f  ", (p - average) * 100, error) + names [i] + (starters.contains (names [i]) ? "  (starter)" : ""))
}
