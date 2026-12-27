import SwiftUI

// MARK: - LevelBar

/// Level, title and progress to the next level.
struct LevelBar: View {
    let profile: Profile

    var body: some View {
        let step = profile.step
        VStack (spacing: 6) {
            HStack {
                Text ("Level \(profile.level)").font (.system (size: 16, weight: .black, design: .serif)).foregroundStyle (Color.gold)
                Text (profile.title).font (.system (size: 15, weight: .semibold, design: .serif)).foregroundStyle (.white.opacity (0.85))
                if profile.laurels > 0 {
                    Label ("\(profile.laurels)", systemImage: "laurel.leading").font (.footnote.bold ()).foregroundStyle (Color.gold)
                        .accessibilityLabel ("\(profile.laurels) laurels")
                }
                Spacer ()
                Text ("\(step.done)/\(step.of) XP").font (.footnote.weight (.semibold).monospacedDigit ()).foregroundStyle (.white.opacity (0.7))
            }
            GeometryReader { geo in
                ZStack (alignment: .leading) {
                    Capsule ().fill (.white.opacity (0.15))
                    Capsule ().fill (LinearGradient (colors: [Color (hex: "FFE58A"), Color (hex: "F0A92E")], startPoint: .top, endPoint: .bottom))
                        .frame (width: geo.size.width * CGFloat (step.done) / CGFloat (step.of))
                }
            }
            .frame (height: 8)
        }
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("Level \(profile.level), \(profile.title). \(step.done) of \(step.of) XP")
    }
}

// MARK: - LevelView

/// What each level gives, the boosters, and the looks.
struct LevelView: View {
    @ObservedObject private var player = Player.shared
    @ObservedObject private var store = Store.shared
    @State private var inspected: Card?

    private var profile: Profile { player.profile }

    var body: some View {
        ScrollView {
            VStack (alignment: .leading, spacing: 22) {
                LevelBar (profile: profile).padding (14).background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
                booster
                ForEach (Look.Kind.allCases, id: \.self) { looks ($0) }
                heading ("Rewards")
                LazyVStack (spacing: 8) { ForEach (2...XP.maxLevel, id: \.self) { row ($0) } }
                Text ("After level \(XP.maxLevel), every \(XP.laurel) XP adds a laurel next to your title.")
                    .font (.footnote).foregroundStyle (.white.opacity (0.6))
            }
            .padding ()
            .frame (maxWidth: 560)
            .frame (maxWidth: .infinity)
        }
        .foregroundStyle (.white)
        .background (Color.night)
        .navigationTitle ("Levels & Looks")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .sheet (item: $inspected) { CardDetailView (card: $0) }
    }

    private func heading (_ text: String) -> some View {
        Text (text).font (.system (size: 20, weight: .black, design: .serif)).foregroundStyle (Color.gold)
            .accessibilityAddTraits (.isHeader)
    }

    // MARK: Boosters

    private var booster: some View {
        HStack (spacing: 12) {
            Image (systemName: "bolt.circle.fill").font (.system (size: 34)).foregroundStyle (Color.gold)
            VStack (alignment: .leading, spacing: 2) {
                Text ("Boosters: \(profile.boosters)").font (.headline)
                Text (profile.boostedWinsLeft > 0
                      ? "\(player.hasBlessing ? "Triple" : "Double") XP for your next \(profile.boostedWinsLeft == 1 ? "win" : "\(profile.boostedWinsLeft) wins")."
                      : "Each one \(player.hasBlessing ? "triples" : "doubles") the XP of your next \(Profile.winsPerBooster) wins. You get one every fifth level.")
                    .font (.footnote).foregroundStyle (.white.opacity (0.7))
            }
            Spacer (minLength: 0)
            if profile.boosters > 0 && profile.boostedWinsLeft == 0 {
                Button ("Use") { player.useBooster () }.buttonStyle (OlympusButtonStyle (prominent: true, compact: true))
                    .accessibilityLabel ("Use a booster")
            }
        }
        .padding (14)
        .background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
    }

    // MARK: Looks

    private func looks (_ kind: Look.Kind) -> some View {
        VStack (alignment: .leading, spacing: 10) {
            heading (["back": "Card Back", "board": "Board", "frame": "Card Frame"] [kind.rawValue]!)
            ScrollView (.horizontal, showsIndicators: false) {
                HStack (alignment: .top, spacing: 14) {
                    ForEach (Look.all.filter { $0.kind == kind && ($0.product == nil || store.isOpen || player.owns ($0)) }) { look in
                        let isOwned = player.owns (look), isChosen = player.look (kind) == look
                        Button { player.choose (look) } label: {
                            VStack (spacing: 6) {
                                LookView (look: look)
                                    .saturation (isOwned ? 1 : 0.3)
                                    .overlay { if !isOwned { Color.black.opacity (0.45); Image (systemName: "lock.fill") } }
                                    .clipShape (RoundedRectangle (cornerRadius: 7))
                                    .overlay { if isChosen { RoundedRectangle (cornerRadius: 9).strokeBorder (.white, lineWidth: 3).padding (-4) } }
                                Text (look.name).font (.caption.weight (.semibold))
                                Text (isChosen ? "In use" : (isOwned ? "Tap to use" : look.source)).font (.caption2).foregroundStyle (.white.opacity (0.6))
                            }
                            .contentShape (Rectangle ())
                        }
                        .buttonStyle (.plain)
                        .disabled (!isOwned)
                        .accessibilityElement (children: .combine)
                        .accessibilityAddTraits (isChosen ? .isSelected : [])
                    }
                }
                .padding (5)
            }
        }
    }

    // MARK: Rewards

    private func row (_ level: Int) -> some View {
        let isReached = profile.level >= level
        var card: Card?, look: Look?, text = "", detail = ""
        switch Reward.at (level) {
        case .card (let name):  card = Card.named (name); text = name; detail = card?.type.label ?? ""
        case .look (let id):    look = Look.named (id); text = look?.name ?? ""; detail = ["back": "Card back", "board": "Board", "frame": "Card frame"] [look?.kind.rawValue ?? ""] ?? ""
        case .title (let name): text = name; detail = "Title"
        case nil: break
        }
        return Button { inspected = card } label: {
            HStack (spacing: 12) {
                Text ("\(level)").font (.system (size: 18, weight: .black, design: .rounded)).frame (width: 32)
                    .foregroundStyle (isReached ? Color.gold : .white.opacity (0.5))
                Group {
                    if let card { Image (card.imageName).interpolation (.none).resizable () }
                    else { Image (systemName: look == nil ? "quote.bubble.fill" : "paintbrush.fill").foregroundStyle (Color.gold) }
                }
                .frame (width: 44, height: 44)
                .clipShape (RoundedRectangle (cornerRadius: 6))
                VStack (alignment: .leading, spacing: 1) {
                    Text (text).font (.system (size: 16, weight: .bold, design: .serif))
                    Text (detail + (Reward.givesBooster (level) ? " and a booster" : "")).font (.caption).foregroundStyle (.white.opacity (0.6))
                }
                Spacer ()
                Image (systemName: isReached ? "checkmark.circle.fill" : "lock.fill").foregroundStyle (isReached ? Color.gold : .white.opacity (0.35))
            }
            .padding (8)
            .opacity (isReached ? 1 : 0.75)
            .background (.white.opacity (isReached ? 0.1 : 0.04), in: RoundedRectangle (cornerRadius: 10))
            .contentShape (Rectangle ())
        }
        .buttonStyle (.plain)
        .allowsHitTesting (card != nil)
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("Level \(level). \(text). \(detail)\(Reward.givesBooster (level) ? " and a booster" : ""). \(isReached ? "Earned" : "Not earned yet")")
    }
}

// MARK: - LookView

/// A small picture of a look.
struct LookView: View {
    let look: Look

    var body: some View {
        switch look.kind {
        case .back:  Image (look.id).interpolation (.none).resizable ().frame (width: 68, height: 102)
        case .board: Color.clear.frame (width: 68, height: 102).overlay { Image (look.id).interpolation (.none).resizable ().scaledToFill () }.clipped ()
        case .frame: CardView (card: Card.named ("Achilles")!, width: 68).environment (\.cardFrame, look.id).allowsHitTesting (false).accessibilityHidden (true)
        }
    }
}

extension EnvironmentValues {
    /// The card frame look in use.
    @Entry var cardFrame = "frame_classic"
    /// All 36 stars give the Labour cards gold frames.
    @Entry var hasGoldLabours = false
}

// MARK: - GainView

/// The XP and rewards from a finished match.
struct GainView: View {
    let gain: Gain
    let profile: Profile

    var body: some View {
        VStack (spacing: 12) {
            if gain.xp > 0 {
                Text ("+\(gain.xp) XP\(gain.multiplier > 1 ? "  (\(gain.multiplier == 2 ? "doubled" : "tripled"))" : "")")
                    .font (.system (size: 20, weight: .black, design: .rounded)).foregroundStyle (Color.gold)
            }
            LevelBar (profile: profile)
            if let league = gain.league {
                HStack (spacing: 10) {
                    Image ("league_\(league.rawValue)").interpolation (.none).resizable ().frame (width: 52, height: 52)
                    Text ("You reached the \(league.name) League!").font (.system (size: 18, weight: .black, design: .serif)).foregroundStyle (Color.gold)
                }
            } else if let points = gain.points {
                Text ("\(points >= 0 ? "+" : "")\(points) league points, \(profile.leaguePoints) in all").font (.subheadline.weight (.semibold)).foregroundStyle (.white.opacity (0.85))
            }
            ForEach (gain.achievements) { achievement in
                HStack (spacing: 8) {
                    Image (achievement.picture).interpolation (.none).resizable ().frame (width: 30, height: 30).clipShape (Circle ())
                    Text ("Achievement: \(achievement.name)").font (.subheadline.weight (.semibold)).foregroundStyle (Color.gold)
                }
            }
            if gain.to > gain.from {
                Text ("Level \(gain.to)!").font (.system (size: 26, weight: .black, design: .serif)).foregroundStyle (.white)
            }
            if gain.rewards.count > 2 {
                ScrollView (.horizontal, showsIndicators: false) { rewards.padding (4) }.centeredWhenShort ()
            } else if !gain.rewards.isEmpty { rewards }
            if gain.to > gain.from {
                if gain.boosters > 0 {
                    Label ("You also earned a booster", systemImage: "bolt.circle.fill").font (.footnote.weight (.semibold)).foregroundStyle (Color.gold)
                }
            } else if gain.laurels > 0 {
                Label ("A new laurel", systemImage: "laurel.leading").font (.headline).foregroundStyle (Color.gold)
            }
        }
    }

    private var rewards: some View {
        HStack (spacing: 10) { ForEach (Array (gain.rewards.enumerated ()), id: \.offset) { reward ($0.element) } }
    }

    @ViewBuilder private func reward (_ reward: Reward) -> some View {
        switch reward {
        case .card (let name):
            if let card = Card.named (name) { CardView (card: card, width: 112) }
        case .look (let id):
            if let look = Look.named (id) {
                VStack (spacing: 6) { LookView (look: look); Text (look.name).font (.caption.weight (.semibold)).foregroundStyle (.white) }
            }
        case .title (let title):
            VStack (spacing: 2) {
                Text ("New title").font (.caption).foregroundStyle (.white.opacity (0.7))
                Text (title).font (.system (size: 24, weight: .black, design: .serif)).foregroundStyle (Color.gold)
            }
            .padding (.horizontal, 16).padding (.vertical, 10)
            .background (.white.opacity (0.08), in: RoundedRectangle (cornerRadius: 10))
        }
    }
}
