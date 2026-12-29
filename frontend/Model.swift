import SwiftUI

struct Toast: Equatable {
    let id = UUID()
    let message: String
    var restore: TestResult?
}

@MainActor
final class Model: ObservableObject {
    static let window = 7
    static let photo = Bundle.main.image(forResource: "photo") ?? NSImage()

    @Published private(set) var all: [TestResult] = []
    @Published private(set) var loadFailed = false
    @Published private(set) var picture = photo
    @Published private(set) var toast: Toast?
    @Published private(set) var editing: Entry?
    @Published var unsaved = false
    @Published var subject: Subject?
    @Published var showAll = false
    @Published var exam = Exam.all.first { $0.name == UserDefaults.standard.string(forKey: "exam") } ?? Exam.all[0] {
        didSet {
            UserDefaults.standard.set(exam.name, forKey: "exam")
            subject = exam.subjects.first { $0.key == subject?.key }
            showAll = false
        }
    }

    @Published var look = Look(rawValue: UserDefaults.standard.string(forKey: "look") ?? "") ?? .system {
        didSet {
            UserDefaults.standard.set(look.rawValue, forKey: "look")
            NSApp.appearance = look.appearance
        }
    }

    private let folder: URL
    private var pictureFile: URL { folder.appendingPathComponent("profile.png") }

    init(folder: URL) {
        self.folder = folder
        load()
        if let saved = NSImage(contentsOf: pictureFile) { picture = saved }
    }

    var tests: [TestResult] { all.filter { $0.exam == exam.name } }
    var latest: [TestResult] { Array(tests.prefix(Self.window)) }
    var maximum: Int { subject?.maximum ?? exam.maximum }

    func average(_ subject: Subject?) -> Double? {
        latest.isEmpty ? nil : latest.reduce(0) { $0 + $1.score(subject).marks } / Double(latest.count)
    }

    func load() {
        do {
            all = try database().all()
            loadFailed = false
        } catch {
            NSLog("Database error: %@", String(describing: error))
            loadFailed = true
        }
    }

    func add() {
        editing = Entry(exam: exam)
    }

    func edit(_ test: TestResult) {
        editing = Entry(test, exam: exam)
    }

    func close() {
        editing = nil
        unsaved = false
    }

    func save(_ entry: Entry) throws {
        let test = try entry.result()
        try change { try $0.save(test) }
        close()
        show(Toast(message: "\(test.label) \(entry.isNew ? "saved" : "updated")"))
    }

    func delete(_ id: String) throws {
        let test = all.first { $0.id == id }
        try change { try $0.remove(id) }
        close()
        if let test { show(Toast(message: "\(test.label) deleted", restore: test)) }
    }

    func undo(_ test: TestResult) {
        toast = nil
        do {
            try change { try $0.save(test) }
        } catch {
            show(Toast(message: "\(test.label) could not be restored"))
        }
    }

    func usePicture(_ file: URL) {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1024] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            return show(Toast(message: "That picture could not be used. Try another one."))
        }
        let side = min(image.width, image.height)
        let square = CGRect(x: (image.width - side) / 2, y: (image.height - side) / 2, width: side, height: side)
        guard let face = image.cropping(to: square), let data = NSBitmapImageRep(cgImage: face).representation(using: .png, properties: [:]),
              (try? data.write(to: pictureFile, options: .atomic)) != nil else {
            return show(Toast(message: "The picture could not be saved."))
        }
        picture = NSImage(cgImage: face, size: .zero)
        show(Toast(message: "Profile picture changed"))
    }

    private func change(_ work: (Database) throws -> Void) throws {
        do {
            try work(database())
        } catch {
            NSLog("Database error: %@", String(describing: error))
            throw Problem(field: "", message: "Your results could not be changed. Quit PrepTrack, open it again, then retry.")
        }
        load()
    }

    private func database() throws -> Database {
        try Database(path: folder.appendingPathComponent("preptrack.db"))
    }

    private func show(_ next: Toast) {
        toast = next
        Task {
            try? await Task.sleep(nanoseconds: next.restore == nil ? 3_000_000_000 : 8_000_000_000)
            if toast == next { toast = nil }
        }
    }
}
