// afterthought for Mac: a native window around the journal.
// Starts the bundled server.js with Node, shows it in a WKWebView, and stops it on quit.
// Pages live in ~/Library/Application Support/afterthought/entries.json.
import AppKit
import UniformTypeIdentifiers
import WebKit

let port = 4747 // not 4321, so it never collides with a dev copy
let home = URL(fileURLWithPath: NSHomeDirectory())
let support = home.appendingPathComponent("Library/Application Support/afterthought")
let appURL = URL(string: "http://localhost:\(port)/")!

final class App: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, WKScriptMessageHandler {
  var window: NSWindow!
  var web: WKWebView!
  var server: Process?

  func applicationDidFinishLaunching(_ note: Notification) {
    try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
    buildMenu()
    startServer()

    let config = WKWebViewConfiguration()
    config.userContentController.add(self, name: "chrome")
    // tells the page it's in the app, so it leaves its background clear for the window's blur
    config.userContentController.addUserScript(WKUserScript(source: "document.documentElement.classList.add('in-app')", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    web = WKWebView(frame: .zero, configuration: config)
    web.uiDelegate = self
    web.navigationDelegate = self
    web.setValue(false, forKey: "drawsBackground") // no white flash before the page paints

    window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 820),
                      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    window.title = "afterthought"
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    // see-through window: whatever is behind it shows through, blurred, like Finder's sidebar
    window.isOpaque = false
    window.backgroundColor = .clear
    window.minSize = NSSize(width: 720, height: 520)
    let glass = NSVisualEffectView()
    glass.material = .sidebar
    glass.blendingMode = .behindWindow
    glass.state = .active
    web.frame = glass.bounds
    web.autoresizingMask = [.width, .height]
    glass.addSubview(web)
    window.contentView = glass
    window.center()
    window.setFrameAutosaveName("afterthought.main")
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    load(tries: 0)
  }

  // ---------- server ----------
  func startServer() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = ["node", Bundle.main.resourcePath! + "/server.js"]
    var env = ProcessInfo.processInfo.environment
    // Apps opened from Finder get a bare PATH; add where node and the claude/codex CLIs usually live.
    env["PATH"] = "\(home.path)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
    env["PORT"] = String(port)
    env["AFTERTHOUGHT_DB"] = support.appendingPathComponent("entries.json").path
    env["AFTERTHOUGHT_APP"] = Bundle.main.bundlePath // what an update replaces
    p.environment = env
    let log = support.appendingPathComponent("server.log")
    FileManager.default.createFile(atPath: log.path, contents: nil)
    if let h = try? FileHandle(forWritingTo: log) { p.standardOutput = h; p.standardError = h }
    do { try p.run(); server = p } catch { fail("Couldn't start the journal: \(error.localizedDescription)") }
  }

  func load(tries: Int) {
    URLSession.shared.dataTask(with: appURL) { _, res, _ in
      DispatchQueue.main.async {
        if (res as? HTTPURLResponse)?.statusCode == 200 { self.web.load(URLRequest(url: appURL)); return }
        if self.server?.isRunning == false || tries > 75 {
          return self.fail("The journal didn't start. afterthought needs Node.js (brew install node). Details are in ~/Library/Application Support/afterthought/server.log")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.load(tries: tries + 1) }
      }
    }.resume()
  }

  func fail(_ message: String) {
    let a = NSAlert(); a.messageText = "afterthought"; a.informativeText = message; a.runModal()
    NSApp.terminate(nil)
  }

  func applicationWillTerminate(_ note: Notification) { server?.terminate() }
  func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

  // ---------- page → window: match the title bar to the theme ----------
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
    // "drag": the page was pressed on empty sidebar/frame space, so move the window
    if m.body as? String == "drag" { if let e = NSApp.currentEvent { window.performDrag(with: e) }; return }
    if m.body as? String == "update" { return installUpdate() }
    // otherwise the page's background colour: light or dark theme decides the blur's tint
    guard let hex = m.body as? String, hex.hasPrefix("#"), hex.count == 7, let v = Int(hex.dropFirst(), radix: 16) else { return }
    window.appearance = NSAppearance(named: (v >> 16 & 255) > 128 ? .aqua : .darkAqua)
  }

  // ---------- updates: update.js has downloaded and checked the new app; swap it in once this one has quit ----------
  func installUpdate() {
    let fresh = support.appendingPathComponent("update/afterthought.app").path
    guard FileManager.default.fileExists(atPath: fresh) else { return }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/sh")
    // the old app is only removed once the new one is in its place
    p.arguments = ["-c", """
      while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
      rm -rf "$2.old"
      if mv "$2" "$2.old"; then
        if mv "$3" "$2"; then rm -rf "$2.old"; else rm -rf "$2"; mv "$2.old" "$2"; fi
      fi
      open "$2"
      """, "update", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath, fresh]
    do { try p.run(); NSApp.terminate(nil) } catch { NSSound.beep() }
  }
  @objc func checkForUpdates() { web.evaluateJavaScript("showUpdates()") }

  // ---------- dialogs the page uses (confirm before Tear out) ----------
  func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage msg: String, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping (Bool) -> Void) {
    let a = NSAlert(); a.messageText = msg; a.addButton(withTitle: "OK"); a.addButton(withTitle: "Cancel")
    a.beginSheetModal(for: window) { done($0 == .alertFirstButtonReturn) }
  }
  func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage msg: String, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping () -> Void) {
    let a = NSAlert(); a.messageText = msg
    a.beginSheetModal(for: window) { _ in done() }
  }
  // "Add a picture": WKWebView shows no file picker unless the app provides one
  func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler done: @escaping ([URL]?) -> Void) {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = p.allowsMultipleSelection
    panel.canChooseDirectories = false
    panel.allowedContentTypes = [.png, .jpeg, .gif, .webP, .mpeg4Movie, .quickTimeMovie] + ["m4v", "webm"].compactMap { UTType(filenameExtension: $0) }
    panel.beginSheetModal(for: window) { done($0 == .OK ? panel.urls : nil) }
  }
  // the mic: allow it for the journal itself only
  func webView(_ w: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo,
               type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
    decisionHandler(origin.host == "localhost" && origin.port == port ? .grant : .deny)
  }

  // ---------- links open in the browser; "Download" saves to ~/Downloads ----------
  func webView(_ w: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    if action.shouldPerformDownload { return decisionHandler(.download) }
    if let url = action.request.url, url.host != "localhost", ["http", "https", "mailto"].contains(url.scheme ?? "") {
      NSWorkspace.shared.open(url); return decisionHandler(.cancel)
    }
    decisionHandler(.allow)
  }
  func webView(_ w: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
  func webView(_ w: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }
  func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename name: String, completionHandler done: @escaping (URL?) -> Void) {
    let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    var url = downloads.appendingPathComponent(name), n = 2
    while FileManager.default.fileExists(atPath: url.path) {
      let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
      url = downloads.appendingPathComponent("\(base) \(n).\(ext)"); n += 1
    }
    done(url)
  }
  func downloadDidFinish(_ d: WKDownload) { NSSound(named: "Pop")?.play() }

  // ---------- menu: without it, ⌘C / ⌘V / ⌘Q don't work ----------
  func buildMenu() {
    let main = NSMenu()
    func menu(_ title: String, _ items: [NSMenuItem]) {
      let top = NSMenuItem(); let m = NSMenu(title: title); items.forEach(m.addItem); top.submenu = m; main.addItem(top)
    }
    func item(_ t: String, _ a: Selector?, _ k: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
      let i = NSMenuItem(title: t, action: a, keyEquivalent: k); i.keyEquivalentModifierMask = mods; return i
    }
    menu("afterthought", [item("About afterthought", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
                          item("Check for Updates…", #selector(checkForUpdates), ""), .separator(),
                          item("Hide afterthought", #selector(NSApplication.hide(_:)), "h"), .separator(),
                          item("Quit afterthought", #selector(NSApplication.terminate(_:)), "q")])
    menu("Edit", [item("Undo", Selector(("undo:")), "z"), item("Redo", Selector(("redo:")), "z", [.command, .shift]), .separator(),
                  item("Cut", #selector(NSText.cut(_:)), "x"), item("Copy", #selector(NSText.copy(_:)), "c"),
                  item("Paste", #selector(NSText.paste(_:)), "v"), item("Select All", #selector(NSText.selectAll(_:)), "a")])
    menu("View", [item("Reload", #selector(reload), "r")])
    menu("Window", [item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), item("Close", #selector(NSWindow.performClose(_:)), "w")])
    NSApp.mainMenu = main
  }
  @objc func reload() { web.reload() }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
