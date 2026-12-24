import Foundation

struct Score: Equatable {
    var marks = 0.0
    var correct = 0
    var wrong = 0

    var accuracy: Double? {
        correct + wrong == 0 ? nil : Double(correct) / Double(correct + wrong)
    }

    static func + (left: Score, right: Score) -> Score {
        Score(marks: left.marks + right.marks, correct: left.correct + right.correct, wrong: left.wrong + right.wrong)
    }
}

struct TestResult: Equatable, Identifiable {
    let id: String
    let exam: String
    let label: String
    let date: String
    let createdAt: String
    let subjects: [String: Score]

    func score(_ subject: Subject?) -> Score {
        guard let subject else { return subjects.values.reduce(Score(), +) }
        return subjects[subject.key] ?? Score()
    }
}

enum Day {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func text(_ date: Date) -> String {
        formatter.string(from: date)
    }

    static func date(_ text: String) -> Date? {
        formatter.date(from: text)
    }

    static func streak(_ days: Set<String>, today: Date = Date()) -> Int {
        func day(_ ago: Int) -> String {
            text(calendar.date(byAdding: .day, value: -ago, to: today)!)
        }
        let start = days.contains(day(0)) ? 0 : 1
        var count = 0
        while days.contains(day(start + count)) { count += 1 }
        return count
    }
}

func axisValues(_ marks: [Double], maximum: Int) -> [Double] {
    let top = Double(maximum)
    let step = [5.0, 10, 20, 50].first { top / $0 <= 13 } ?? 50
    var low = max(0, (((marks.min() ?? 0) - step * 0.4) / step).rounded(.down) * step)
    var high = min(top, (((marks.max() ?? 0) + step * 0.6) / step).rounded(.up) * step)
    if high - low < step * 2 {
        low = max(0, high - step * 2)
        high = min(top, low + step * 2)
    }
    let gap = (high - low) / step > 5 ? step * 2 : step
    return Array(stride(from: low, to: high, by: gap)) + [high]
}
