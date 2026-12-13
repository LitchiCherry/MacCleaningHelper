import AppKit
import ApplicationServices
import IOKit.pwr_mgt
import OSLog
import SwiftUI
import OpenDirectory

private let startupLogger = Logger(subsystem: "com.litchicherry.screenclean", category: "startup")

final class CoverWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class PermissionState: ObservableObject {
    @Published var trusted = false
    @Published var failed = false
    @Published var axTrusted = false
    @Published var checking = false
    @Published var completedChecks = 0
    @Published var lastChecked: Date?
    @Published var preventSleep = UserDefaults.standard.bool(forKey: "preventSleepWhileCleaning") {
        didSet { UserDefaults.standard.set(preventSleep, forKey: "preventSleepWhileCleaning") }
    }
}

enum AppArtwork {
    static let image: NSImage = {
        for name in ["PanelIcon", "StatusIcon"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "png"), let image = NSImage(contentsOf: url) { return image }
        }
        return NSImage(named: NSImage.applicationIconName) ?? NSImage()
    }()
}

struct PermissionView: View {
    @ObservedObject var state: PermissionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let settings: () -> Void
    let check: () -> Void
    let restart: () -> Void
    let begin: () -> Void
    let quit: () -> Void
    private let teal = Color(red: 0.0, green: 0.55, blue: 0.52)
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Image(nsImage: AppArtwork.image).resizable().interpolation(.high)
                    .scaledToFit().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Mac 清洁助手").font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    HStack(spacing: 4) {
                        if state.checking {
                            ProgressView().controlSize(.mini).scaleEffect(0.7).frame(width: 12, height: 12)
                        } else {
                            Image(systemName: state.trusted ? "checkmark.circle.fill" : "exclamationmark.circle")
                                .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? 0 : state.completedChecks)
                        }
                        Text(state.checking ? "检测中…" : state.trusted ? "键盘已准备好，安心清洁" : "待授权").lineLimit(1)
                    }.font(.system(size: 10, weight: .medium))
                        .foregroundStyle(state.checking ? Color.secondary : state.trusted ? Color.green : Color.orange)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background((state.trusted ? Color.green : Color.orange).opacity(0.09), in: Capsule())
                        .help(state.lastChecked.map { "最近检测：" + $0.formatted(date: .omitted, time: .standard) } ?? "键盘保护状态")
                }
                Spacer(minLength: 4)
                Button(action: state.trusted ? begin : settings) {
                    Text(state.trusted ? "开始清洁" : "授权")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 90, height: 52)
                        .background(teal, in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).disabled(state.checking)
            }.padding(.bottom, 6)
            HStack(spacing: 8) {
                Toggle("清洁期间停止休眠", isOn: $state.preventSleep)
                    .toggleStyle(.checkbox).font(.system(size: 11))
                Spacer(minLength: 0)
                Text("退出时需输入登录密码")
                    .font(.system(size: 9)).foregroundStyle(.secondary)
            }.padding(.bottom, 7)
            Divider()
            HStack(spacing: 0) {
                utility("重新检测", "arrow.triangle.2.circlepath", check).disabled(state.checking)
                Divider().frame(height: 12)
                utility("重启", "arrow.counterclockwise", restart)
                Divider().frame(height: 12)
                utility("退出", "power", quit)
            }.padding(.top, 6)
        }.padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 6)
            .frame(width: 400).fixedSize(horizontal: true, vertical: true)
            // Let the window paint one adaptive background for the title bar and content.
    }
    private func utility(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 11))
                .frame(maxWidth: .infinity).frame(height: 24).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(.secondary)
    }
}

final class CleaningState: ObservableObject {
    @Published var authenticating = false
    @Published var error: String?
    @Published var filterUnavailable = false
    @Published var authenticationHost: String?
    @Published var passwordEntryReady = false
    @Published var verifyingPassword = false
}

struct PasswordEntryView: View {
    @ObservedObject var state: CleaningState
    @State private var password = ""
    @FocusState private var passwordFocused: Bool
    let ready: () -> Void
    let submit: (String) -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.shield").font(.system(size: 26)).foregroundStyle(.mint)
            Text("输入登录密码").font(.system(size: 20, weight: .semibold))
            Text("验证后退出清洁模式 · " + NSUserName())
                .font(.system(size: 12)).foregroundStyle(.secondary)
            SecureField("Mac 登录密码", text: $password)
                .textFieldStyle(.roundedBorder).controlSize(.large)
                .focused($passwordFocused).onSubmit(confirm)
                .disabled(!state.passwordEntryReady || state.verifyingPassword)
                .accessibilityLabel("Mac 登录密码")
            if state.verifyingPassword {
                HStack(spacing: 7) { ProgressView().controlSize(.small); Text("正在验证…").font(.system(size: 12)) }
            } else if let error = state.error {
                Text(error).font(.system(size: 12)).foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            } else {
                Text("输入内容以圆点显示，密码不会保存。")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Button("继续清洁", action: cancel).keyboardShortcut(.cancelAction)
                Button("验证并退出", action: confirm).keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(password.isEmpty || !state.passwordEntryReady || state.verifyingPassword)
            }.controlSize(.large)
        }.padding(26).frame(width: 320)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.12)))
            .preferredColorScheme(.dark)
            .onAppear { ready() }
            .onChange(of: state.passwordEntryReady) { _, value in
                if value { passwordFocused = true }
            }
            .onChange(of: state.verifyingPassword) { _, value in
                if !value && state.passwordEntryReady { passwordFocused = true }
            }
            .onDisappear { password = ""; passwordFocused = false }
    }
    private func confirm() {
        guard state.passwordEntryReady, !state.verifyingPassword, !password.isEmpty else { return }
        let value = password
        password = ""
        submit(value)
    }
}

struct CleaningView: View {
    @ObservedObject var state: CleaningState
    let protected: Bool
    let screenID: String
    let exit: () -> Void
    let passwordReady: () -> Void
    let submitPassword: (String) -> Void
    let cancelPassword: () -> Void
    var body: some View {
        ZStack {
            Color.black
            if state.authenticating && state.authenticationHost == screenID {
                PasswordEntryView(state: state, ready: passwordReady, submit: submitPassword, cancel: cancelPassword)
            } else {
                VStack(spacing: 0) {
                    Image(nsImage: AppArtwork.image)
                        .resizable().frame(width: 48, height: 48).opacity(0.7).padding(.bottom, 18)
                    Text("安心清洁").font(.system(size: 23, weight: .medium)).foregroundStyle(.white.opacity(0.8))
                    Text(state.authenticating ? "请在另一块屏幕的密码窗口中验证" : state.filterUnavailable ? "键盘保护中断 · 退出仍需密码" : protected ? "键盘已锁定 · 自动休眠已阻止" : "键盘已锁定")
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.4)).padding(.top, 8)
                    Button(action: exit) {
                        Text(protected ? "输入密码并退出" : "退出清洁模式").font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85)).padding(.horizontal, 25).padding(.vertical, 12)
                            .background(.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.14)))
                    }.buttonStyle(.plain).disabled(state.authenticating).padding(.top, 26)
                    if let error = state.error, !state.authenticating {
                        Text(error).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55)).padding(.top, 12)
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private var covers: [NSWindow] = []
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private let sleepInhibitor = SleepInhibitor()
    private let cleaningState = CleaningState()
    private var protectedSession = false
    private var pendingAfterExit: (() -> Void)?
    private var authenticationID: UUID?
    private var cleaning = false
    private var starting = false
    private var welcome: NSWindow?
    private let permissionState = PermissionState()
    private var permissionTimer: Timer?
    private var didRequestPermission = false
    private var tapFailed = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        startupLogger.notice("Application finished launching")
        NSApp.setActivationPolicy(.accessory)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "ScreenCleanStatus-v2"
        item.behavior = []
        item.isVisible = true
        let statusImage = Bundle.main.url(forResource: "MenuIcon", withExtension: "pdf").flatMap { NSImage(contentsOf: $0) }
        statusImage?.size = NSSize(width: 19, height: 19)
        statusImage?.isTemplate = true
        item.button?.image = statusImage
        item.button?.title = ""
        item.button?.imagePosition = .imageLeading
        item.button?.font = .systemFont(ofSize: 12)
        item.button?.setAccessibilityLabel("Mac 清洁助手：打开控制面板")
        item.button?.toolTip = "Mac 清洁助手 · 打开控制面板"
        item.button?.target = self
        item.button?.action = #selector(statusClick)
        item.button?.sendAction(on: [.leftMouseUp])
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(handleProtectionInterruption), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(handleProtectionInterruption), name: NSWorkspace.willSleepNotification, object: nil)
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.pollPermission()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if welcome?.isVisible == true { refreshPermission() }
    }

    private var lastAXStatus: Bool?

    private func pollPermission() {
        if cleaning {
            if cleaningState.authenticating { return }
            if let tap, CGEvent.tapIsEnabled(tap: tap), KeyboardAccess.currentProcessHasFilter(pid: getpid()) { return }
            handleProtectionInterruption()
            permissionState.trusted = false
            return
        }
        guard welcome?.isVisible == true, !permissionState.checking else { return }
        let ax = AXIsProcessTrusted()
        if lastAXStatus != ax { refreshPermission() }
    }

    @objc private func refreshPermission() {
        let ax = AXIsProcessTrusted()
        lastAXStatus = ax
        permissionState.axTrusted = ax
        let available = cleaning
            ? (tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false)
            : KeyboardAccess.probe(pid: getpid())
        permissionState.trusted = available
        permissionState.failed = !available
    }

    @objc private func recheckPermission() {
        guard !permissionState.checking else { return }
        permissionState.checking = true
        // Yield a frame so the progress indicator is visible before querying Core Graphics.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            self.refreshPermission()
            self.permissionState.lastChecked = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self else { return }
                self.permissionState.checking = false
                self.permissionState.completedChecks += 1
            }
        }
    }

    @objc private func openPermissionSettings() {
        if !AXIsProcessTrusted() && !didRequestPermission {
            didRequestPermission = true
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        // macOS owns the permission dialog and its Open System Settings action.
        // Do not simultaneously navigate to Settings or create another permission probe.
    }

    @objc private func restartApp() {
        requestExit { [weak self] in self?.performRestart() }
    }

    private func performRestart() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error {
                    let alert = NSAlert()
                    alert.messageText = "重新启动失败"
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                } else { NSApp.terminate(nil) }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        item.isVisible = true
        return false
    }

    private func showPermissionHelp() {
        if let welcome {
            refreshPermission()
            sizePanelToContent(welcome)
            positionPanelBelowStatusItem(welcome)
            NSApp.activate(ignoringOtherApps: true)
            welcome.makeKeyAndOrderFront(nil)
            return
        }
        let view = PermissionView(state: permissionState,
                                  settings: { [weak self] in self?.openPermissionSettings() },
                                  check: { [weak self] in self?.recheckPermission() },
                                  restart: { [weak self] in self?.restartApp() },
                                  begin: { [weak self] in self?.start() },
                                  quit: { [weak self] in self?.quitApp() })
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable]
        window.title = "Mac 清洁助手"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .windowBackgroundColor
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        refreshPermission()
        window.isRestorable = false
        sizePanelToContent(window)
        welcome = window
        positionPanelBelowStatusItem(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        startupLogger.notice("Status item and welcome window ready")
    }

    private func positionPanelBelowStatusItem(_ window: NSWindow) {
        guard let button = item.button, let statusWindow = button.window else { return }
        let anchor = statusWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? statusWindow.screen
        guard let screen else { return }
        let visible = screen.visibleFrame
        let size = window.frame.size
        // AppKit screen coordinates increase upwards. Align the panel's top-right
        // with the status button's bottom-right, keeping it inside that display.
        let x = min(max(anchor.maxX - size.width, visible.minX), max(visible.minX, visible.maxX - size.width))
        let top = min(anchor.minY - 4, visible.maxY)
        let y = max(visible.minY, top - size.height)
        window.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func sizePanelToContent(_ window: NSWindow) {
        guard let view = window.contentViewController?.view else { return }
        view.layoutSubtreeIfNeeded()
        let size = NSSize(width: 400, height: ceil(view.fittingSize.height))
        window.contentMinSize = NSSize(width: 400, height: 0)
        window.contentMaxSize = NSSize(width: 400, height: CGFloat.greatestFiniteMagnitude)
        window.setContentSize(size)
        window.contentMinSize = size
        window.contentMaxSize = size
    }

    @objc private func statusClick() {
        guard !cleaning else { return }
        if !AXIsProcessTrusted() && !didRequestPermission {
            NSApp.activate(ignoringOtherApps: true)
            openPermissionSettings()
            return
        }
        showPermissionHelp()
    }

    private func start() {
        guard !cleaning && !starting else { return }
        starting = true
        defer { starting = false }
        let wantsProtection = permissionState.preventSleep
        if wantsProtection && !PasswordVerifier.currentUserCanBeResolved() {
            showFailure("无法启用密码退出", "无法读取当前账户的验证记录，未进入清洁模式。")
            return
        }
        tapFailed = false
        let mask = KeyboardAccess.mask
        guard let newTap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                            options: .defaultTap, eventsOfInterest: mask,
                                            callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let owner = Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                // Restore normal operation instead of leaving an ineffective cover.
                DispatchQueue.main.async { owner.handleProtectionInterruption() }
                return Unmanaged.passUnretained(event)
            }
            return owner.cleaning ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            tapFailed = true
            showPermissionHelp()
            refreshPermission()
            return
        }
        tap = newTap
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        guard let source else { CFMachPortInvalidate(newTap); tap = nil; return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
        guard CGEvent.tapIsEnabled(tap: newTap), KeyboardAccess.currentProcessHasFilter(pid: getpid()) else {
            stop()
            tapFailed = true
            showPermissionHelp()
            refreshPermission()
            return
        }
        if wantsProtection && !sleepInhibitor.acquire() {
            stop()
            showFailure("未能阻止自动休眠", "系统未接受防休眠请求，请重试。")
            return
        }
        protectedSession = wantsProtection
        cleaningState.error = nil
        cleaningState.filterUnavailable = false
        cleaning = true
        welcome?.orderOut(nil)
        showCovers()
    }

    private func showCovers() {
        covers.forEach { $0.orderOut(nil) }
        covers.removeAll()
        for (index, screen) in NSScreen.screens.enumerated() {
            let window = CoverWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: true)
            window.backgroundColor = .black
            window.isOpaque = true
            window.hasShadow = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.isReleasedWhenClosed = false
            let screenID = "cleaning-screen-" + String(index)
            window.identifier = NSUserInterfaceItemIdentifier(screenID)
            window.contentView = NSHostingView(rootView: CleaningView(
                state: cleaningState, protected: protectedSession, screenID: screenID,
                exit: { [weak self] in self?.requestExit() },
                passwordReady: { [weak self] in self?.passwordEntryDidAppear(screenID: screenID) },
                submitPassword: { [weak self] value in self?.submitPassword(value) },
                cancelPassword: { [weak self] in self?.restoreAfterPasswordFailure("已取消验证，继续清洁。") }))
            covers.append(window)
            window.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
        covers.first?.makeKeyAndOrderFront(nil)
    }

    @objc private func screensChanged() {
        if cleaning {
            if cleaningState.authenticating { restoreAfterPasswordFailure("显示器发生变化，请重新验证。") }
            showCovers()
        }
    }

    private func showFailure(_ title: String, _ detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.runModal()
    }

    @objc private func handleProtectionInterruption() {
        guard cleaning else { return }
        if !protectedSession { stop(); return }
        if cleaningState.authenticating { return }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
            if CGEvent.tapIsEnabled(tap: tap), KeyboardAccess.currentProcessHasFilter(pid: getpid()) {
                cleaningState.filterUnavailable = false
                return
            }
        }
        cleaningState.filterUnavailable = true
        cleaningState.error = "键盘保护已中断。请点击退出并输入登录密码。"
        // Keep the cover and sleep assertion; never turn a failure into an unauthenticated exit.
    }

    private func requestExit(afterExit: (() -> Void)? = nil) {
        guard cleaning else { afterExit?(); return }
        guard protectedSession else { stop(); afterExit?(); return }
        guard !cleaningState.authenticating else { return }
        let host = covers.first(where: { $0.isKeyWindow }) ?? covers.first
        guard let host, let screenID = host.identifier?.rawValue else {
            cleaningState.error = "无法显示密码输入区域，请重试。"
            return
        }
        authenticationID = UUID()
        pendingAfterExit = afterExit
        cleaningState.error = nil
        cleaningState.passwordEntryReady = false
        cleaningState.verifyingPassword = false
        cleaningState.authenticationHost = screenID
        cleaningState.authenticating = true
        host.makeKeyAndOrderFront(nil)
        // Keep keyboard filtering until the password view has appeared in the SAME cover window.
    }

    private func passwordEntryDidAppear(screenID: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.cleaning, self.cleaningState.authenticating,
                  self.cleaningState.authenticationHost == screenID,
                  let host = self.covers.first(where: { $0.identifier?.rawValue == screenID }),
                  host.isVisible else { return }
            NSApp.activate(ignoringOtherApps: true)
            host.makeKeyAndOrderFront(nil)
            host.displayIfNeeded()
            guard host.isKeyWindow else {
                self.cleaningState.error = "密码输入区域未获得焦点，请点击继续清洁后重试。"
                return
            }
            if let tap = self.tap { CGEvent.tapEnable(tap: tap, enable: false) }
            self.cleaningState.passwordEntryReady = true
        }
    }

    private func submitPassword(_ password: String) {
        guard cleaning, protectedSession, cleaningState.authenticating,
              cleaningState.passwordEntryReady, !cleaningState.verifyingPassword,
              let id = authenticationID, !password.isEmpty else { return }
        cleaningState.verifyingPassword = true
        cleaningState.error = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let verified = PasswordVerifier.verify(password)
            DispatchQueue.main.async {
                guard let self, self.authenticationID == id, self.cleaning else { return }
                if verified {
                    let afterExit = self.pendingAfterExit
                    if self.stop(passwordVerified: true) { afterExit?() }
                } else {
                    // Keep the visible form open for retry. The field has already been cleared.
                    self.cleaningState.verifyingPassword = false
                    self.cleaningState.error = "密码错误或暂时无法验证，请重试。"
                }
            }
        }
    }

    private func restoreAfterPasswordFailure(_ message: String) {
        pendingAfterExit = nil
        authenticationID = nil
        cleaningState.authenticating = false
        cleaningState.passwordEntryReady = false
        cleaningState.verifyingPassword = false
        cleaningState.authenticationHost = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        cleaningState.filterUnavailable = !(tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false)
            || !KeyboardAccess.currentProcessHasFilter(pid: getpid())
        covers.first(where: { $0.isKeyWindow })?.makeKeyAndOrderFront(nil)
        cleaningState.error = message
    }

    @discardableResult
    private func stop(passwordVerified: Bool = false, terminating: Bool = false) -> Bool {
        guard terminating || ExitPolicy.permitsExit(cleaning: cleaning, protected: protectedSession, passwordVerified: passwordVerified) else {
            handleProtectionInterruption()
            return false
        }
        cleaning = false
        authenticationID = nil
        pendingAfterExit = nil
        cleaningState.authenticating = false
        cleaningState.passwordEntryReady = false
        cleaningState.verifyingPassword = false
        cleaningState.authenticationHost = nil
        protectedSession = false
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
        tap = nil
        covers.forEach { $0.orderOut(nil) }
        covers.removeAll()
        sleepInhibitor.end()
        return true
    }

    @objc private func quitApp() { requestExit { NSApp.terminate(nil) } }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if cleaning && protectedSession {
            requestExit { NSApp.terminate(nil) }
            return .terminateCancel
        }
        return .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) { permissionTimer?.invalidate(); stop(terminating: true) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
withExtendedLifetime(delegate) {
    startupLogger.notice("Entering application run loop")
    app.run()
}
