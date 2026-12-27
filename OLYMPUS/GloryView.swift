import SwiftUI

// MARK: - LeagueBadge

/// The player's league and the way to the next one.
struct LeagueBadge: View {
    let profile: Profile

    var body: some View {
        let league = profile.league, points = profile.leaguePoints
        HStack (spacing: 12) {
            Image ("league_\(league.rawValue)").interpolation (.none).resizable ().frame (width: 56, height: 56)
            VStack (alignment: .leading, spacing: 5) {
                HStack {
                    Text ("\(league.name) League").font (.system (size: 18, weight: .black, design: .serif)).foregroundStyle (Color.gold)
                    Spacer ()
                    Text ("\(points)").font (.system (size: 17, weight: .heavy, design: .rounded))
                }
                if let next = league.next {
                    ProgressView (value: Double (points - league.points), total: Double (next.points - league.points)).tint (Color.gold)
                    Text ("\(next.points - points) points to \(next.name)").font (.caption).foregroundStyle (.white.opacity (0.7))
                } else {
                    Text ("The highest league of all").font (.caption).foregroundStyle (.white.opacity (0.7))
                }
            }
        }
        .foregroundStyle (.white)
        .padding (12)
        .background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
        .accessibilityElement (children: .ignore)
        .accessibilityLabel ("\(league.name) League, \(points) points" + (league.next.map { ". \($0.points - points) points to \($0.name)" } ?? ""))
    }
}

// MARK: - GloryView

/// The leagues and the achievements.
struct GloryView: View {
    @ObservedObject private var player = Player.shared
    @State private var isShowingHelp = false

    private var profile: Profile { player.profile }

    var body: some View {
        ScrollView {
            VStack (alignment: .leading, spacing: 16) {
                LeagueBadge (profile: profile)
                HStack (spacing: 0) {
                    ForEach (League.allCases, id: \.self) { league in
                        VStack (spacing: 3) {
                            Image ("league_\(league.rawValue)").interpolation (.none).resizable ().aspectRatio (1, contentMode: .fit).frame (maxWidth: 44)
                                .saturation (profile.league >= league ? 1 : 0).opacity (profile.league >= league ? 1 : 0.45)
                            Text (league.name).font (.system (size: 11, weight: .semibold)).lineLimit (1).minimumScaleFactor (0.7)
                            Text ("\(league.points)").font (.system (size: 11)).foregroundStyle (.white.opacity (0.6))
                        }
                        .frame (maxWidth: .infinity)
                        .accessibilityElement (children: .combine)
                    }
                }
                Text ("Beat strangers online to climb: 30 points for a win, more against a higher league. A loss costs \(League.loss), but you never drop out of a league.")
                    .font (.footnote).foregroundStyle (.white.opacity (0.7))
                Button ("See the Top Players") { open (.leaderboards) }.buttonStyle (OlympusButtonStyle (compact: true)).frame (maxWidth: .infinity)

                HStack {
                    Text ("Achievements").font (.system (size: 20, weight: .black, design: .serif)).foregroundStyle (Color.gold).accessibilityAddTraits (.isHeader)
                    Spacer ()
                    Text ("\(Achievement.all.filter { $0.isDone (profile) }.count) of \(Achievement.all.count)").font (.subheadline.weight (.semibold)).foregroundStyle (.white.opacity (0.7))
                }
                .padding (.top, 6)
                VStack (spacing: 8) { ForEach (Achievement.all) { row ($0) } }
                Button ("Open Game Center") { open (.achievements) }.buttonStyle (OlympusButtonStyle (compact: true)).frame (maxWidth: .infinity)
            }
            .padding ()
            .frame (maxWidth: 560)
            .frame (maxWidth: .infinity)
        }
        .foregroundStyle (.white)
        .background (Color.night)
        .navigationTitle ("Glory")
        .navigationBarTitleDisplayMode (.inline)
        .toolbarColorScheme (.dark, for: .navigationBar)
        .alert ("Game Center", isPresented: $isShowingHelp) { Button ("OK") {} } message: {
            Text ("Open the Settings app, find Game Center, and sign in there.")
        }
    }

    private func open (_ page: GameCenter.Page) { isShowingHelp = !GameCenter.shared.open (page) }

    private func row (_ achievement: Achievement) -> some View {
        let isDone = achievement.isDone (profile), value = achievement.value (profile)
        return HStack (spacing: 12) {
            Image (achievement.picture).interpolation (.none).resizable ().frame (width: 46, height: 46)
                .saturation (isDone ? 1 : 0).opacity (isDone ? 1 : 0.6)
                .clipShape (Circle ()).overlay { Circle ().strokeBorder (isDone ? Color.gold : .white.opacity (0.3), lineWidth: 2) }
            VStack (alignment: .leading, spacing: 1) {
                Text (achievement.name).font (.system (size: 16, weight: .bold, design: .serif))
                Text (achievement.task).font (.caption).foregroundStyle (.white.opacity (0.65))
            }
            Spacer (minLength: 0)
            if isDone { Image (systemName: "checkmark.circle.fill").foregroundStyle (Color.gold).accessibilityLabel ("Done") }
            else if achievement.goal > 1 { Text ("\(value)/\(achievement.goal)").font (.footnote.weight (.semibold).monospacedDigit ()).foregroundStyle (.white.opacity (0.7)) }
        }
        .padding (8)
        .background (.white.opacity (isDone ? 0.1 : 0.04), in: RoundedRectangle (cornerRadius: 10))
        .accessibilityElement (children: .combine)
    }
}
