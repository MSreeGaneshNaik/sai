struct Subject: Hashable {
    let key: String
    let name: String
    let maximum: Int
}

struct Exam: Hashable {
    let name: String
    let correct: Double
    let wrong: Double
    let subjects: [Subject]

    var maximum: Int {
        subjects.reduce(0) { $0 + $1.maximum }
    }

    static let all = [
        Exam(name: "SSC CGL Tier 1", correct: 2, wrong: 0.5, subjects: [reasoning(50), gs(50), maths(50), english(50)]),
        Exam(name: "SSC CGL Tier 2", correct: 3, wrong: 1, subjects: [maths(90), reasoning(90), english(135), gs(75)]),
        Exam(name: "SSC CHSL Tier 1", correct: 2, wrong: 0.5, subjects: [reasoning(50), gs(50), maths(50), english(50)]),
        Exam(name: "SSC CHSL Tier 2", correct: 3, wrong: 1, subjects: [maths(90), reasoning(90), english(120), gs(60)]),
        Exam(name: "SSC JE Paper 1", correct: 1, wrong: 0.25, subjects: [reasoning(50), gs(50), technical(100)]),
        Exam(name: "SSC JE Paper 2", correct: 3, wrong: 1, subjects: [technical(300)])
    ]

    private static func reasoning(_ maximum: Int) -> Subject { Subject(key: "reasoning", name: "Reasoning", maximum: maximum) }
    private static func gs(_ maximum: Int) -> Subject { Subject(key: "gs", name: "GS", maximum: maximum) }
    private static func maths(_ maximum: Int) -> Subject { Subject(key: "maths", name: "Maths", maximum: maximum) }
    private static func english(_ maximum: Int) -> Subject { Subject(key: "english", name: "English", maximum: maximum) }
    private static func technical(_ maximum: Int) -> Subject { Subject(key: "technical", name: "Technical", maximum: maximum) }
}
