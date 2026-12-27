import SwiftUI

// MARK: - ContentView

/// The main menu.
struct ContentView: View {

    private enum Page: Hashable { case howToPlay, allCards }

    @State private var path: [Page] = []
    @State private var isChoosingDifficulty = false
    @State private var difficulty: Difficulty?
    @State private var isOnline = false
    @State private var isShowingSettings = false
    @State private var stats = PlayerStats.current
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
                    Button ("Play") { isChoosingDifficulty = true }.buttonStyle (OlympusButtonStyle (prominent: true))
                    Button ("Play Online") { isOnline = true }
                    Button ("How to Play") { hasSeenGuide = true; path = [.howToPlay] }
                        .overlay (alignment: .topTrailing) {
                            if !hasSeenGuide {
                                Text ("NEW HERE?").font (.caption2.bold ()).foregroundStyle (.white)
                                    .padding (.horizontal, 7).padding (.vertical, 3)
                                    .background (.red, in: Capsule ()).offset (x: 8, y: -8)
                            }
                        }
                    Button ("Card Collection") { path = [.allCards] }
                }
                .buttonStyle (OlympusButtonStyle ())
                .padding (.horizontal, 24)
                .padding (.bottom, 36)
            }
            .overlay (alignment: .topTrailing) {
                Button { isShowingSettings = true } label: { Image (systemName: "gearshape.fill") }
                    .buttonStyle (OlympusButtonStyle (compact: true))
                    .padding ()
                    .accessibilityLabel ("Settings")
            }
            .toolbar (.hidden, for: .navigationBar)
            .navigationDestination (for: Page.self) { page in
                switch page {
                case .howToPlay: HowToPlayView ()
                case .allCards:  AllCardsView ()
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
        .fullScreenCover (item: $difficulty, onDismiss: refresh) { GameBoardView (mode: .ai ($0)) }
        .fullScreenCover (isPresented: $isOnline, onDismiss: refresh) { OnlineLobbyView () }
    }

    private var record: String {
        guard stats.played > 0 else { return "May the gods favour you." }
        let streak = stats.streak > 1 ? "  •  \(stats.streak) in a row" : ""
        return "\(stats.wins) won, \(stats.losses) lost\(streak)"
    }

    private func refresh () { stats = PlayerStats.current }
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
