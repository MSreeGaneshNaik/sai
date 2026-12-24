import Foundation
import SQLite3

@main
enum Tests {
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    static func check(_ name: String, _ passed: Bool) {
        print(passed ? "pass" : "FAIL", name)
        if !passed { exit(1) }
    }

    static func file(_ name: String) -> URL {
        folder.appendingPathComponent(name).appendingPathComponent("preptrack.db")
    }

    static func sql(_ path: URL, _ text: String) -> Bool {
        try? FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        var connection: OpaquePointer?
        defer { sqlite3_close(connection) }
        return sqlite3_open(path.path, &connection) == SQLITE_OK && sqlite3_exec(connection, text, nil, nil, nil) == SQLITE_OK
    }

    static func problem(_ entry: Entry, _ edit: (inout Entry) -> Void) -> String? {
        var entry = entry
        edit(&entry)
        do {
            _ = try entry.result()
            return nil
        } catch {
            return (error as? Problem)?.field
        }
    }

    static func filled(_ exam: Exam) -> Entry {
        var entry = Entry(exam: exam)
        entry.label = "  Full  "
        entry.rows = exam.subjects.map { Entry.Row(marks: String($0.maximum), correct: "1", wrong: "0") }
        return entry
    }

    static func main() throws {
        defer { try? FileManager.default.removeItem(at: folder) }

        check("exam totals", Exam.all.map(\.maximum) == [200, 390, 200, 360, 200, 300])
        check("marking rules", Exam.all.map { [$0.correct, $0.wrong] } == [[2, 0.5], [3, 1], [2, 0.5], [3, 1], [1, 0.25], [3, 1]])

        let path = file("main")
        check("starts blank", try Database(path: path).all().isEmpty)
        for exam in Exam.all {
            let test = try filled(exam).result()
            try Database(path: path).save(test)
            let read = try Database(path: path).all().first { $0.id == test.id }
            check("\(exam.name) saves full marks", read == test && test.score(nil).marks == Double(exam.maximum) && test.label == "Full")
            check("\(exam.name) opens for editing unchanged", try Entry(test, exam: exam).result() == test)
            for index in exam.subjects.indices {
                check("\(exam.name) refuses marks over the maximum", problem(filled(exam)) { $0.rows[index].marks = String(exam.subjects[index].maximum + 1) } == "\(exam.subjects[index].key) marks")
            }
        }

        let entry = filled(Exam.all[0])
        check("blank label", problem(entry) { $0.label = "  " } == "label")
        check("long label", problem(entry) { $0.label = String(repeating: "a", count: 41) } == "label")
        check("future date", problem(entry) { $0.date = Date().addingTimeInterval(172800) } == "date")
        for bad in ["", "-1", "abc", "nan", "inf", "50.25"] {
            check("marks \(bad)", problem(entry) { $0.rows[0].marks = bad } == "reasoning marks")
        }
        for bad in ["", "-1", "1.5", "101", "x"] {
            check("correct \(bad)", problem(entry) { $0.rows[1].correct = bad } == "gs correct")
            check("wrong \(bad)", problem(entry) { $0.rows[3].wrong = bad } == "english wrong")
        }
        check("quarter marks", problem(entry) { $0.rows[0].marks = "44.25" } == nil)

        let saved = try Database(path: path).all()
        var edited = Entry(saved[0], exam: Exam.all.first { $0.name == saved[0].exam }!)
        edited.label = "O'Brien \"x\"; DROP TABLE tests; 🔥"
        try Database(path: path).save(edited.result())
        let after = try Database(path: path).all()
        check("editing keeps one copy", after.count == saved.count && after.contains { $0.label == edited.label && $0.id == saved[0].id })
        try Database(path: path).remove(saved[0].id)
        check("deleting removes one test", try Database(path: path).all().count == saved.count - 1)
        check("deleting removes its subjects", sql(path, "CREATE TABLE orphan (id TEXT CHECK (id IS NULL)); INSERT INTO orphan SELECT test_id FROM subject_results WHERE test_id NOT IN (SELECT id FROM tests)"))

        let old = file("old")
        check("old database is set up", sql(old, """
        CREATE TABLE tests (id TEXT PRIMARY KEY, exam TEXT NOT NULL, label TEXT NOT NULL, test_date TEXT NOT NULL, created_at TEXT NOT NULL, version INTEGER NOT NULL);
        CREATE TABLE subject_results (test_id TEXT NOT NULL REFERENCES tests(id) ON DELETE CASCADE, subject TEXT NOT NULL, marks REAL NOT NULL CHECK (marks BETWEEN 0 AND 50), correct INTEGER NOT NULL, wrong INTEGER NOT NULL, PRIMARY KEY (test_id, subject));
        INSERT INTO tests VALUES ('o1', 'SSC CGL', 'Old', '2026-12-01', '2026-12-01T09:00:00.000Z', 3), ('o2', 'SSC CHSL', 'Old', '2026-12-02', '2026-12-02T09:00:00.000Z', 1);
        INSERT INTO subject_results VALUES ('o1', 'gs', 44.25, 40, 7), ('o2', 'gs', 1, 1, 1);
        """))
        let upgraded = try Database(path: old).all()
        check("old exam names move to the first tier", upgraded.map(\.exam) == ["SSC CHSL Tier 1", "SSC CGL Tier 1"])
        check("old marks survive", upgraded[1].subjects == ["gs": Score(marks: 44.25, correct: 40, wrong: 7)])
        try Database(path: old).save(filled(Exam.all[5]).result())
        check("old database takes higher marks", try Database(path: old).all().count == 3)

        let damaged = file("damaged")
        try FileManager.default.createDirectory(at: damaged.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 65, count: 5000).write(to: damaged)
        check("damaged file is reported", (try? Database(path: damaged).all()) == nil)
        check("damaged file is left alone", try Data(contentsOf: damaged) == Data(repeating: 65, count: 5000))

        let today = Day.date("2026-03-01")!
        check("streak from today", Day.streak(["2026-03-01", "2026-02-28", "2026-02-26"], today: today) == 2)
        check("streak from yesterday", Day.streak(["2026-02-28", "2026-02-27"], today: today) == 2)
        check("no streak", Day.streak(["2026-02-27"], today: today) == 0)

        for maximum in [50, 60, 75, 90, 100, 120, 135, 200, 300, 360, 390] {
            for marks in stride(from: 0.0, through: Double(maximum), by: 0.25) {
                let axis = axisValues([marks], maximum: maximum)
                if !(axis[0] >= 0 && axis[0] <= marks && marks <= axis.last! && axis.last! <= Double(maximum) && Set(axis).count == axis.count && axis.count > 1) { check("axis for \(marks) of \(maximum)", false) }
            }
            check("axis fits 0 to \(maximum)", axisValues([0, Double(maximum)], maximum: maximum).count <= 9)
        }
        print("All tests passed.")
    }
}
