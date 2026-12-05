import SwiftUI

enum AppTab: Hashable {
    case chat, newChat, history, settings
}

struct RootView: View {
    @StateObject private var browser = BrowserModel()
    @State private var tab: AppTab = .chat
    @State private var showLaunch = true
    @State private var showSettings = false
    @State private var showClearConfirm = false

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                navBar
                thinProgress
                content
                if !browser.keyboardVisible {
                    tabBar
                }
            }

            if showLaunch {
                LaunchView()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
                withAnimation(.easeOut(duration: 0.35)) { showLaunch = false }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(
                browser: browser,
                onLogin: { openAndClose(Site.login) },
                onSignUp: { openAndClose(Site.register) },
                onAccount: { openAndClose(Site.settings) },
                onClear: { showClearConfirm = true }
            )
            .presentationDetents([.medium, .large])
            .preferredColorScheme(.dark)
        }
        .confirmationDialog("Clear saved logins and site data?", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("Clear all site data", role: .destructive) {
                browser.clearSiteData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This signs you out of NoMask on this phone and deletes cookies and cached files. Your chats on the site may be lost if they were only saved in this browser.")
        }
        .onChange(of: browser.shareItem) { item in
            guard let item else { return }
            presentShare(item)
            browser.shareItem = nil
        }
        .statusBarHidden(false)
    }

    private var navBar: some View {
        HStack(spacing: 10) {
            Button {
                haptic()
                browser.goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(browser.canGoBack ? Palette.ink : Palette.muted.opacity(0.45))
                    .frame(width: 36, height: 36)
            }
            .disabled(!browser.canGoBack)
            .accessibilityLabel("Back")

            VStack(spacing: 1) {
                Text("NoMask AI")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Palette.ink)
                Text("Chat")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.muted)
            }
            .frame(maxWidth: .infinity)

            Button {
                haptic()
                browser.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Reload")

            Menu {
                Button("Choose model") { browser.runScript(BrowserModel.Script.openModels) }
                Button("Open in a window") { browser.openCurrentInAppBrowser() }
                Button("Share") { browser.shareCurrentPage() }
                Button("Forward") { browser.goForward() }
                    .disabled(!browser.canGoForward)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Menu")
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
        .padding(.top, 4)
        .background(Palette.bar.ignoresSafeArea(edges: .top))
    }

    private var thinProgress: some View {
        Rectangle()
            .fill(browser.isLoading ? Palette.lime : Color.clear)
            .frame(height: 2)
            .frame(maxWidth: browser.isLoading ? .infinity : 0, alignment: .leading)
            .opacity(browser.isLoading ? 0.95 : 0)
            .animation(.easeInOut(duration: 0.25), value: browser.isLoading)
    }

    private var content: some View {
        ZStack {
            WebView(model: browser)
                .background(Palette.background)

            if browser.isLoading && !browser.hasRenderedPage {
                Palette.background.opacity(0.92)
                VStack(spacing: 14) {
                    ProgressView()
                        .tint(Palette.lime)
                        .scaleEffect(1.25)
                    Text("Loading chat…")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Palette.muted)
                }
            }

            if let error = browser.errorMessage {
                ErrorScreen(message: error, isOffline: browser.isOffline) {
                    haptic()
                    browser.retry()
                }
            }

            if browser.googleBlocked {
                GoogleBlockedCard(
                    onEmail: {
                        haptic()
                        browser.useEmailLogin()
                    },
                    onRetry: {
                        haptic()
                        browser.retryGoogleLogin()
                    },
                    onSystem: {
                        haptic()
                        browser.startSystemGoogleSignIn()
                    }
                )
            }

            if !browser.keyboardVisible {
                floatingControls
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var floatingControls: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                HStack(spacing: 0) {
                    Button {
                        haptic()
                        browser.goBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(browser.canGoBack ? Palette.ink : Palette.muted.opacity(0.4))
                            .frame(width: 42, height: 42)
                    }
                    .disabled(!browser.canGoBack)

                    Rectangle()
                        .fill(Palette.ink.opacity(0.15))
                        .frame(width: 1, height: 22)

                    Button {
                        haptic()
                        browser.reload()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Palette.ink)
                            .frame(width: 42, height: 42)
                    }
                }
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Palette.ink.opacity(0.12), lineWidth: 1))
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                .padding(.trailing, 14)
                .padding(.bottom, 10)
            }
        }
        .allowsHitTesting(true)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            tabButton(.chat, "message.fill", "Chat")
            tabButton(.newChat, "plus.circle.fill", "New Chat")
            tabButton(.history, "clock.fill", "History")
            tabButton(.settings, "gearshape.fill", "Settings")
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(Palette.bar.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.ink.opacity(0.08)).frame(height: 0.5)
        }
    }

    private func tabButton(_ value: AppTab, _ icon: String, _ title: String) -> some View {
        Button {
            haptic()
            select(value)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(tab == value ? Palette.lime : Palette.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func select(_ value: AppTab) {
        if value == .settings {
            showSettings = true
            return
        }
        tab = value
        switch value {
        case .chat:
            browser.openChat()
        case .newChat:
            browser.newChat()
            tab = .chat
        case .history:
            browser.openHistory()
        case .settings:
            break
        }
    }

    private func openAndClose(_ url: URL) {
        showSettings = false
        tab = .chat
        browser.load(url)
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func presentShare(_ item: URL) {
        let av = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        guard let root = Self.topController() else { return }
        if let pop = av.popoverPresentationController {
            pop.sourceView = root.view
            pop.sourceRect = CGRect(x: root.view.bounds.midX, y: root.view.bounds.maxY - 80, width: 1, height: 1)
        }
        root.present(av, animated: true)
    }

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

struct LaunchView: View {
    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            VStack(spacing: 18) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Palette.surface)
                        .frame(width: 112, height: 112)
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .stroke(Palette.lime.opacity(0.35), lineWidth: 1)
                        )
                    Text("NM")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.lime)
                }
                Text("NoMask AI")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Palette.ink)
            }
        }
    }
}

struct ErrorScreen: View {
    let message: String
    let isOffline: Bool
    let retry: () -> Void

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: isOffline ? "wifi.slash" : "exclamationmark.triangle.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(Palette.lime)
                Text(isOffline ? "You're offline" : "Couldn't load NoMask")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Palette.ink)
                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Button(action: retry) {
                    Text("Retry")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Palette.lime, in: Capsule())
                }
                .padding(.top, 6)
            }
        }
    }
}

struct GoogleBlockedCard: View {
    var onEmail: () -> Void
    var onRetry: () -> Void
    var onSystem: () -> Void

    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                Text("Google would not finish sign-in")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Palette.ink)
                Text("Google sometimes blocks sign-in inside an app. Your login never left NoMask AI. Use email on this screen instead, or try Google again.")
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onEmail) {
                    Text("Use email login")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Palette.lime, in: Capsule())
                }
                Button("Try Google again", action: onRetry)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity)
                Button("Try the system sign-in window", action: onSystem)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(18)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Palette.ink.opacity(0.12), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .background(Color.black.opacity(0.45).ignoresSafeArea())
    }
}

struct SettingsSheet: View {
    @ObservedObject var browser: BrowserModel
    var onLogin: () -> Void
    var onSignUp: () -> Void
    var onAccount: () -> Void
    var onClear: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Log in", action: onLogin)
                    Button("Create account", action: onSignUp)
                    Button("Account settings", action: onAccount)
                } header: {
                    Text("Account")
                } footer: {
                    Text("Google and email sign-in stay inside the app. Your login is saved on this phone so it is still there after you close the app. Guest chat is limited to 15 messages a day on the free plan.")
                }

                Section("This app") {
                    Button("Open current page in a window") {
                        dismiss()
                        browser.openCurrentInAppBrowser()
                    }
                    Button("Share page") {
                        dismiss()
                        browser.shareCurrentPage()
                    }
                    Button("Reload") {
                        dismiss()
                        browser.reload()
                    }
                    Button("Clear saved logins and site data", role: .destructive, action: onClear)
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0.1")
                    Text("Unofficial iOS app for nomask.ai. It is not made by NoMask. The official API is prepaid, so this app opens the free website in a native-feeling shell and does not use private endpoints.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
