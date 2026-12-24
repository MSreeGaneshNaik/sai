import Cocoa
import UniformTypeIdentifiers
import WebKit

final class PageHandler: NSObject, WKURLSchemeHandler {
    private let folder: URL
    private let api: Api

    init(folder: URL, api: Api) {
        self.folder = folder.standardizedFileURL
        self.api = api
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        if url.path.hasPrefix("/api/") {
            let reply = api.handle(method: task.request.httpMethod ?? "GET", path: url.path, body: body(of: task.request))
            send(task, url, reply.status, "application/json", reply.body)
            return
        }
        let file = folder.appendingPathComponent(url.path == "/" ? "index.html" : url.path).standardizedFileURL
        guard file.path.hasPrefix(folder.path + "/"), let data = try? Data(contentsOf: file) else {
            send(task, url, 404, "text/plain", Data())
            return
        }
        send(task, url, 200, UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream", data)
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func body(of request: URLRequest) -> Data? {
        if let data = request.httpBody { return data }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { return data }
            data.append(buffer, count: count)
        }
    }

    private func send(_ task: WKURLSchemeTask, _ url: URL, _ status: Int, _ type: String, _ data: Data) {
        let headers = ["Content-Type": type, "Content-Length": String(data.count), "Cache-Control": "no-store"]
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else { return }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private static let home = URL(string: "preptrack://app/")!
    var askToDiscard = AppDelegate.showDiscardAlert
    private var window: NSWindow!
    private var unsaved = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .aqua)
        NSApp.mainMenu = menu()

        let configuration = WKWebViewConfiguration()
        let web = Bundle.main.resourceURL!.appendingPathComponent("web")
        configuration.setURLSchemeHandler(PageHandler(folder: web, api: Api(path: databasePath())), forURLScheme: "preptrack")
        configuration.userContentController.add(self, name: "unsaved")
        let page = WKWebView(frame: .zero, configuration: configuration)
        let cream = NSColor(srgbRed: 244 / 255, green: 237 / 255, blue: 221 / 255, alpha: 1)
        page.underPageBackgroundColor = cream
        page.navigationDelegate = self
        page.uiDelegate = self

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 860), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "PrepTrack"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = cream
        window.contentMinSize = NSSize(width: 420, height: 560)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = page
        window.center()
        window.setFrameAutosaveName("PrepTrack")
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(page)
        page.load(URLRequest(url: Self.home))
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        NSApp.terminate(nil)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        !unsaved || askToDiscard() ? .terminateNow : .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        window.orderOut(nil)
        Thread.sleep(forTimeInterval: 0.5)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        unsaved = message.body as? Bool ?? false
    }

    private static func showDiscardAlert() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Discard this test result?"
        alert.informativeText = "What you typed has not been saved."
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Discard and Quit")
        return alert.runModal() == .alertSecondButtonReturn
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.scheme == "preptrack" ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.prompt = "Use Picture"
        panel.beginSheetModal(for: window) { answer in
            completionHandler(answer == .OK ? panel.urls : nil)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        unsaved = false
        webView.load(URLRequest(url: Self.home))
    }

    private func databasePath() -> URL {
        if let folder = UserDefaults.standard.string(forKey: "data") {
            return URL(fileURLWithPath: folder).appendingPathComponent("preptrack.db")
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PrepTrack/preptrack.db")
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
enum PrepTrack {
    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}
#endif
