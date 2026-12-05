import SwiftUI
import WebKit
import Network
import UIKit
import AuthenticationServices

final class BrowserModel: ObservableObject {
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var hasRenderedPage = false
    @Published var errorMessage: String?
    @Published var isOffline = false
    @Published var keyboardVisible = false
    @Published var shareItem: URL?
    @Published var googleBlocked = false

    weak var webView: WKWebView?
    var pendingCommand: String?
    var startURL = Site.chat
    var lastGoogleOAuthURL: URL?
    let systemAuth = SystemAuthBroker()

    enum Script {
        static let bootstrap = """
        (function () {
          try { localStorage.setItem('nm-theme', 'dark'); } catch (e) {}
          var root = document.documentElement;
          root.classList.add('dark-mode', 'nm-js', 'nomask-native-app');
          var vp = document.querySelector('meta[name="viewport"]');
          if (!vp) {
            vp = document.createElement('meta');
            vp.setAttribute('name', 'viewport');
            document.head.appendChild(vp);
          }
          vp.setAttribute('content', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no');
          if (!document.getElementById('nomask-native-css')) {
            var style = document.createElement('style');
            style.id = 'nomask-native-css';
            style.textContent = `
              html.nomask-native-app, html.nomask-native-app body {
                background: #0d0d0d !important;
                overscroll-behavior: none;
              }
              html.nomask-native-app * { -webkit-touch-callout: none; }
              html.nomask-native-app input,
              html.nomask-native-app textarea,
              html.nomask-native-app [contenteditable],
              html.nomask-native-app [contenteditable="true"] {
                -webkit-user-select: text !important;
                user-select: text !important;
                -webkit-touch-callout: default !important;
              }
              html.nomask-native-app #nm-preloader,
              html.nomask-native-app .discount-banner,
              html.nomask-native-app .discount-banner-inner,
              html.nomask-native-app footer,
              html.nomask-native-app nav[aria-label="Footer"],
              html.nomask-native-app nav[aria-label="Main"],
              html.nomask-native-app body > header,
              html.nomask-native-app [class*="cookie-banner"],
              html.nomask-native-app [id*="cookie-banner"],
              html.nomask-native-app .chat-page-topbar,
              html.nomask-native-app .app-topbar,
              html.nomask-native-app .image-page-topbar {
                display: none !important;
              }
            `;
            (document.head || document.documentElement).appendChild(style);
          }
          window.__nomaskNative = {
            clickMatching: function (patterns) {
              var nodes = Array.from(document.querySelectorAll('button, a, [role="button"], [aria-label], [title]'));
              for (var i = 0; i < nodes.length; i++) {
                var el = nodes[i];
                var hay = ((el.innerText || '') + ' ' + (el.getAttribute('aria-label') || '') + ' ' + (el.getAttribute('title') || '')).trim();
                for (var p = 0; p < patterns.length; p++) {
                  if (patterns[p].test(hay)) { el.click(); return 'clicked'; }
                }
              }
              return 'missing';
            },
            newChat: function () {
              var r = this.clickMatching([/\\bnew chat\\b/i, /new conversation/i, /start new/i]);
              if (r === 'clicked') return r;
              var link = document.querySelector('a[href="/chat"], a[href="https://nomask.ai/chat"]');
              if (link) { link.click(); return 'clicked-link'; }
              location.href = 'https://nomask.ai/chat';
              return 'navigated';
            },
            openHistory: function () {
              var sel = document.querySelector('.chat-topbar-sidebar-btn, .app-topbar-btn, [aria-label*="sidebar" i], [aria-label*="history" i], [aria-label*="chats" i], [aria-label*="menu" i]');
              if (sel) { sel.click(); return 'clicked'; }
              return this.clickMatching([/\\bhistory\\b/i, /\\bchats\\b/i, /sidebar/i]);
            },
            openModels: function () {
              var sel = document.querySelector('.chat-topbar-control, [aria-label*="model" i]');
              if (sel) { sel.click(); return 'clicked'; }
              return this.clickMatching([/\\bmodel\\b/i, /choose model/i]);
            }
          };
        })();
        """

        static let newChat = "window.__nomaskNative && window.__nomaskNative.newChat();"
        static let openHistory = "window.__nomaskNative && window.__nomaskNative.openHistory();"
        static let openModels = "window.__nomaskNative && window.__nomaskNative.openModels();"
    }

    func attach(_ webView: WKWebView) {
        self.webView = webView
    }

    func load(_ url: URL) {
        errorMessage = nil
        isLoading = true
        if Site.isOwned(url) { googleBlocked = false }
        webView?.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
    }

    func openChat() {
        let current = webView?.url?.absoluteString ?? ""
        if current.contains("/chat") { return }
        load(Site.chat)
    }

    func newChat() {
        if let current = webView?.url, Site.isOwned(current), current.path.hasPrefix("/chat") {
            runScript(Script.newChat)
        } else {
            load(Site.chat)
        }
    }

    func openHistory() {
        if let current = webView?.url, Site.isOwned(current), current.path.hasPrefix("/chat") {
            runScript(Script.openHistory)
        } else {
            load(Site.chat)
            pendingCommand = Script.openHistory
        }
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }

    func reload() {
        errorMessage = nil
        if webView?.url != nil {
            webView?.reload()
        } else {
            load(startURL)
        }
    }

    func retry() {
        errorMessage = nil
        if let url = webView?.url {
            load(url)
        } else {
            load(startURL)
        }
    }

    func runScript(_ script: String) {
        if let webView {
            webView.evaluateJavaScript(script, completionHandler: nil)
        } else {
            pendingCommand = script
        }
    }

    func flushPending() {
        guard let pendingCommand, let webView else { return }
        self.pendingCommand = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            webView.evaluateJavaScript(pendingCommand, completionHandler: nil)
        }
    }

    func openCurrentInAppBrowser() {
        InAppBrowser.present(url: webView?.url ?? startURL, title: "NoMask AI")
    }

    func shareCurrentPage() {
        shareItem = webView?.url ?? startURL
    }

    func share(file url: URL) {
        shareItem = url
    }

    func useEmailLogin() {
        googleBlocked = false
        load(Site.login)
    }

    func retryGoogleLogin() {
        googleBlocked = false
        load(Site.googleLogin)
    }

    func startSystemGoogleSignIn() {
        let url = lastGoogleOAuthURL ?? Site.googleLogin
        systemAuth.start(url: url) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let callback):
                    self?.googleBlocked = false
                    self?.load(callback)
                case .failure:
                    self?.googleBlocked = true
                }
            }
        }
    }

    func clearSiteData() {
        let store = WKWebsiteDataStore.default()
        store.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
            store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: records) {
                DispatchQueue.main.async {
                    HTTPCookieStorage.shared.removeCookies(since: .distantPast)
                    self.hasRenderedPage = false
                    self.googleBlocked = false
                    self.load(Site.chat)
                }
            }
        }
    }

    func syncFromWebView() {
        canGoBack = webView?.canGoBack ?? false
        canGoForward = webView?.canGoForward ?? false
        isLoading = webView?.isLoading ?? false
    }
}

struct WebView: UIViewRepresentable {
    @ObservedObject var model: BrowserModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = WebKitStore.processPool
        config.websiteDataStore = WebKitStore.dataStore
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.suppressesIncrementalRendering = false

        let start = WKUserScript(source: BrowserModel.Script.bootstrap, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        let end = WKUserScript(source: BrowserModel.Script.bootstrap, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
        config.userContentController.addUserScript(start)
        config.userContentController.addUserScript(end)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = Site.safariUserAgent
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 13 / 255, green: 13 / 255, blue: 13 / 255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.delegate = context.coordinator
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.scrollView.minimumZoomScale = 1
        webView.scrollView.maximumZoomScale = 1

        let refresh = UIRefreshControl()
        refresh.tintColor = UIColor(red: 216 / 255, green: 250 / 255, blue: 90 / 255, alpha: 1)
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.refresh), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        webView.scrollView.alwaysBounceVertical = true

        context.coordinator.observe(webView)
        model.attach(webView)
        webView.load(URLRequest(url: model.startURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.customUserAgent = Site.safariUserAgent
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, UIScrollViewDelegate {
        let model: BrowserModel
        private var observations: [NSKeyValueObservation] = []
        private var monitor: NWPathMonitor?
        private var keyboardOn: NSObjectProtocol?
        private var keyboardOff: NSObjectProtocol?
        private var downloadDestinations: [ObjectIdentifier: URL] = [:]

        init(model: BrowserModel) {
            self.model = model
            super.init()
            startMonitor()
            keyboardOn = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
                self?.model.keyboardVisible = true
            }
            keyboardOff = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
                self?.model.keyboardVisible = false
            }
        }

        deinit {
            monitor?.cancel()
            if let keyboardOn { NotificationCenter.default.removeObserver(keyboardOn) }
            if let keyboardOff { NotificationCenter.default.removeObserver(keyboardOff) }
        }

        func observe(_ webView: WKWebView) {
            observations.append(contentsOf: [
                webView.observe(\.canGoBack) { [weak self] _, _ in self?.sync() },
                webView.observe(\.canGoForward) { [weak self] _, _ in self?.sync() },
                webView.observe(\.isLoading) { [weak self] _, _ in self?.sync() },
                webView.observe(\.url) { [weak self] _, _ in self?.sync() }
            ])
        }

        private func sync() {
            DispatchQueue.main.async { self.model.syncFromWebView() }
        }

        private func startMonitor() {
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { [weak self] path in
                DispatchQueue.main.async {
                    self?.model.isOffline = path.status != .satisfied
                }
            }
            monitor.start(queue: DispatchQueue(label: "nomask.network"))
            self.monitor = monitor
        }

        @objc func refresh(_ control: UIRefreshControl) {
            model.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                control.endRefreshing()
            }
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            if scrollView.zoomScale != 1 { scrollView.zoomScale = 1 }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.model.isLoading = true
                self.model.errorMessage = nil
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript(BrowserModel.Script.bootstrap, completionHandler: nil)
            if let url = webView.url {
                inspectForGoogleBlock(webView: webView, url: url)
                if Site.isOwned(url), url.path.contains("/auth/google/callback") || url.path.contains("/chat") || url.path.contains("/login") == false {
                    // A successful return from Google lands on the callback, then usually /chat.
                }
                if Site.isOwned(url) {
                    DispatchQueue.main.async { self.model.googleBlocked = false }
                }
            }
            DispatchQueue.main.async {
                self.model.isLoading = false
                self.model.hasRenderedPage = true
                self.model.errorMessage = nil
                self.model.syncFromWebView()
                self.model.flushPending()
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            fail(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            fail(error)
        }

        private func fail(_ error: Error) {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.model.isLoading = false
                self.model.errorMessage = self.model.isOffline
                    ? "Check your connection, then try again."
                    : (ns.localizedDescription.isEmpty ? "The page could not be loaded." : ns.localizedDescription)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "mailto" || scheme == "tel" || scheme == "sms" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            if let host = url.host, Site.isGoogleHost(url) || host.contains("accounts.google") {
                model.lastGoogleOAuthURL = url
            }
            if Site.isGoogleBlocked(url: url) {
                DispatchQueue.main.async { self.model.googleBlocked = true }
            }

            // Never send NoMask or sign-in / auth hosts out of the app.
            if Site.staysInPrimaryWebView(url) {
                decisionHandler(.allow)
                return
            }

            if scheme == "http" || scheme == "https" {
                decisionHandler(.cancel)
                InAppBrowser.present(url: url, title: url.host ?? "Page")
                return
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if let url = navigationResponse.response.url, Site.isGoogleBlocked(url: url) {
                DispatchQueue.main.async { self.model.googleBlocked = true }
            }
            if !navigationResponse.canShowMIMEType {
                decisionHandler(.download)
                return
            }
            if let mime = navigationResponse.response.mimeType?.lowercased(),
               mime.contains("octet-stream") || mime.contains("zip") || mime.contains("application/pdf") {
                if navigationResponse.isForMainFrame {
                    decisionHandler(.download)
                    return
                }
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            // Must use the configuration WebKit gives us so the popup shares the
            // process pool and can post the OAuth result back to the opener.
            let child = WKWebView(frame: .zero, configuration: configuration)
            child.customUserAgent = Site.safariUserAgent
            child.navigationDelegate = self
            child.uiDelegate = self
            child.allowsBackForwardNavigationGestures = true
            child.allowsLinkPreview = false
            child.isOpaque = false
            child.backgroundColor = UIColor(red: 13 / 255, green: 13 / 255, blue: 13 / 255, alpha: 1)
            child.scrollView.pinchGestureRecognizer?.isEnabled = false
            observe(child)
            InAppBrowser.present(existing: child, title: "Sign in")
            return child
        }

        func webViewDidClose(_ webView: WKWebView) {
            InAppBrowser.dismiss(containing: webView)
            if let main = model.webView, main !== webView {
                main.reload()
            }
        }

        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(.grant)
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            presentAlert(title: "NoMask AI", message: message, completion: { completionHandler() })
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let alert = UIAlertController(title: "NoMask AI", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
            InAppBrowser.topController()?.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            let alert = UIAlertController(title: "NoMask AI", message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
            InAppBrowser.topController()?.present(alert, animated: true)
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nomask-downloads", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var name = suggestedFilename.isEmpty ? "download" : suggestedFilename
            var dest = dir.appendingPathComponent(name)
            var i = 1
            while FileManager.default.fileExists(atPath: dest.path) {
                let base = URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
                let ext = URL(fileURLWithPath: name).pathExtension
                name = ext.isEmpty ? "\(base)-\(i)" : "\(base)-\(i).\(ext)"
                dest = dir.appendingPathComponent(name)
                i += 1
            }
            downloadDestinations[ObjectIdentifier(download)] = dest
            completionHandler(dest)
        }

        func downloadDidFinish(_ download: WKDownload) {
            let dest = downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
            DispatchQueue.main.async {
                if let dest { self.model.share(file: dest) }
            }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        }

        private func inspectForGoogleBlock(webView: WKWebView, url: URL) {
            guard Site.isGoogleHost(url) || Site.isGoogleBlocked(url: url) else { return }
            if Site.isGoogleBlocked(url: url) {
                DispatchQueue.main.async { self.model.googleBlocked = true }
                return
            }
            webView.evaluateJavaScript("document.documentElement ? document.documentElement.innerText : ''") { result, _ in
                let text = result as? String
                if let text, Site.isGoogleBlocked(url: url, html: text) {
                    DispatchQueue.main.async { self.model.googleBlocked = true }
                }
            }
        }

        private func presentAlert(title: String, message: String, completion: @escaping () -> Void) {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion() })
            InAppBrowser.topController()?.present(alert, animated: true)
        }
    }
}

/// In-app window used for OAuth pop-ups and for ordinary external links,
/// so the user is never sent out to Safari.
enum InAppBrowser {
    static func present(url: URL, title: String) {
        let config = WKWebViewConfiguration()
        config.processPool = WebKitStore.processPool
        config.websiteDataStore = WebKitStore.dataStore
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = Site.safariUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        present(existing: webView, title: title)
        webView.load(URLRequest(url: url))
    }

    static func present(existing webView: WKWebView, title: String) {
        DispatchQueue.main.async {
            let vc = InAppBrowserController(webView: webView, title: title)
            let nav = UINavigationController(rootViewController: vc)
            nav.modalPresentationStyle = .pageSheet
            if let sheet = nav.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.prefersGrabberVisible = true
            }
            topController()?.present(nav, animated: true)
        }
    }

    static func dismiss(containing webView: WKWebView) {
        DispatchQueue.main.async {
            var responder: UIResponder? = webView
            while let current = responder {
                if let vc = current as? UIViewController, vc.presentingViewController != nil {
                    vc.dismiss(animated: true)
                    return
                }
                responder = current.next
            }
        }
    }

    static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

final class InAppBrowserController: UIViewController {
    let embedded: WKWebView
    private let pageTitle: String

    init(webView: WKWebView, title: String) {
        self.embedded = webView
        self.pageTitle = title
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 13 / 255, green: 13 / 255, blue: 13 / 255, alpha: 1)
        title = pageTitle
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Close", style: .done, target: self, action: #selector(close))
        embedded.translatesAutoresizingMaskIntoConstraints = false
        if embedded.superview == nil {
            view.addSubview(embedded)
            NSLayoutConstraint.activate([
                embedded.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                embedded.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                embedded.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                embedded.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
        }
    }

    @objc private func close() {
        dismiss(animated: true)
    }
}

final class SystemAuthBroker: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func start(url: URL, completion: @escaping (Result<URL, Error>) -> Void) {
        session?.cancel()
        let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "https") { callback, error in
            if let callback {
                completion(.success(callback))
            } else {
                completion(.failure(error ?? URLError(.cancelled)))
            }
        }
        session.prefersEphemeralWebBrowserSession = false
        session.presentationContextProvider = self
        self.session = session
        if !session.start() {
            completion(.failure(URLError(.unknown)))
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow)
            ?? scenes.first?.windows.first
            ?? ASPresentationAnchor()
    }
}
