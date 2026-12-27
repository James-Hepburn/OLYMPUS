import SwiftUI

// MARK: - CardView

/// A full card. Everything scales from `width`, so the same view works in the hand, the
/// library and the full-size inspector.
struct CardView: View {
    let card: Card
    var width: CGFloat = 116
    var isSelected = false
    var isDimmed = false
    /// Marks a card that can be played right now.
    var isGlowing = false
    /// The cost to show, if it differs from the printed one (Medea).
    var cost: Int?

    @Environment(\.cardFrame) private var frame
    @Environment(\.hasGoldLabours) private var hasGoldLabours

    /// The colours of the frame look in use, or `nil` for the plain border.
    private var frameColors: [String]? {
        switch frame {
        case "frame_heroic":     return StuddedFrame.gold
        case "frame_underworld": return ["F4A0FF", "7A1E9C", "D45CFF", "3A0F55"]
        case "frame_sea":        return ["D8FFF6", "1F9AA8", "7FE8E0", "0E4C6A"]
        case "frame_golden":     return ["FFFFFF", "E8D08A", "FFFBEA", "C89A3C"]
        default: return hasGoldLabours && !card.isToken && Labour.all.contains { $0.card.name == card.name } ? StuddedFrame.gold : nil
        }
    }

    private var height: CGFloat { width * 1.5 }
    private var typeColor: Color { Color (hex: card.type.borderColors [0]) }
    private var shownCost: Int { cost ?? card.manaCost }

    var body: some View {
        VStack (spacing: 0) {
            Color.clear
                .frame (width: width, height: width * 0.76)
                .overlay { Image (card.imageName).interpolation (.none).resizable ().scaledToFill () }
                .clipped ()

            Text (card.name)
                .font (.system (size: width * 0.105, weight: .black, design: .serif))
                .foregroundStyle (.white)
                .lineLimit (1)
                .minimumScaleFactor (0.6)
                .padding (.horizontal, width * 0.05)
                .frame (width: width, height: width * 0.17)
                .background (typeColor.opacity (0.35))

            Text (card.description)
                .font (.system (size: width * 0.088, weight: .medium))
                .foregroundStyle (.white.opacity (0.92))
                .multilineTextAlignment (.center)
                .minimumScaleFactor (0.7)
                .padding (.horizontal, width * 0.06)
                .frame (width: width)
                .frame (maxHeight: .infinity)

            HStack {
                if card.isCreature { stat (card.attack ?? 0, icon: "bolt.fill", color: .attack) }
                Spacer (minLength: 0)
                Text (card.type.label.uppercased ())
                    .font (.system (size: width * 0.065, weight: .heavy))
                    .foregroundStyle (typeColor)
                Spacer (minLength: 0)
                if card.isCreature { stat (card.maxHealth, icon: "heart.fill", color: .life) }
            }
            .padding (.horizontal, width * 0.07)
            .padding (.bottom, width * 0.05)
        }
        .frame (width: width, height: height)
        .background { Color.night; typeColor.opacity (0.08) }
        .overlay (alignment: .topLeading) { costGem }
        .clipShape (RoundedRectangle (cornerRadius: width * 0.08))
        .overlay {
            RoundedRectangle (cornerRadius: width * 0.08)
                .strokeBorder (LinearGradient (colors: card.type.borderColors.map { Color (hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing),
                               lineWidth: width * 0.022)
        }
        .overlay { if let colors = frameColors { StuddedFrame (width: width, colors: colors) } }
        .overlay { if isSelected { RoundedRectangle (cornerRadius: width * 0.08).strokeBorder (.white, lineWidth: 3) } }
        .overlay { if isDimmed { RoundedRectangle (cornerRadius: width * 0.08).fill (.black.opacity (0.35)) } }
        .shadow (color: isSelected ? .white.opacity (0.8) : (isGlowing ? .green : .black.opacity (0.5)), radius: isSelected || isGlowing ? 6 : 4)
        .contentShape (Rectangle ())
        .accessibilityElement (children: .ignore)
        .accessibilityLabel (label)
        .accessibilityValue (isGlowing ? "Playable" : "")
        .accessibilityAddTraits (isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var costGem: some View {
        Text ("\(shownCost)")
            .font (.system (size: width * 0.14, weight: .black, design: .rounded))
            .foregroundStyle (shownCost < card.manaCost ? .green : (shownCost > card.manaCost ? .orange : .white))
            .frame (width: width * 0.22, height: width * 0.22)
            .background (Color (hex: "1a5fc4"), in: Circle ())
            .overlay { Circle ().strokeBorder (.white.opacity (0.7), lineWidth: 1) }
            .padding (width * 0.045)
    }

    private func stat (_ value: Int, icon: String, color: Color) -> some View {
        HStack (spacing: 1) {
            Image (systemName: icon).font (.system (size: width * 0.075))
            Text ("\(value)").font (.system (size: width * 0.13, weight: .black, design: .rounded))
        }
        .foregroundStyle (color)
    }

    private var label: String {
        let stats = card.isCreature ? " \(card.attack ?? 0) attack, \(card.maxHealth) health." : ""
        return "\(card.name). \(card.type.label). Costs \(shownCost).\(stats) \(card.description)"
    }
}

/// A shining border with a stud in each corner.
private struct StuddedFrame: View {
    static let gold = ["FFF3B8", "E09A20", "FFE58A", "A8650F"]
    let width: CGFloat
    let colors: [String]

    var body: some View {
        let shine = LinearGradient (colors: colors.map { Color (hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
        RoundedRectangle (cornerRadius: width * 0.08).strokeBorder (shine, lineWidth: width * 0.035)
            .overlay {
                ForEach ([Alignment.topTrailing, .bottomLeading, .bottomTrailing, .topLeading].indices, id: \.self) { i in
                    Rectangle ().fill (shine).frame (width: width * 0.075, height: width * 0.075).rotationEffect (.degrees (45))
                        .frame (maxWidth: .infinity, maxHeight: .infinity, alignment: [.topTrailing, .bottomLeading, .bottomTrailing, .topLeading] [i])
                }
                .padding (width * 0.012)
            }
    }
}

#Preview {
    HStack { CardView (card: Card.allCards [0]); CardView (card: Card.allCards [20], isGlowing: true) }
        .padding ().background (Color.night)
}
