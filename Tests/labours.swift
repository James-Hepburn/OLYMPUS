// Measures how hard each Labour is. From the project folder:
//   sh Tests/labours.sh [seconds]
//
// The computer plays the player's side twice: as the Hero (a casual player) and as the
// God (a careful one), with an auto-filled deck of what they'd own by then.
import Foundation

let seconds = Double (CommandLine.arguments.dropFirst ().first ?? "55") ?? 55
struct Row { var games = 0, wins = 0, health = 0, goal = 0, turns = 0 }
var rows = [Row] (repeating: Row (), count: 36), next = 0
let lock = NSLock (), end = Date ().addingTimeInterval (seconds)

DispatchQueue.concurrentPerform (iterations: max (2, ProcessInfo.processInfo.activeProcessorCount - 2)) { _ in
    while Date () < end {
        lock.lock (); let k = next % 36; next += 1; lock.unlock ()
        let labour = Labour.all [k / 3], skill: Difficulty = k % 3 == 0 ? .hero : .god
        let owned = Set (Deck.starter.cards + Card.labourCards.prefix (labour.id - 1).map (\.name)
            + (2...(2 * labour.id + 2)).compactMap { if case .card (let n)? = Reward.at ($0) { return n }; return nil })
        var deck = Deck (id: 1, name: "", cards: []); deck.fill (from: owned)
        // The third run builds its deck for the goal.
        if k % 3 == 2 { deck.cards = owned.shuffled ().filter { n in let t = Card.named (n)!.type; return labour.id == 1 ? t != .spell : (labour.id == 12 ? t != .god : true) } }
        var m = Match (labour: labour, deck: k % 3 == 2 ? Card.newDeck (deck.cards.compactMap (Card.named)) : Deck.deal (deck.cards)), steps = 0
        while m.winner == nil && steps < 800 {
            // The player clears Filth when there's mana to spare.
            var action = AIPlayer.nextAction (in: m, difficulty: m.active == .one ? skill : labour.difficulty)
            if action == .endTurn, m.active == .one, m.one.mana > 0, let filth = m.one.hand.first (where: { $0.name == "Filth" }) { action = .play (cardID: filth.id) }
            m.apply (action); steps += 1
        }
        let stars = labour.stars (in: m)
        lock.lock ()
        rows [k].games += 1; rows [k].turns += m.one.turnsTaken
        rows [k].wins += stars & 1; rows [k].health += (stars >> 1) & 1; rows [k].goal += stars >> 2
        lock.unlock ()
    }
}

print ("                              casual: win  15hp  goal   careful: win  15hp  goal  turns  games")
for labour in Labour.all {
    let a = rows [labour.id * 3 - 3], b = rows [labour.id * 3 - 2], c = rows [labour.id * 3 - 1]
    func p (_ n: Int, _ r: Row) -> String { String (format: "%4d%%", 100 * n / max (1, r.games)) }
    print ("\(labour.id) \(labour.name)".padding (toLength: 34, withPad: " ", startingAt: 0), p (a.wins, a), p (a.health, a), p (a.goal, a), "         ",
           p (b.wins, b), p (b.health, b), p (b.goal, b), "  goal deck", p (c.wins, c), p (c.goal, c), "  ", b.turns / max (1, b.games), "  ", a.games + b.games)
}
