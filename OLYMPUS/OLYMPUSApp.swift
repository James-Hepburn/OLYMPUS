import SwiftUI

// MARK: - OLYMPUSApp

@main
struct OLYMPUSApp: App {
    @State private var isLoading = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                #if DEBUG
                if let demo = Demo.current { demo } else if isLoading { LaunchScreenView () } else { ContentView () }
                #else
                if isLoading { LaunchScreenView () } else { ContentView () }
                #endif
            }
            .task {
                try? await Task.sleep (for: .seconds (1.4))
                withAnimation (.easeInOut (duration: 0.4)) { isLoading = false }
            }
        }
    }
}
