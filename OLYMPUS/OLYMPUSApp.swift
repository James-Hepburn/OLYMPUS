import SwiftUI

// MARK: - OLYMPUSApp

@main
struct OLYMPUSApp: App {
    @State private var isLoading = true
    @ObservedObject private var player = Player.shared

    var body: some Scene {
        WindowGroup {
            ZStack {
                #if DEBUG
                if let demo = Demo.current { demo } else if isLoading { LaunchScreenView () } else { ContentView () }
                #else
                if isLoading { LaunchScreenView () } else { ContentView () }
                #endif
            }
            .environment (\.cardFrame, player.look (.frame).id)
            .environment (\.hasGoldLabours, player.profile.stars == Labour.maxStars)
            .task {
                if UserDefaults.standard.string (forKey: "testXP") == nil { GameCenter.shared.start () }
                Store.shared.start ()
                try? await Task.sleep (for: .seconds (1.4))
                withAnimation (.easeInOut (duration: 0.4)) { isLoading = false }
            }
        }
    }
}
