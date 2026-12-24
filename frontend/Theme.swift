import SwiftUI

typealias Stored = SwiftUI.State

extension Color {
    static let ground = Color(red: 0.957, green: 0.929, blue: 0.867)
    static let surface = Color(red: 0.992, green: 0.980, blue: 0.949)
    static let sunk = Color(red: 0.914, green: 0.878, blue: 0.796)
    static let line = Color(red: 0.902, green: 0.863, blue: 0.776)
    static let control = Color(red: 0.592, green: 0.549, blue: 0.455)
    static let ink = Color(red: 0.141, green: 0.129, blue: 0.106)
    static let muted = Color(red: 0.412, green: 0.384, blue: 0.322)
    static let teal = Color(red: 0.043, green: 0.431, blue: 0.459)
    static let danger = Color(red: 0.631, green: 0.165, blue: 0.125)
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
