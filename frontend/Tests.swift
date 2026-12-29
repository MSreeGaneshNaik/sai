import SwiftUI

@main
@MainActor
enum ScreenTests {
    static func check(_ name: String, _ passed: Bool) {
        print(passed ? "pass" : "FAIL", name)
        fflush(stdout)
        if !passed { exit(1) }
    }

    static func pause(_ seconds: Double = 0.15) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    static func press(_ window: NSWindow, _ text: String, _ code: UInt16 = 0) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            NSApp.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!)
        }
    }

    static func snapshot(_ window: NSWindow, _ name: String) {
        guard let folder = UserDefaults.standard.string(forKey: "shots"), let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    static func brightness(_ window: NSWindow) -> CGFloat {
        guard let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return -1 }
        view.cacheDisplay(in: view.bounds, to: image)
        return image.colorAt(x: 8, y: image.pixelsHigh / 2)?.usingColorSpace(.sRGB)?.brightnessComponent ?? -1
    }

    static func run(_ delegate: AppDelegate) async {
        await pause(0.5)
        let model = delegate.model
        guard let window = NSApp.windows.first(where: { $0.title == "PrepTrack" }) else { return check("window opens", false) }

        if UserDefaults.standard.bool(forKey: "reopened") {
            check("results are there after reopening", model.all.count == Exam.all.count)
            check("dark mode is remembered", model.look == .dark && brightness(window) < 0.2)
            check("exam is remembered", model.exam == Exam.all[5])
            check("chosen picture is there after reopening", model.picture !== Model.photo && model.picture.size == NSSize(width: 400, height: 400))
            return
        }

        check("starts blank", model.all.isEmpty && !model.loadFailed)
        check("matches the Mac at first", model.look == .system && NSApp.appearance == nil)
        model.look = .light
        await pause()
        check("light mode is light", brightness(window) > 0.8)
        for exam in Exam.all {
            model.exam = exam
            await pause()
            snapshot(window, "\(exam.name) blank")
            model.add()
            await pause(0.6)
            let answers = ["Full"] + exam.subjects.flatMap { [String($0.maximum), "20", "5"] }
            for answer in answers {
                check("form waits for every answer", model.editing != nil)
                for letter in answer { press(window, String(letter)) }
                await pause(0.05)
                if answer == answers.last { snapshot(window, "\(exam.name) form") }
                press(window, "\r", 36)
                await pause()
            }
            check("\(exam.name) saves full marks typed into the form", model.editing == nil && model.tests.count == 1 && model.tests[0].score(nil).marks == Double(exam.maximum))
            await pause(0.4)
            snapshot(window, "\(exam.name) saved")
            model.subject = exam.subjects[0]
            await pause()
            snapshot(window, "\(exam.name) subject")
        }

        let test = model.tests[0]
        model.edit(test)
        await pause(0.6)
        press(window, "9")
        await pause()
        check("typing marks the form unsaved", model.unsaved)
        var asked = 0
        delegate.askToDiscard = { asked += 1; return false }
        window.performClose(nil)
        check("closing asks and keeps the form", asked == 1 && window.isVisible && model.editing != nil)
        NSApp.terminate(nil)
        check("quitting asks and keeps the form", asked == 2 && model.editing != nil)
        press(window, "\u{1b}", 53)
        await pause()
        check("escape closes the form without saving", model.editing == nil && !model.unsaved && model.tests == [test])
        check("nothing unsaved does not ask", delegate.applicationShouldTerminate(NSApp) == .terminateNow && asked == 2)

        model.edit(test)
        await pause(0.6)
        for answer in ["Changed", "250.5", "30", "10"] {
            for letter in answer { press(window, String(letter)) }
            await pause(0.05)
            press(window, "\t", 48)
            await pause()
            if answer == "Changed" {
                while !(window.firstResponder is NSTextView) {
                    press(window, "\t", 48)
                    await pause()
                }
            }
        }
        snapshot(window, "editing")
        press(window, "\r", 36)
        await pause()
        check("a past result can be changed", model.tests.count == 1 && model.tests[0].id == test.id && model.tests[0].label == "Changed" && model.tests[0].subjects == ["technical": Score(marks: 250.5, correct: 30, wrong: 10)])
        var moved = Entry(model.tests[0], exam: model.exam)
        moved.date = Date().addingTimeInterval(-5 * 86400)
        try? model.save(moved)
        check("its date can be changed", model.tests.count == 1 && model.tests[0].date == Day.text(moved.date))
        window.setContentSize(NSSize(width: 1240, height: 1300))
        await pause(0.4)
        snapshot(window, "history")

        let changed = model.tests[0]
        try? model.delete(changed.id)
        check("delete offers undo", model.tests.isEmpty && model.toast?.restore == changed)
        model.undo(changed)
        check("undo restores", model.tests == [changed])

        let picture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: picture) }
        try? Data("not a picture".utf8).write(to: picture)
        model.usePicture(picture)
        check("a bad picture is refused", model.picture === Model.photo && model.toast?.message.hasPrefix("That picture") == true)
        let wide = NSImage(size: NSSize(width: 900, height: 400), flipped: false) { area in
            NSColor.red.setFill()
            area.fill()
            NSColor.blue.setFill()
            NSRect(x: 250, y: 0, width: 400, height: 400).fill()
            return true
        }
        let pixels = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 900, pixelsHigh: 400, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
        wide.draw(in: NSRect(x: 0, y: 0, width: 900, height: 400))
        NSGraphicsContext.restoreGraphicsState()
        try? pixels.representation(using: .png, properties: [:])?.write(to: picture)
        model.usePicture(picture)
        let corner = model.picture.tiffRepresentation.flatMap(NSBitmapImageRep.init)?.colorAt(x: 2, y: 200)
        check("the picture is cropped to its middle square", model.picture.size == NSSize(width: 400, height: 400) && (corner?.blueComponent ?? 0) > 0.8 && (corner?.redComponent ?? 1) < 0.3)
        check("the window has a smallest size", window.contentMinSize == NSSize(width: 760, height: 560))
        window.setContentSize(window.contentMinSize)
        model.subject = nil
        await pause(0.4)
        snapshot(window, "narrow")

        let results = model.all
        window.setContentSize(NSSize(width: 1240, height: 1300))
        model.look = .dark
        await pause(0.4)
        check("dark mode is dark", brightness(window) < 0.2)
        snapshot(window, "dark")
        model.subject = model.exam.subjects[0]
        await pause()
        snapshot(window, "dark subject")
        model.edit(model.tests[0])
        await pause(0.6)
        snapshot(window, "dark form")
        model.close()
        model.load()
        check("dark mode leaves results alone", model.all == results)
    }

    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.accessory)
        Task {
            await run(delegate)
            NSApp.terminate(nil)
        }
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}
