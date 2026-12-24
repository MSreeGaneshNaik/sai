import Cocoa
import WebKit

@main
enum PageTests {
    static let fill = """
    const set = (id, value) => {
      const field = document.getElementById(id);
      field.value = value;
      field.dispatchEvent(new Event('input', { bubbles: true }));
    };
    const pause = () => new Promise(done => setTimeout(done, 500));
    const text = selector => document.querySelector(selector)?.textContent ?? '';
    """

    @MainActor
    static func check(_ name: String, _ passed: Bool) {
        print(passed ? "pass" : "FAIL", name)
        if !passed { exit(1) }
    }

    @MainActor
    static func run(_ delegate: AppDelegate, reopened: Bool) async throws {
        var page: WKWebView?
        for _ in 0..<100 {
            try await Task.sleep(nanoseconds: 100_000_000)
            page = NSApp.windows.lazy.compactMap { $0.contentView as? WKWebView }.first
            if let page, try await page.evaluateJavaScript("document.querySelector('#kpis dt') !== null && document.getElementById('note').hidden") as? Bool == true { break }
        }
        guard let page, let window = page.window else { return check("window opens", false) }
        func ask(_ script: String) async throws -> String {
            try await page.callAsyncJavaScript(fill + script, contentWorld: .page) as? String ?? ""
        }

        if reopened {
            check("chosen picture is there after reopening", try await ask("return document.querySelector('.me .face').src.slice(0, 15)") == "data:image/jpeg")
            check("result is there after reopening", try await ask("return text('#hist [data-id]')") == "Page test")
            return
        }

        let blank = try await ask("""
        const select = document.getElementById('exam');
        const filled = Object.keys(EXAMS).filter(exam => {
          select.value = exam;
          select.dispatchEvent(new Event('change'));
          return !document.querySelector('#hist .none') || !document.querySelector('#plot .empty') || text('#prof').match(/[1-9]/);
        });
        select.value = 'SSC CGL Tier 1';
        select.dispatchEvent(new Event('change'));
        return filled.join();
        """)
        check("every exam starts blank \(blank)", blank.isEmpty)

        let saved = try await ask("""
        document.getElementById('add').click();
        set('f-label', 'Page test');
        for (const [key] of subjectsOf('SSC CGL Tier 1')) { set(`f-${key}-m`, '30.25'); set(`f-${key}-c`, '17'); set(`f-${key}-w`, '5'); }
        document.getElementById('save').click();
        await pause();
        return text('#hist [data-id]') + text('#hist .m');
        """)
        check("photo loads as the logo and profile picture", try await page.evaluateJavaScript("[...document.images].length === 3 && [...document.images].every(image => image.naturalWidth > 0)") as? Bool == true)
        check("form saves through the page", saved == "Page test121")

        let streak = try await ask("""
        const Real = Date, shift = 3 * 864e5, before = text('#prof dd');
        window.Date = class extends Real {
          constructor(...parts) { parts.length ? super(...parts) : super(Real.now() + shift); }
          static now() { return Real.now() + shift; }
        };
        dispatchEvent(new Event('focus'));
        const after = text('#prof dd');
        window.Date = Real;
        return before + after;
        """)
        check("streak is recounted on a new day", streak == "1 🔥0 🔥")

        let exams = try await ask("""
        const select = document.getElementById('exam'), wrong = [];
        for (const [exam, { subjects }] of Object.entries(EXAMS)) {
          select.value = exam;
          select.dispatchEvent(new Event('change'));
          document.querySelector('#tabs button').click();
          const total = subjects.reduce((sum, [, , max]) => sum + max, 0);
          document.getElementById('add').click();
          set('f-label', 'Full');
          for (const [key, , max] of subjects) { set(`f-${key}-m`, max); set(`f-${key}-c`, 1); set(`f-${key}-w`, 0); }
          document.getElementById('save').click();
          await pause();
          const tabs = [...document.querySelectorAll('#tabs button')].map(tab => tab.textContent).join();
          if (text('#hist .m') !== String(total) || tabs !== ['Overall', ...subjects.map(([, name]) => name)].join() || !text('#rules').startsWith(`Maximum: ${total} marks`)) wrong.push(exam + text('#err'));
          for (const tab of document.querySelectorAll('#tabs button')) tab.click();
          await api.remove(document.querySelector('#hist [data-id]').dataset.id);
        }
        select.value = 'SSC CGL Tier 1';
        select.dispatchEvent(new Event('change'));
        return wrong.join();
        """)
        check("every exam saves full marks through its own form \(exams)", exams.isEmpty)

        var asked = 0
        delegate.askToDiscard = { asked += 1; return false }
        _ = try await ask("document.getElementById('add').click(); await pause();")
        check("untouched form does not ask", delegate.applicationShouldTerminate(NSApp) == .terminateNow && asked == 0)
        _ = try await ask("set('f-label', 'Half typed'); await pause();")
        window.performClose(nil)
        check("closing asks and keeps the form", asked == 1 && window.isVisible)
        NSApp.terminate(nil)
        check("quitting asks and keeps the form", asked == 2 && window.isVisible)
        check("typing is still there", try await ask("return document.getElementById('f-label').value") == "Half typed")
        _ = try await ask("document.getElementById('cancel').click(); await pause();")
        check("cancelled form does not ask", delegate.applicationShouldTerminate(NSApp) == .terminateNow && asked == 2)

        let picture = try await ask("""
        const choose = async blob => {
          const files = new DataTransfer();
          files.items.add(new File([blob], 'picture.png', { type: 'image/png' }));
          document.getElementById('file').files = files.files;
          document.getElementById('file').dispatchEvent(new Event('change'));
          await pause();
        };
        const faces = () => [...document.querySelectorAll('.face')].map(image => image.src);
        await choose(new Blob(['not a picture']));
        const refused = faces().every(source => source.endsWith('photo.jpg')) && text('#toast span').startsWith('That picture');
        const canvas = document.createElement('canvas');
        canvas.width = 900; canvas.height = 400;
        const paint = canvas.getContext('2d');
        paint.fillStyle = 'red'; paint.fillRect(0, 0, 900, 400);
        paint.fillStyle = 'blue'; paint.fillRect(250, 0, 400, 400);
        await choose(await new Promise(done => canvas.toBlob(done)));
        const image = document.querySelector('.who .face');
        await image.decode();
        paint.drawImage(image, 0, 0);
        const [red, , blue] = paint.getImageData(2, 128, 1, 1).data;
        const logo = document.querySelector('.mark').src.endsWith('photo.jpg');
        return [refused, faces().every(source => source.startsWith('data:')), image.naturalWidth === 256, blue > 200 && red < 60, logo].join();
        """)
        check("only the profile picture changes, cropped square \(picture)", picture == "true,true,true,true,true")
    }

    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.accessory)
        Task { @MainActor in
            do {
                try await run(delegate, reopened: UserDefaults.standard.bool(forKey: "reopened"))
                NSApp.terminate(nil)
            } catch {
                print("FAIL", error)
                exit(1)
            }
        }
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}
