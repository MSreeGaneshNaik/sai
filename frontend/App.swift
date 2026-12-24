import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var askToDiscard = AppDelegate.showDiscardAlert
    let model = Model(folder: AppDelegate.dataFolder())
    private var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .aqua)
        NSApp.mainMenu = menu()

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 860), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "PrepTrack"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Color.ground)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: Dashboard(model: model).frame(minWidth: 760, minHeight: 560))
        window.center()
        window.setFrameAutosaveName("PrepTrack")
        window.makeKeyAndOrderFront(nil)
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.load()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        NSApp.terminate(nil)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        !model.unsaved || askToDiscard() ? .terminateNow : .terminateCancel
    }

    private static func showDiscardAlert() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Discard this test result?"
        alert.informativeText = "What you typed has not been saved."
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Discard and Quit")
        return alert.runModal() == .alertSecondButtonReturn
    }

    private static func dataFolder() -> URL {
        if let folder = UserDefaults.standard.string(forKey: "data") { return URL(fileURLWithPath: folder) }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PrepTrack")
    }

    private func menu() -> NSMenu {
        let bar = NSMenu()
        add(to: bar, "PrepTrack", [
            ("About PrepTrack", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
            nil,
            ("Hide PrepTrack", #selector(NSApplication.hide(_:)), "h"),
            ("Quit PrepTrack", #selector(NSApplication.terminate(_:)), "q")
        ])
        add(to: bar, "Edit", [
            ("Undo", Selector(("undo:")), "z"),
            ("Redo", Selector(("redo:")), "Z"),
            nil,
            ("Cut", #selector(NSText.cut(_:)), "x"),
            ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"),
            ("Select All", #selector(NSText.selectAll(_:)), "a")
        ])
        add(to: bar, "Window", [
            ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            ("Zoom", #selector(NSWindow.performZoom(_:)), ""),
            ("Close", #selector(NSWindow.performClose(_:)), "w")
        ])
        return bar
    }

    private func add(to bar: NSMenu, _ title: String, _ items: [(String, Selector, String)?]) {
        let menu = NSMenu(title: title)
        for item in items {
            if let (name, action, key) = item {
                menu.addItem(withTitle: name, action: action, keyEquivalent: key)
            } else {
                menu.addItem(.separator())
            }
        }
        let holder = NSMenuItem()
        holder.submenu = menu
        bar.addItem(holder)
    }
}

#if !TESTING
@main
@MainActor
enum PrepTrack {
    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}
#endif
