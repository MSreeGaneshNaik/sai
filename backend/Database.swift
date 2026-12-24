import Foundation
import SQLite3

struct DatabaseError: Error {
    let message: String
}

final class Database {
    private static let schema = """
    CREATE TABLE IF NOT EXISTS tests (
        id TEXT PRIMARY KEY,
        exam TEXT NOT NULL,
        label TEXT NOT NULL,
        test_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        version INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS subject_results (test_id, subject, marks, correct, wrong);
    ALTER TABLE subject_results RENAME TO old_results;
    CREATE TABLE subject_results (
        test_id TEXT NOT NULL REFERENCES tests(id) ON DELETE CASCADE,
        subject TEXT NOT NULL,
        marks REAL NOT NULL CHECK (marks BETWEEN 0 AND 300),
        correct INTEGER NOT NULL CHECK (correct BETWEEN 0 AND 100),
        wrong INTEGER NOT NULL CHECK (wrong BETWEEN 0 AND 100),
        PRIMARY KEY (test_id, subject)
    );
    INSERT INTO subject_results SELECT test_id, subject, marks, correct, wrong FROM old_results;
    DROP TABLE old_results;
    UPDATE tests SET exam = 'SSC CGL Tier 1' WHERE exam = 'SSC CGL';
    UPDATE tests SET exam = 'SSC CHSL Tier 1' WHERE exam = 'SSC CHSL';
    UPDATE tests SET exam = 'SSC JE Paper 1' WHERE exam = 'SSC JE';
    PRAGMA user_version = 1;
    """

    private var connection: OpaquePointer?

    init(path: URL) throws {
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(path.path, &connection) == SQLITE_OK else {
            let error = failure()
            sqlite3_close(connection)
            connection = nil
            throw error
        }
        sqlite3_busy_timeout(connection, 5000)
        try execute("PRAGMA foreign_keys = ON")
        var version = 0
        try query("PRAGMA user_version") { version = Int(sqlite3_column_int64($0, 0)) }
        if version == 0 {
            try transaction { try execute(Self.schema) }
        }
    }

    deinit {
        sqlite3_close(connection)
    }

    func all() throws -> [TestResult] {
        var subjects: [String: [String: Score]] = [:]
        try query("SELECT test_id, subject, marks, correct, wrong FROM subject_results") { row in
            subjects[Self.text(row, 0), default: [:]][Self.text(row, 1)] = Score(
                marks: sqlite3_column_double(row, 2),
                correct: Int(sqlite3_column_int64(row, 3)),
                wrong: Int(sqlite3_column_int64(row, 4))
            )
        }
        var tests: [TestResult] = []
        try query("SELECT id, exam, label, test_date, created_at FROM tests ORDER BY test_date DESC, created_at DESC") { row in
            let id = Self.text(row, 0)
            tests.append(TestResult(
                id: id,
                exam: Self.text(row, 1),
                label: Self.text(row, 2),
                date: Self.text(row, 3),
                createdAt: Self.text(row, 4),
                subjects: subjects[id] ?? [:]
            ))
        }
        return tests
    }

    func save(_ test: TestResult) throws {
        try transaction {
            try remove(test.id)
            try query("INSERT INTO tests VALUES (?, ?, ?, ?, ?, 1)", [test.id, test.exam, test.label, test.date, test.createdAt])
            for (name, score) in test.subjects {
                try query("INSERT INTO subject_results VALUES (?, ?, ?, ?, ?)", [test.id, name, score.marks, score.correct, score.wrong])
            }
        }
    }

    func remove(_ id: String) throws {
        try query("DELETE FROM tests WHERE id = ?", [id])
    }

    private func transaction(_ work: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE")
        do {
            try work()
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(connection, sql, nil, nil, nil) == SQLITE_OK else { throw failure() }
    }

    private func query(_ sql: String, _ values: [Any] = [], row: (OpaquePointer) -> Void = { _ in }) throws {
        var prepared: OpaquePointer?
        guard sqlite3_prepare_v2(connection, sql, -1, &prepared, nil) == SQLITE_OK, let statement = prepared else { throw failure() }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() {
            let position = Int32(index + 1)
            let status: Int32
            switch value {
            case let value as String: status = sqlite3_bind_text(statement, position, value, -1, transient)
            case let value as Int: status = sqlite3_bind_int64(statement, position, Int64(value))
            case let value as Double: status = sqlite3_bind_double(statement, position, value)
            default: throw DatabaseError(message: "Unsupported value")
            }
            guard status == SQLITE_OK else { throw failure() }
        }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: row(statement)
            case SQLITE_DONE: return
            default: throw failure()
            }
        }
    }

    private func failure() -> DatabaseError {
        DatabaseError(message: String(cString: sqlite3_errmsg(connection)))
    }

    private static func text(_ row: OpaquePointer, _ column: Int32) -> String {
        sqlite3_column_text(row, column).map { String(cString: $0) } ?? ""
    }
}
