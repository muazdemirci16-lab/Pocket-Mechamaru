import SwiftUI
import WebKit

/// Inkhead als echte App: das Spiel (Web/index.html) läuft im Vollbild,
/// ohne Browser-Leiste, komplett aus der App heraus – auch ohne Internet.
@main
struct InkheadApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .ignoresSafeArea()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .background(Color.black)
        }
    }
}

struct GameView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(GameFiles(), forURLScheme: "inkhead")
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) { web.isInspectable = true }
        web.load(URLRequest(url: URL(string: "inkhead://spiel/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Liefert die Spieldateien aus dem App-Paket unter inkhead://spiel/… aus.
/// So funktionieren JavaScript-Module und der Speicher (localStorage) wie auf einer Webseite.
final class GameFiles: NSObject, WKURLSchemeHandler {
    private let webDir: URL? = {
        if let u = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") {
            return u.deletingLastPathComponent()
        }
        // Falls die Dateien in einem Unter-Paket (*.bundle) liegen: danach suchen.
        if let e = FileManager.default.enumerator(at: Bundle.main.bundleURL, includingPropertiesForKeys: nil) {
            for case let u as URL in e where u.lastPathComponent == "index.html" && u.deletingLastPathComponent().lastPathComponent == "Web" {
                return u.deletingLastPathComponent()
            }
        }
        return nil
    }()

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let dir = webDir else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let file = dir.appendingPathComponent(String(path.dropFirst())).standardizedFileURL
        guard file.path.hasPrefix(dir.standardizedFileURL.path), let data = try? Data(contentsOf: file) else {
            let r = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!
            task.didReceive(r); task.didReceive(Data()); task.didFinish(); return
        }
        let r = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                headerFields: ["Content-Type": mime(file.pathExtension), "Content-Length": "\(data.count)"])!
        task.didReceive(r)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func mime(_ ext: String) -> String {
        switch ext.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "woff2": return "font/woff2"
        case "png": return "image/png"
        case "json": return "application/json"
        default: return "application/octet-stream"
        }
    }
}
