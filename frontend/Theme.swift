import SwiftUI

typealias Stored = SwiftUI.State

extension Color {
    static let ground = tone(0xF4EDDD, 0x1A1815)
    static let surface = tone(0xFDFAF2, 0x25221D)
    static let field = tone(0xFEFDFA, 0x1F1C18)
    static let sunk = tone(0xE9E0CB, 0x3B362D)
    static let line = tone(0xE6DCC6, 0x3D382F)
    static let control = tone(0x978C74, 0x8C8270)
    static let ink = tone(0x24211B, 0xF2EBDD)
    static let muted = tone(0x696252, 0xB5AB98)
    static let teal = tone(0x0B6E75, 0x55BDC1)
    static let danger = tone(0xA12A20, 0xF08A7D)

    private static func tone(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { look in
            let hex = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

enum Look: String, CaseIterable {
    case system = "Match Mac"
    case light = "Light"
    case dark = "Dark"

    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

struct Filled: ButtonStyle {
    var fill = Color.ink
    var text = Color.surface

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(text)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(fill, in: RoundedRectangle(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

struct Link: ButtonStyle {
    var color = Color.teal

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundColor(color)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

extension View {
    func panel() -> some View {
        padding(24).background(Color.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    func note() -> some View {
        font(.system(size: 13)).foregroundColor(.muted)
    }
}

func short(_ value: Double, _ digits: Int = 2) -> String {
    value.formatted(.number.precision(.fractionLength(0...digits)).grouping(.never))
}

func percent(_ value: Double?) -> String {
    value.map { short($0 * 100, 1) + "%" } ?? "–"
}

func plural(_ count: Int) -> String {
    count == 1 ? "1 test" : "\(count) tests"
}

func shortDate(_ day: String) -> String {
    Day.date(day)?.formatted(.dateTime.day().month(.abbreviated)) ?? day
}
