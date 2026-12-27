import SwiftUI

// MARK: - OnlineLobbyView

/// Signs in to Game Center, finds an opponent, then shows the board.
struct OnlineLobbyView: View {
    @ObservedObject private var gameCenter = GameCenter.shared
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingHelp = false

    var body: some View {
        if gameCenter.status == .signedIn {
            Lobby ()
        } else {
            ZStack {
                Backdrop (name: "menu_bg", dim: 0.4)
                VStack (spacing: 16) {
                    switch gameCenter.status {
                    case .restricted:
                        message ("Online play is turned off for this Game Center account.")
                    case .signedOut:
                        LobbyTitle (text: "Play Online")
                        message (isShowingHelp ? "Check your internet connection. Then open the Settings app, find Game Center, and sign in there."
                                               : "Sign in to Game Center to play other people. It's free.")
                        if !isShowingHelp {
                            Button ("Sign In") { isShowingHelp = !gameCenter.signIn () }
                                .buttonStyle (OlympusButtonStyle (prominent: true))
                        }
                    default:
                        LobbyTitle (text: "Connecting to Game Center…")
                        ProgressView ().controlSize (.large).tint (.gold)
                    }
                    Button ("Back") { dismiss () }
                }
                .buttonStyle (OlympusButtonStyle ())
                .olympusPanel ()
            }
            .preferredColorScheme (.dark)
            .onAppear { gameCenter.start () }
        }
    }

    private func message (_ text: String) -> some View {
        Text (text).foregroundStyle (.white.opacity (0.85)).multilineTextAlignment (.center)
    }
}

private struct LobbyTitle: View {
    let text: String

    var body: some View {
        Text (text)
            .font (.system (size: 24, weight: .black, design: .serif))
            .foregroundStyle (Color.gold)
            .multilineTextAlignment (.center)
    }
}

private struct Lobby: View {
    @StateObject private var manager = MultiplayerManager (deck: Player.shared.deck.cards, back: Player.shared.look (.back).id, league: Player.shared.profile.league) { GameCenterLink () }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var code = ""
    @State private var isEnteringCode = false
    @State private var isTakingLong = false
    @State private var isPlayingAI = false

    var body: some View {
        screen.onChange (of: scenePhase) { _, phase in
            if phase == .background { manager.didEnterBackground () }
            if phase == .active { manager.willEnterForeground () }
        }
    }

    @ViewBuilder private var screen: some View {
        if manager.state == .matched {
            GameBoardView (mode: .online (manager))
        } else if isPlayingAI {
            GameBoardView (mode: .ai (.hero))
        } else {
            ZStack {
                Backdrop (name: "menu_bg", dim: 0.4)
                VStack (spacing: 16) { content }
                    .buttonStyle (OlympusButtonStyle ())
                    .olympusPanel ()
            }
            .preferredColorScheme (.dark)
        }
    }

    @ViewBuilder private var content: some View {
        switch manager.state {
        case .idle:
            if isEnteringCode {
                title ("Join a friend")
                TextField ("CODE", text: $code)
                    .font (.system (size: 34, weight: .black, design: .monospaced))
                    .multilineTextAlignment (.center)
                    .textInputAutocapitalization (.characters)
                    .autocorrectionDisabled ()
                    .submitLabel (.join)
                    .onSubmit { manager.joinPrivate (code: code) }
                    .padding (10)
                    .background (.black.opacity (0.35), in: RoundedRectangle (cornerRadius: 8))
                Button ("Join") { manager.joinPrivate (code: code) }
                    .buttonStyle (OlympusButtonStyle (prominent: true))
                    .disabled (code.trimmingCharacters (in: .whitespaces).count < 5)
                Button ("Back") { isEnteringCode = false }
            } else {
                title ("Play Online")
                LeagueBadge (profile: Player.shared.profile)
                Button ("Find an Opponent") { manager.findMatch () }.buttonStyle (OlympusButtonStyle (prominent: true))
                Button ("Invite a Friend") { manager.hostPrivate () }
                Button ("Enter a Code") { code = ""; isEnteringCode = true }
                Button ("Back") { dismiss () }
                Text ("Matches with a friend's code don't change your league.")
                    .font (.footnote).foregroundStyle (.white.opacity (0.6)).multilineTextAlignment (.center)
            }

        case .searching:
            title ("Searching for an opponent…")
            ProgressView ().controlSize (.large).tint (.gold)
            if isTakingLong {
                Text ("It's quiet on Olympus right now. Invite a friend, or play the AI.")
                    .font (.subheadline).foregroundStyle (.white.opacity (0.8)).multilineTextAlignment (.center)
                Button ("Invite a Friend") { manager.hostPrivate () }
                Button ("Play the AI") { manager.cancelSearch (); isPlayingAI = true }
            }
            Button ("Cancel") { manager.cancelSearch () }
                .task {
                    isTakingLong = false
                    try? await Task.sleep (for: .seconds (15))
                    if !Task.isCancelled { withAnimation { isTakingLong = true } }
                }

        case .hosting (let code):
            title ("Your code")
            Text (code)
                .font (.system (size: 44, weight: .black, design: .monospaced))
                .foregroundStyle (.white)
                .textSelection (.enabled)
                .accessibilityLabel (code.map (String.init).joined (separator: " "))
            Text ("Your friend taps Play Online, then Enter a Code. Keep this screen open.")
                .font (.subheadline).foregroundStyle (.white.opacity (0.8)).multilineTextAlignment (.center)
            ShareLink ("Send Code", item: "Face me in OLYMPUS! Tap Play Online, then Enter a Code: \(code)")
                .buttonStyle (OlympusButtonStyle (prominent: true))
            Button ("Cancel") { manager.cancelSearch () }

        case .joining (let code):
            title ("Joining \(code)…")
            ProgressView ().controlSize (.large).tint (.gold)
            Button ("Cancel") { manager.cancelSearch () }

        case .failed (let reason):
            title ("Couldn't connect")
            Text (reason).foregroundStyle (.white.opacity (0.85)).multilineTextAlignment (.center)
            Button ("Back") { manager.cancelSearch () }

        case .matched:
            EmptyView ()
        }
    }

    private func title (_ text: String) -> some View { LobbyTitle (text: text) }
}
