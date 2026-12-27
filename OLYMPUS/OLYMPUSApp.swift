import SwiftUI

// MARK: - OLYMPUSApp

/// Firebase is set up the first time online play is opened (see `FirebaseTransport`), so
/// VS AI works, and starts faster, without it.
@main
struct OLYMPUSApp: App {
    @State private var isLoading = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                if isLoading { LaunchScreenView () } else { ContentView () }
            }
            .task {
                try? await Task.sleep (for: .seconds (1.4))
                withAnimation (.easeInOut (duration: 0.4)) { isLoading = false }
            }
        }
    }
}
