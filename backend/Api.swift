import Foundation

struct Reply {
    let status: Int
    let body: Data
}

final class Api {
    static let exams: [String: [String: Int]] = [
        "SSC CGL Tier 1": ["reasoning": 50, "gs": 50, "maths": 50, "english": 50],
        "SSC CGL Tier 2": ["maths": 90, "reasoning": 90, "english": 135, "gs": 75],
        "SSC CHSL Tier 1": ["reasoning": 50, "gs": 50, "maths": 50, "english": 50],
        "SSC CHSL Tier 2": ["maths": 90, "reasoning": 90, "english": 120, "gs": 60],
        "SSC JE Paper 1": ["reasoning": 50, "gs": 50, "technical": 100],
        "SSC JE Paper 2": ["technical": 300]
    ]
    private static let maxAnswers = 100
    private static let root = "/api/tests"

    private struct Draft: Decodable {
        let exam: String
        let label: String
        let date: String
        let createdAt: String
        let version: Int?
        let subjects: [String: SubjectResult]
    }

    private let path: URL

    init(path: URL) {
        self.path = path
    }

    func handle(method: String, path: String, body: Data?) -> Reply {
        do {
            if method == "GET", path == Self.root {
                return try reply(database().all())
            }
            guard let id = Self.testId(path) else { throw Refused(status: 404, message: "Not found.") }
            switch method {
            case "PUT":
                return try reply(database().save(Self.clean(id, body ?? Data())))
            case "DELETE":
                try database().remove(id)
                return try reply(String?.none)
            default:
                throw Refused(status: 405, message: "Not allowed.")
            }
        } catch let error as Refused {
            return refusal(error.status, error.message)
        } catch {
            NSLog("Database error: %@", String(describing: error))
            return refusal(500, "The database could not be used.")
        }
    }

    private func database() throws -> Database {
        try Database(path: path)
    }

    private func reply<T: Encodable>(_ value: T) throws -> Reply {
        Reply(status: 200, body: try JSONEncoder().encode(value))
    }

    private func refusal(_ status: Int, _ message: String) -> Reply {
        Reply(status: status, body: (try? JSONEncoder().encode(["error": message])) ?? Data())
    }

    private static func testId(_ path: String) -> String? {
        guard path.hasPrefix(root + "/") else { return nil }
        let id = String(path.dropFirst(root.count + 1))
        return id.range(of: "^[A-Za-z0-9-]{1,64}$", options: .regularExpression) == nil ? nil : id
    }

    private static func clean(_ id: String, _ body: Data) throws -> TestResult {
        guard let draft = try? JSONDecoder().decode(Draft.self, from: body) else {
            throw Refused(status: 422, message: "Fill in every field with a valid value.")
        }
        let label = draft.label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let maximums = exams[draft.exam] else {
            throw Refused(status: 422, message: "Choose one of the listed exams.")
        }
        guard (1...40).contains(label.unicodeScalars.count) else {
            throw Refused(status: 422, message: "Give this test a label of up to 40 characters.")
        }
        guard isDay(draft.date), isTimestamp(draft.createdAt) else {
            throw Refused(status: 422, message: "Choose a valid test date.")
        }
        guard Set(draft.subjects.keys) == Set(maximums.keys) else {
            throw Refused(status: 422, message: "Results for every subject are needed.")
        }
        for (name, result) in draft.subjects {
            let maximum = maximums[name, default: 0]
            guard (0...Double(maximum)).contains(result.marks) else {
                throw Refused(status: 422, message: "Marks for \(name) must be between 0 and \(maximum).")
            }
            guard (0...maxAnswers).contains(result.correct), (0...maxAnswers).contains(result.wrong) else {
                throw Refused(status: 422, message: "Answer counts for \(name) must be whole numbers up to \(maxAnswers).")
            }
        }
        return TestResult(id: id, exam: draft.exam, label: label, date: draft.date, createdAt: draft.createdAt, version: draft.version ?? 0, subjects: draft.subjects)
    }

    private static func isDay(_ value: String) -> Bool {
        guard value.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil else { return false }
        let parts = value.split(separator: "-").compactMap { Int($0) }
        return DateComponents(calendar: Calendar(identifier: .gregorian), year: parts[0], month: parts[1], day: parts[2]).isValidDate
    }

    private static func isTimestamp(_ value: String) -> Bool {
        let formatter = ISO8601DateFormatter()
        if formatter.date(from: value) != nil { return true }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: value) != nil
    }
}
