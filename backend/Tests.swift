import Foundation
import SQLite3

typealias Json = [String: Any]

@main
enum Tests {
    static var failures = 0
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("preptrack-tests-" + UUID().uuidString)
    static let names = ["reasoning", "gs", "maths", "english"]

    static func check(_ name: String, _ passed: Bool) {
        print(passed ? "pass" : "FAIL", name)
        if !passed { failures += 1 }
    }

    static func file(_ name: String) -> URL {
        folder.appendingPathComponent(name).appendingPathComponent("data/test.db")
    }

    static func record(_ changes: Json = [:], gs: Json = [:]) -> Json {
        let result: Json = ["marks": 30.25, "correct": 17, "wrong": 5]
        var subjects = Dictionary(uniqueKeysWithValues: names.map { ($0, result) })
        subjects["gs"] = result.merging(gs) { $1 }
        let base: Json = ["exam": "SSC CGL Tier 1", "label": "T-1", "date": "2026-12-24", "createdAt": "2026-12-24T09:00:00.000Z", "version": 0, "subjects": subjects]
        return base.merging(changes) { $1 }
    }

    static func send(_ api: Api, _ method: String, _ path: String = "", _ body: Any? = nil) -> (status: Int, body: Any) {
        let data = body.map { $0 as? Data ?? (try! JSONSerialization.data(withJSONObject: $0)) }
        let reply = api.handle(method: method, path: "/api/tests" + path, body: data)
        return (reply.status, (try? JSONSerialization.jsonObject(with: reply.body, options: .fragmentsAllowed)) ?? "unreadable")
    }

    static func same(_ left: Any, _ right: Any) -> Bool {
        (left as AnyObject).isEqual(right)
    }

    static func list(_ api: Api) -> [Json] {
        send(api, "GET").body as? [Json] ?? [["error": "no list"]]
    }

    static func version(_ reply: (status: Int, body: Any)) -> Int? {
        reply.status == 200 ? (reply.body as? Json)?["version"] as? Int : nil
    }

    static func sql(_ path: URL, _ text: String) -> Bool {
        var connection: OpaquePointer?
        defer { sqlite3_close(connection) }
        return sqlite3_open(path.path, &connection) == SQLITE_OK && sqlite3_exec(connection, text, nil, nil, nil) == SQLITE_OK
    }

    static func restart() {
        let first = Api(path: file("restart"))
        check("new database is empty", send(first, "GET").status == 200 && list(first).isEmpty)
        let saved = send(first, "PUT", "/a1", record())
        check("first save is version 1", version(saved) == 1)
        check("results survive a new Api", same(list(Api(path: file("restart"))), [saved.body]))
    }

    static func editing() {
        let api = Api(path: file("editing"))
        _ = send(api, "PUT", "/a1", record())
        check("identical retry keeps version 1", version(send(api, "PUT", "/a1", record())) == 1)
        check("edit gives version 2", version(send(api, "PUT", "/a1", record(["label": "T-2", "version": 1]))) == 2)
        check("stale edit is 409", send(api, "PUT", "/a1", record(["label": "T-3", "version": 1])).status == 409)
        check("stale edit changes nothing", list(api).first?["label"] as? String == "T-2")
        let removed = send(api, "DELETE", "/a1")
        check("delete returns 200 null", removed.status == 200 && removed.body is NSNull)
        check("edit after delete is 404", send(api, "PUT", "/a1", record(["version": 2])).status == 404)
        check("delete leaves no results", list(api).isEmpty)
        check("deleting a missing test is 200", send(api, "DELETE", "/a1").status == 200)
        check("saving again after delete has all subjects", version(send(api, "PUT", "/a1", record())) == 1 && (list(api)[0]["subjects"] as? Json)?.count == 4)
    }

    static func refusals() {
        let api = Api(path: file("refusals"))
        let valid = String(data: try! JSONSerialization.data(withJSONObject: record(gs: ["wrong": 99])), encoding: .utf8)!
        let endless = Data(valid.replacingOccurrences(of: "99", with: "Infinity").utf8)
        let bad: [(String, Any)] = [
            ("marks 51", record(gs: ["marks": 51])), ("marks -0.25", record(gs: ["marks": -0.25])), ("marks true", record(gs: ["marks": true])),
            ("marks text", record(gs: ["marks": "30"])), ("fraction count", record(gs: ["correct": 1.5])), ("count 101", record(gs: ["wrong": 101])),
            ("count -1", record(gs: ["correct": -1])), ("infinite count", endless), ("other exam", record(["exam": "Other"])),
            ("blank label", record(["label": " "])), ("41 character label", record(["label": String(repeating: "x", count: 41)])),
            ("day first date", record(["date": "24-12-2026"])), ("impossible date", record(["date": "2026-02-30"])),
            ("null createdAt", record(["createdAt": NSNull()])), ("bad createdAt", record(["createdAt": "yesterday"])),
            ("no subjects", record(["subjects": Json()])), ("list body", [Any]())
        ]
        for (name, body) in bad {
            let reply = send(api, "PUT", "/a1", body)
            check("\(name) is 422 with a message", reply.status == 422 && (reply.body as? Json)?["error"] is String)
        }
        check("unreadable body is refused", (400..<500).contains(send(api, "PUT", "/a1", Data("{".utf8)).status))
        check("missing body is refused", (400..<500).contains(send(api, "PUT", "/a1").status))
        for path in ["/", "/a_1", "/a/b", "/" + String(repeating: "a", count: 65)] {
            check("path \(path.prefix(8)) is 404", send(api, "PUT", path, record()).status == 404)
        }
        check("refusals save nothing", send(api, "GET").status == 200 && list(api).isEmpty)
    }

    static func shape() {
        let api = Api(path: file("shape"))
        let saved = send(api, "PUT", "/a1", record()).body as? Json ?? [:]
        for (name, json) in [("PUT", saved), ("GET", list(api)[0])] {
            let expected = record(["id": "a1", "version": 1])
            check("\(name) fields and types match api.js", same(json, expected))
        }
        _ = send(api, "PUT", "/b1", record(["date": "2026-01-01"]))
        _ = send(api, "PUT", "/c1", record(["createdAt": "2026-12-24T08:00:00.000Z"]))
        check("list is sorted by date then creation", list(api).compactMap { $0["id"] as? String } == ["b1", "c1", "a1"])
    }

    static func values() {
        let api = Api(path: file("values"))
        let labels = ["परीक्षा १", "模试 🎯👩‍🏫", "O'Brien \"mock\" \\ `x`", "'); DROP TABLE tests; --", "a\nb\tc", String(repeating: "é", count: 40)]
        for (index, label) in labels.enumerated() {
            _ = send(api, "PUT", "/l\(index)", record(["label": label]))
        }
        let stored = Dictionary(uniqueKeysWithValues: list(Api(path: file("values"))).map { ($0["id"] as! String, $0["label"] as! String) })
        for (index, label) in labels.enumerated() {
            check("label \(index) round-trips", stored["l\(index)"].map { Array($0.utf8) == Array(label.utf8) } == true)
        }
        check("label is trimmed", (send(api, "PUT", "/t1", record(["label": "  T-9 \n"])).body as? Json)?["label"] as? String == "T-9")
        let marks = Api(path: file("marks"))
        let steps = (0...200).map { Double($0) / 4 }
        let accepted = steps.allSatisfy { version(send(marks, "PUT", "/m\(Int($0 * 4))", record(gs: ["marks": $0, "correct": 0, "wrong": 100]))) == 1 }
        let read = Dictionary(uniqueKeysWithValues: list(Api(path: file("marks"))).map { ($0["id"] as! String, ($0["subjects"] as! [String: Json])["gs"]!) })
        check("0 to 50 in 0.25 steps round-trips", accepted && steps.allSatisfy { read["m\(Int($0 * 4))"]?["marks"] as? Double == $0 })
        check("counts 0 and 100 round-trip", read["m0"]?["correct"] as? Int == 0 && read["m0"]?["wrong"] as? Int == 100)
    }

    static func failedSave() {
        let path = file("failed")
        let api = Api(path: path)
        let saved = send(api, "PUT", "/a1", record()).body
        check("failure is set up", sql(path, "CREATE TRIGGER fail BEFORE INSERT ON subject_results BEGIN SELECT RAISE(ABORT, 'test'); END"))
        let edit = record(["label": "T-2", "version": 1])
        check("failed save is 500", send(api, "PUT", "/a1", edit).status == 500)
        check("failed save leaves the old row", same(list(api), [saved]) && same(list(Api(path: path)), [saved]))
        check("same save works afterwards", sql(path, "DROP TRIGGER fail") && version(send(api, "PUT", "/a1", edit)) == 2)
    }

    static func unusablePath() {
        let path = file("blocked")
        let blocker = folder.appendingPathComponent("blocked")
        try! Data("x".utf8).write(to: blocker)
        let api = Api(path: path)
        let reply = send(api, "GET")
        check("unusable path is 500 with a message", reply.status == 500 && (reply.body as? Json)?["error"] is String)
        check("save to unusable path is 500", send(api, "PUT", "/a1", record()).status == 500)
        try! FileManager.default.removeItem(at: blocker)
        check("recovers once the path works", version(send(api, "PUT", "/a1", record())) == 1 && list(api).count == 1)
        let damaged = file("damaged")
        try! FileManager.default.createDirectory(at: damaged.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! Data(String(repeating: "not a database ", count: 100).utf8).write(to: damaged)
        let other = Api(path: damaged)
        check("damaged file is 500", send(other, "GET").status == 500)
        try! FileManager.default.removeItem(at: damaged)
        check("recovers from a damaged file", send(other, "GET").status == 200)
        _ = send(other, "PUT", "/a1", record())
        let backup = file("backup")
        _ = send(Api(path: backup), "PUT", "/b1", record(["label": "From backup"]))
        try! FileManager.default.removeItem(at: damaged)
        try! FileManager.default.copyItem(at: backup, to: damaged)
        check("restored backup is used without reopening", list(other).map { $0["label"] as? String } == ["From backup"])
        check("saving works after a restore", version(send(other, "PUT", "/a2", record())) == 1)
        let tiers = Api(path: file("tiers"))
        for (index, exam) in Api.exams.enumerated() {
            let full = exam.value.mapValues { ["marks": $0, "correct": 1, "wrong": 0] }
            check("\(exam.key) takes full marks", version(send(tiers, "PUT", "/e\(index)", record(["exam": exam.key, "subjects": full]))) == 1)
            for name in exam.value.keys {
                var over = full
                over[name]?["marks"]? += 1
                check("\(exam.key) \(name) over the maximum is 422", send(tiers, "PUT", "/x", record(["exam": exam.key, "subjects": over])).status == 422)
            }
        }
        check("subjects from another exam are 422", send(tiers, "PUT", "/x", record(["exam": "SSC JE Paper 2"])).status == 422)

        let old = file("old")
        try! FileManager.default.createDirectory(at: old.deletingLastPathComponent(), withIntermediateDirectories: true)
        check("old database is set up", sql(old, """
        CREATE TABLE tests (id TEXT PRIMARY KEY, exam TEXT NOT NULL, label TEXT NOT NULL, test_date TEXT NOT NULL, created_at TEXT NOT NULL, version INTEGER NOT NULL);
        CREATE TABLE subject_results (test_id TEXT NOT NULL REFERENCES tests(id) ON DELETE CASCADE, subject TEXT NOT NULL, marks REAL NOT NULL CHECK (marks BETWEEN 0 AND 50), correct INTEGER NOT NULL, wrong INTEGER NOT NULL, PRIMARY KEY (test_id, subject));
        INSERT INTO tests VALUES ('o1', 'SSC CGL', 'Old', '2026-12-01', '2026-12-01T09:00:00.000Z', 3), ('o2', 'SSC CHSL', 'Old', '2026-12-02', '2026-12-02T09:00:00.000Z', 1), ('o3', 'SSC JE', 'Old', '2026-12-03', '2026-12-03T09:00:00.000Z', 1);
        INSERT INTO subject_results VALUES ('o1', 'gs', 44.25, 40, 7), ('o2', 'gs', 1, 1, 1);
        """))
        let upgraded = Api(path: old)
        check("old exam names move to the first tier or paper", list(upgraded).map { $0["exam"] as? String } == ["SSC CGL Tier 1", "SSC CHSL Tier 1", "SSC JE Paper 1"])
        check("old marks survive the upgrade", same((list(upgraded)[0]["subjects"] as! Json)["gs"]!, ["marks": 44.25, "correct": 40, "wrong": 7]))
        check("upgraded database takes higher marks", version(send(upgraded, "PUT", "/n1", record(["exam": "SSC JE Paper 2", "subjects": ["technical": ["marks": 300, "correct": 100, "wrong": 0]]]))) == 1)
        check("deleting still clears subjects", send(upgraded, "DELETE", "/o1").status == 200 && sql(old, "INSERT INTO subject_results VALUES ('o2', 'maths', 1, 1, 1)") && list(upgraded).count == 3)
    }

    static func main() {
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for test in [restart, editing, refusals, shape, values, failedSave, unusablePath] { test() }
        try? FileManager.default.removeItem(at: folder)
        print(failures == 0 ? "All tests passed." : "\(failures) failed.")
        exit(failures == 0 ? 0 : 1)
    }
}
