import AVFoundation
import UIKit

// MARK: - Settings

enum Setting {
    static let sound = "soundEnabled"
    static let haptics = "hapticsEnabled"
}

// MARK: - Feedback

/// Plays sound effects and haptics, respecting the player's settings.
final class Feedback {
    static let shared = Feedback ()

    enum Sound: String, CaseIterable {
        case tap, card, spell, attack, hit, shield, death, heal, turn, error, win, lose
    }

    private var players: [Sound: AVAudioPlayer] = [:]
    private let impact = UIImpactFeedbackGenerator (style: .medium)
    private let notice = UINotificationFeedbackGenerator ()

    private init () {
        UserDefaults.standard.register (defaults: [Setting.sound: true, Setting.haptics: true])
        // `.ambient` obeys the silent switch and doesn't stop the player's own music.
        try? AVAudioSession.sharedInstance ().setCategory (.ambient)
        for sound in Sound.allCases {
            guard let url = Bundle.main.url (forResource: sound.rawValue, withExtension: "wav") else { continue }
            players [sound] = try? AVAudioPlayer (contentsOf: url)
            players [sound]?.volume = 0.6
            players [sound]?.prepareToPlay ()
        }
    }

    func play (_ sound: Sound) {
        if UserDefaults.standard.bool (forKey: Setting.sound), let player = players [sound] {
            player.currentTime = 0
            player.play ()
        }
        guard UserDefaults.standard.bool (forKey: Setting.haptics) else { return }
        switch sound {
        case .hit, .death: impact.impactOccurred ()
        case .card, .spell, .shield: impact.impactOccurred (intensity: 0.6)
        case .win:   notice.notificationOccurred (.success)
        case .lose:  notice.notificationOccurred (.warning)
        case .error: notice.notificationOccurred (.error)
        default: break
        }
    }
}
