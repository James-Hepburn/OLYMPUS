import SwiftUI

// MARK: - LaboursView

/// The map of the Twelve Labours, from the hills of Nemea down to the underworld.
struct LaboursView: View {
    @ObservedObject private var player = Player.shared
    @State private var opened: Labour?
    @State private var fighting: Labour?

    private var profile: Profile { player.profile }
    /// The first one not won yet, which the map scrolls to.
    private var current: Int { min (profile.laboursWon + 1, Labour.all.count) }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack (spacing: 0) {
                    header
                    map
                }
                .frame (maxWidth: .infinity)
            }
            .onAppear { scroll.scrollTo (current, anchor: .center) }
        }
        .background (Color.night)
        .navigationTitle ("The Twelve Labours")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .sheet (item: $opened) { labour in
            LabourSheet (labour: labour) { opened = nil; fighting = labour }
        }
        .fullScreenCover (item: $fighting) { GameBoardView (mode: .labour ($0)) }
    }

    private var header: some View {
        VStack (spacing: 6) {
            Label ("\(profile.stars) of \(Labour.maxStars) stars", systemImage: "star.fill").font (.headline).foregroundStyle (Color.gold)
            Text (nextPrize).font (.footnote).foregroundStyle (.white.opacity (0.75)).multilineTextAlignment (.center)
        }
        .padding ()
        .accessibilityElement (children: .combine)
    }

    private var nextPrize: String {
        if let look = Look.all.filter ({ $0.stars > profile.stars }).min (by: { $0.stars < $1.stars }) {
            return "\(look.stars) stars earn the \(look.name) \(look.kind == .back ? "card back" : "board")."
        }
        return profile.stars < Labour.maxStars ? "All \(Labour.maxStars) stars earn gold frames for your Labour cards." : "Every star earned. Your Labour cards have gold frames."
    }

    // MARK: Map

    /// Where each Labour stands, as a share of the map's width and height.
    private static let places: [CGPoint] = Labour.all.map { labour in
        CGPoint (x: [0.26, 0.6, 0.76, 0.42] [(labour.id - 1) % 4], y: 0.045 + 0.082 * Double (labour.id - 1))
    }

    private var map: some View {
        Image ("labours_map").interpolation (.none).resizable ()
            .aspectRatio (0.25, contentMode: .fit)
            .accessibilityHidden (true)
            .overlay {
                GeometryReader { geo in
                    let points = Self.places.map { CGPoint (x: $0.x * geo.size.width, y: $0.y * geo.size.height) }
                    path (points, through: points.count).stroke (.black.opacity (0.45), style: StrokeStyle (lineWidth: 5, lineCap: .round, dash: [1, 12]))
                    path (points, through: current).stroke (Color.gold, style: StrokeStyle (lineWidth: 5, lineCap: .round, dash: [1, 12]))
                    ForEach (Labour.all) { labour in
                        node (labour).position (points [labour.id - 1])
                    }
                }
            }
            // Gives the scroll view something to scroll to at each stop.
            .background {
                VStack (spacing: 0) { ForEach (Labour.all) { Color.clear.id ($0.id) } }
            }
            .frame (maxWidth: 560)
    }

    private func path (_ points: [CGPoint], through count: Int) -> Path {
        Path { p in
            p.move (to: points [0])
            for i in 1..<max (count, 1) {
                let a = points [i - 1], b = points [i], middle = (a.y + b.y) / 2
                p.addCurve (to: b, control1: CGPoint (x: a.x, y: middle), control2: CGPoint (x: b.x, y: middle))
            }
        }
    }

    private func node (_ labour: Labour) -> some View {
        let isOpen = profile.isOpen (labour), stars = profile.stars (of: labour)
        return Button { opened = labour } label: {
            VStack (spacing: 3) {
                Image (labour.card.imageName).interpolation (.none).resizable ()
                    .frame (width: 66, height: 66)
                    .saturation (isOpen ? 1 : 0)
                    .overlay { if !isOpen { Color.black.opacity (0.55); Image (systemName: "lock.fill").foregroundStyle (.white.opacity (0.8)) } }
                    .clipShape (Circle ())
                    .overlay { Circle ().strokeBorder (isOpen ? Color.gold : .white.opacity (0.35), lineWidth: labour.id == current ? 5 : 3) }
                    .shadow (color: labour.id == current ? Color.gold : .black.opacity (0.6), radius: labour.id == current ? 10 : 4)
                    .overlay (alignment: .topLeading) {
                        Text ("\(labour.id)").font (.system (size: 14, weight: .black, design: .rounded)).foregroundStyle (.white)
                            .frame (width: 25, height: 25).background (Color.panel, in: Circle ())
                            .overlay { Circle ().strokeBorder (Color.gold.opacity (0.7), lineWidth: 1.5) }
                            .offset (x: -4, y: -4)
                    }
                Text (labour.name).font (.system (size: 13, weight: .bold, design: .serif)).foregroundStyle (.white)
                    .padding (.horizontal, 8).padding (.vertical, 3)
                    .background (.black.opacity (0.65), in: Capsule ())
                if stars > 0 { StarRow (stars: stars, size: 13) }
            }
            .fixedSize ()
        }
        .buttonStyle (.plain)
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("Labour \(labour.id), \(labour.name)")
        .accessibilityValue (isOpen ? "\(stars.nonzeroBitCount) of 3 stars" : "Locked")
    }
}

// MARK: - StarRow

/// Three stars. `stars` has one bit for each.
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 26

    var body: some View {
        HStack (spacing: size * 0.15) {
            ForEach (0..<3) { i in
                let isEarned = stars & (1 << i) != 0
                Image (systemName: isEarned ? "star.fill" : "star").foregroundStyle (isEarned ? Color.gold : .white.opacity (0.6))
            }
        }
        .font (.system (size: size, weight: .bold))
        .shadow (color: .black, radius: 2)
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("\(stars.nonzeroBitCount) of 3 stars")
    }
}

/// What each star asks for, ticked off as they are earned.
struct StarGoals: View {
    let labour: Labour
    let stars: Int

    var body: some View {
        VStack (alignment: .leading, spacing: 8) {
            ForEach (Array (["Win", "Win with \(Labour.healthGoal) or more health", labour.goal].enumerated ()), id: \.offset) { i, text in
                let isEarned = stars & (1 << i) != 0
                Label { Text (text).foregroundStyle (.white.opacity (isEarned ? 1 : 0.75)) } icon: {
                    Image (systemName: isEarned ? "star.fill" : "star").foregroundStyle (isEarned ? Color.gold : .white.opacity (0.5))
                }
                .font (.subheadline.weight (.semibold))
                .accessibilityElement (children: .ignore)
                .accessibilityLabel ("\(text). \(isEarned ? "Earned" : "Not earned yet")")
            }
        }
    }
}

// MARK: - LabourSheet

/// The twist, the stars and the prize, before the fight.
private struct LabourSheet: View {
    let labour: Labour
    let onFight: () -> Void
    @ObservedObject private var player = Player.shared

    var body: some View {
        let stars = player.profile.stars (of: labour), isOpen = player.profile.isOpen (labour)
        ScrollView {
            VStack (spacing: 16) {
                VStack (spacing: 2) {
                    Text ("Labour \(labour.id)").font (.subheadline.weight (.semibold)).foregroundStyle (.white.opacity (0.7))
                    Text (labour.name).font (.system (size: 26, weight: .black, design: .serif)).foregroundStyle (Color.gold)
                        .lineLimit (1).minimumScaleFactor (0.7)
                }
                Text (labour.twist).foregroundStyle (.white).multilineTextAlignment (.center).fixedSize (horizontal: false, vertical: true)
                HStack (alignment: .top, spacing: 18) {
                    VStack (spacing: 6) {
                        CardView (card: labour.card, width: 112)
                        Text (stars > 0 ? "Card won" : "+\(labour.xp) XP").font (.footnote.weight (.bold)).foregroundStyle (Color.gold)
                    }
                    StarGoals (labour: labour, stars: stars).frame (maxWidth: .infinity, alignment: .leading).padding (.top, 6)
                }
                if isOpen {
                    Button ("Fight", action: onFight).buttonStyle (OlympusButtonStyle (prominent: true))
                    Text ("Your deck: \(player.deck.name)").font (.footnote).foregroundStyle (.white.opacity (0.6))
                } else {
                    Label ("Win Labour \(labour.id - 1) first", systemImage: "lock.fill").font (.headline).foregroundStyle (.white.opacity (0.7)).frame (height: 52)
                }
            }
            .padding (22)
            .frame (maxWidth: 480)
            .frame (maxWidth: .infinity)
        }
        .background (Color.panel)
        .presentationDetents ([.height (510)])
        .presentationDragIndicator (.visible)
        .preferredColorScheme (.dark)
    }
}

#Preview { NavigationStack { LaboursView () } }
