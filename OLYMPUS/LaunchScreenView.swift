import SwiftUI

// MARK: - LaunchScreenView

/// A short title card. Uses the menu's backdrop so it flows straight into the menu.
struct LaunchScreenView: View {
    @State private var isShown = false

    var body: some View {
        ZStack {
            Backdrop (name: "menu_bg", dim: 0.1)
            VStack (spacing: 12) {
                OlympusTitle ()
                Text ("May the gods favour you.").foregroundStyle (.white.opacity (0.8))
            }
            .scaleEffect (isShown ? 1 : 0.9)
            .opacity (isShown ? 1 : 0)
        }
        .onAppear { withAnimation (.easeOut (duration: 0.5)) { isShown = true } }
    }
}
