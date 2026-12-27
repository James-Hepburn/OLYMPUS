import SwiftUI

// MARK: - ContentView

/// The main menu.
struct ContentView: View {

    private enum Page: Hashable { case howToPlay, collection, level, labours, glory, shop }

    @State private var path: [Page] = []
    @State private var isChoosingDifficulty = false
    @State private var difficulty: Difficulty?
    @State private var isOnline = false
    @State private var isGuided = false
    @State private var isShowingSettings = false
    @ObservedObject private var player = Player.shared
    @ObservedObject private var store = Store.shared
    @AppStorage("hasSeenGuide") private var hasSeenGuide = false

    var body: some View {
        NavigationStack (path: $path) {
            ZStack {
                Backdrop (name: "menu_bg", dim: 0.1)
                VStack (spacing: 14) {
                    Spacer ()
                    OlympusTitle ()
                    Text (record).font (.subheadline.weight (.semibold)).foregroundStyle (.white.opacity (0.85))
                    Spacer ()
                    Spacer ()
                    Button { path = [.level] } label: {
                        LevelBar (profile: player.profile)
                            .padding (12)
                            .background (Color.panel.opacity (0.9), in: RoundedRectangle (cornerRadius: 8))
                            .overlay { RoundedRectangle (cornerRadius: 8).strokeBorder (Color.gold.opacity (0.45), lineWidth: 1.5) }
                            .frame (maxWidth: 280)
                    }
                    .buttonStyle (.plain)
                    .accessibilityHint ("Shows levels, boosters and looks")
                    Button ("Play") { play () }.buttonStyle (OlympusButtonStyle (prominent: true))
                    Button ("The Twelve Labours") { path = [.labours] }
                    Button ("Play Online") { isOnline = true }
                    Button ("How to Play") { path = [.howToPlay] }
                    Button ("Cards & Decks") { path = [.collection] }
                }
                .buttonStyle (OlympusButtonStyle ())
                .padding (.horizontal, 24)
                .padding (.bottom, 36)
                // Keeps the title clear of the settings button on small screens.
                .padding (.top, 48)
            }
            .overlay (alignment: .topTrailing) {
                Button { isShowingSettings = true } label: { Image (systemName: "gearshape.fill") }
                    .buttonStyle (OlympusButtonStyle (compact: true))
                    .padding ()
                    .accessibilityLabel ("Settings")
            }
            .overlay (alignment: .topLeading) {
                HStack (spacing: 10) {
                    Button { path = [.glory] } label: { Image (systemName: "trophy.fill") }.accessibilityLabel ("Glory")
                    if store.isOpen { Button { path = [.shop] } label: { Image (systemName: "bag.fill") }.accessibilityLabel ("Shop") }
                }
                .buttonStyle (OlympusButtonStyle (compact: true))
                .padding ()
            }
            .onAppear { store.retry () }
            .toolbar (.hidden, for: .navigationBar)
            .navigationDestination (for: Page.self) { page in
                switch page {
                case .howToPlay: HowToPlayView { isGuided = true }
                case .collection: CollectionView ()
                case .level:     LevelView ()
                case .labours:   LaboursView ()
                case .glory:     GloryView ()
                case .shop:      ShopView ()
                }
            }
        }
        .tint (.gold)
        .preferredColorScheme (.dark)
        .sheet (isPresented: $isChoosingDifficulty) {
            DifficultyPicker { choice in
                isChoosingDifficulty = false
                difficulty = choice
            }
        }
        .sheet (isPresented: $isShowingSettings) { SettingsView () }
        .fullScreenCover (item: $difficulty) { GameBoardView (mode: .ai ($0)) }
        .fullScreenCover (isPresented: $isGuided) { GameBoardView (mode: .guided) }
        .fullScreenCover (isPresented: $isOnline) { OnlineLobbyView () }
    }

    private var record: String {
        guard player.played > 0 else { return "May the gods favour you." }
        let streak = player.streak > 1 ? "  •  \(player.streak) in a row" : ""
        return "\(player.profile [.wins]) won, \(player.profile [.losses]) lost\(streak)"
    }

    /// A newcomer's first match is the guided one. Quitting it is enough to be done with it.
    private func play () {
        if player.played == 0 && !hasSeenGuide { hasSeenGuide = true; isGuided = true }
        else { isChoosingDifficulty = true }
    }
}

// MARK: - DifficultyPicker

struct DifficultyPicker: View {
    let onPick: (Difficulty) -> Void

    var body: some View {
        VStack (spacing: 12) {
            Text ("Choose your opponent")
                .font (.system (size: 22, weight: .black, design: .serif))
                .foregroundStyle (Color.gold)
                .padding (.bottom, 4)
            ForEach (Difficulty.allCases) { level in
                Button { onPick (level) } label: {
                    HStack (spacing: 14) {
                        Image (["soldier", "heracles", "zeus"] [Difficulty.allCases.firstIndex (of: level)!])
                            .interpolation (.none).resizable ().frame (width: 60, height: 60)
                            .clipShape (RoundedRectangle (cornerRadius: 8))
                        VStack (alignment: .leading, spacing: 2) {
                            Text (level.title).font (.system (size: 19, weight: .bold, design: .serif))
                            Text (level.subtitle).font (.footnote).foregroundStyle (.white.opacity (0.7))
                        }
                        Spacer ()
                        Image (systemName: "chevron.right").foregroundStyle (.white.opacity (0.4))
                    }
                    .foregroundStyle (.white)
                    .padding (10)
                    .background (.white.opacity (0.07), in: RoundedRectangle (cornerRadius: 12))
                }
                .buttonStyle (.plain)
            }
        }
        .padding (20)
        .frame (maxWidth: .infinity, maxHeight: .infinity)
        .background (Color.panel)
        .presentationDetents ([.height (370)])
        .presentationDragIndicator (.visible)
    }
}

// MARK: - SettingsView

struct SettingsView: View {
    @AppStorage(Setting.sound) private var sound = true
    @AppStorage(Setting.haptics) private var haptics = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Toggle ("Sound effects", isOn: $sound)
                Toggle ("Vibration", isOn: $haptics)
            }
            .navigationTitle ("Settings")
            .navigationBarTitleDisplayMode (.inline)
            .toolbar { Button ("Done") { dismiss () } }
        }
        .tint (.orange)
        .presentationDetents ([.height (240)])
        .preferredColorScheme (.dark)
    }
}

#Preview { ContentView () }
