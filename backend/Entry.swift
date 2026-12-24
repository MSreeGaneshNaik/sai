import Foundation

struct Problem: Error {
    let field: String
    let message: String
}

struct Entry: Equatable {
    struct Row: Equatable {
        var marks = ""
        var correct = ""
        var wrong = ""

        var accuracy: Double? {
            guard let correct = Int(correct), let wrong = Int(wrong) else { return nil }
            return Score(correct: correct, wrong: wrong).accuracy
        }
    }

    let opening = UUID()
    let id: String
    let exam: Exam
    let createdAt: String
    let isNew: Bool
    var label = ""
    var date = Date()
    var rows: [Row]

    init(exam: Exam) {
        id = UUID().uuidString
        self.exam = exam
        createdAt = ISO8601DateFormatter().string(from: Date())
        isNew = true
        rows = exam.subjects.map { _ in Row() }
    }

    init(_ test: TestResult, exam: Exam) {
        id = test.id
        self.exam = exam
        createdAt = test.createdAt
        isNew = false
        label = test.label
        date = Day.date(test.date) ?? Date()
        rows = exam.subjects.map {
            let score = test.score($0)
            return Row(marks: score.marks.formatted(.number.precision(.fractionLength(0...10)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))), correct: String(score.correct), wrong: String(score.wrong))
        }
    }

    var total: Double? {
        let marks = rows.compactMap { Double($0.marks) }
        return marks.isEmpty ? nil : marks.reduce(0, +)
    }

    func result(today: Date = Date()) throws -> TestResult {
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { throw Problem(field: "label", message: "Give this test a number or label.") }
        guard label.count <= 40 else { throw Problem(field: "label", message: "Keep the label to 40 characters or fewer.") }
        guard Day.text(date) <= Day.text(today) else { throw Problem(field: "date", message: "Choose a test date that is today or earlier.") }
        var subjects: [String: Score] = [:]
        for (subject, row) in zip(exam.subjects, rows) {
            subjects[subject.key] = Score(
                marks: try number(row.marks, "marks", subject, subject.maximum),
                correct: Int(try number(row.correct, "correct", subject, 100, whole: true)),
                wrong: Int(try number(row.wrong, "wrong", subject, 100, whole: true))
            )
        }
        return TestResult(id: id, exam: exam.name, label: label, date: Day.text(date), createdAt: createdAt, subjects: subjects)
    }

    private func number(_ text: String, _ kind: String, _ subject: Subject, _ maximum: Int, whole: Bool = false) throws -> Double {
        let field = "\(subject.key) \(kind)", name = "\(subject.name) \(kind)"
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { throw Problem(field: field, message: "Enter \(name). Use 0 if there were none.") }
        guard let value = Double(text), (0...Double(maximum)).contains(value) else {
            throw Problem(field: field, message: "\(name) must be a number between 0 and \(maximum).")
        }
        guard !whole || value == value.rounded() else { throw Problem(field: field, message: "\(name) must be a whole number.") }
        return value
    }
}
