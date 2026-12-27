import SwiftUI

// Shared colours and controls, so every screen looks like the same game.

extension Color {
    init (hex: String) {
        let hex = hex.trimmingCharacters (in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner (string: hex).scanHexInt64 (&int)
        self.init (red: Double ((int >> 16) & 0xFF) / 255,
                   green: Double ((int >> 8) & 0xFF) / 255,
                   blue: Double (int & 0xFF) / 255)
    }

    static let night  = Color (hex: "120a1e")
    static let panel  = Color (hex: "1e1230")
    static let gold   = Color (hex: "FFD24A")
    static let mana   = Color (hex: "5AA9FF")
    static let attack = Color (hex: "FFA53A")
    static let life   = Color (hex: "FF5A5A")
}

// MARK: - Backdrop

/// A full-screen pixel-art background.
struct Backdrop: View {
    let name: String
    var dim: Double = 0

    var body: some View {
        // The image goes in an overlay so its size can never stretch the layout.
        Color.night
            .overlay { Image (name).interpolation (.none).resizable ().scaledToFill () }
            .overlay { Color.black.opacity (dim) }
            .clipped ()
            .ignoresSafeArea ()
            .accessibilityHidden (true)
    }
}

// MARK: - Buttons

struct OlympusButtonStyle: ButtonStyle {
    var prominent = false
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody (configuration: Configuration) -> some View {
        configuration.label
            .font (.system (size: compact ? 15 : 18, weight: .bold, design: .serif))
            .foregroundStyle (prominent ? Color (hex: "2a1030") : .white)
            .lineLimit (1)
            .minimumScaleFactor (0.7)
            .padding (.horizontal, compact ? 14 : 20)
            .frame (maxWidth: compact ? nil : 280)
            .frame (minHeight: compact ? 44 : 52)
            .background {
                RoundedRectangle (cornerRadius: 8)
                    .fill (prominent
                           ? AnyShapeStyle (LinearGradient (colors: [Color (hex: "FFE58A"), Color (hex: "F0A92E")], startPoint: .top, endPoint: .bottom))
                           : AnyShapeStyle (Color.panel.opacity (0.9)))
            }
            .overlay { RoundedRectangle (cornerRadius: 8).strokeBorder (Color.gold.opacity (prominent ? 0.9 : 0.45), lineWidth: 1.5) }
            .scaleEffect (configuration.isPressed ? 0.96 : 1)
            .brightness (configuration.isPressed ? 0.08 : 0)
            .opacity (isEnabled ? 1 : 0.45)
            .animation (.easeOut (duration: 0.1), value: configuration.isPressed)
            .onChange (of: configuration.isPressed) { _, pressed in if pressed { Feedback.shared.play (.tap) } }
    }
}

// MARK: - Panel

extension View {
    /// The bordered box used for dialogs.
    func olympusPanel () -> some View {
        padding (24)
            .frame (maxWidth: 420)
            .background { RoundedRectangle (cornerRadius: 16).fill (Color.panel) }
            .overlay { RoundedRectangle (cornerRadius: 16).strokeBorder (Color.gold.opacity (0.5), lineWidth: 1.5) }
            .padding (20)
    }
}

struct OlympusTitle: View {
    var size: CGFloat = 60
    var body: some View {
        Text ("OLYMPUS")
            .font (.system (size: size, weight: .black, design: .serif))
            .foregroundStyle (LinearGradient (colors: [Color (hex: "FFF3B8"), Color (hex: "F0A92E")], startPoint: .top, endPoint: .bottom))
            .shadow (color: Color (hex: "B01030"), radius: 0, x: 0, y: 3)
            .shadow (color: .red.opacity (0.7), radius: 22)
            .lineLimit (1)
            .minimumScaleFactor (0.5)
    }
}

extension View {
    /// Centres a scroll view's content when it is too short to scroll (iOS 18 and later).
    @ViewBuilder func centeredWhenShort () -> some View {
        if #available (iOS 18.0, *) { defaultScrollAnchor (.center, for: .alignment) } else { self }
    }
}
