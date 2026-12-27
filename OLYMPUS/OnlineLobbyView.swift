import SwiftUI

// MARK: - OnlineLobbyView

/// Finds an online opponent, then shows the board.
struct OnlineLobbyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if FirebaseTransport.isAvailable {
            Lobby ()
        } else {
            ZStack {
                Backdrop (name: "menu_bg", dim: 0.4)
                VStack (spacing: 16) {
                    Text ("Online play isn't available in this build.").foregroundStyle (.white).multilineTextAlignment (.center)
                    Button ("Back") { dismiss () }.buttonStyle (OlympusButtonStyle ())
                }
                .olympusPanel ()
            }
        }
    }
}

private struct Lobby: View {
    @StateObject private var manager = MultiplayerManager (transport: FirebaseTransport ())
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var code = ""
    @State private var isEnteringCode = false
    @State private var isTakingLong = false
    @State private var isPlayingAI = false

    var body: some View {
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
            .onChange (of: scenePhase) { _, phase in
                // Don't match a player who has left the app. (A private room stays up,
                // because hosts leave the app to send the code.)
                if phase == .background && manager.state == .searching { manager.cancelSearch () }
            }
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
                Button ("Find an Opponent") { manager.findMatch () }.buttonStyle (OlympusButtonStyle (prominent: true))
                Button ("Invite a Friend") { manager.hostPrivate () }
                Button ("Enter a Code") { code = ""; isEnteringCode = true }
                Button ("Back") { dismiss () }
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

        case .joining:
            title ("Joining…")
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

    private func title (_ text: String) -> some View {
        Text (text)
            .font (.system (size: 24, weight: .black, design: .serif))
            .foregroundStyle (Color.gold)
            .multilineTextAlignment (.center)
    }
}
