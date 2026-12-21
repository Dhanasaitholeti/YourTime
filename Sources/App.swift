import SwiftUI
import AppKit
import Combine

/// Launch flags used for repeatable screenshots and the click-latency test.
enum Launch {
    static let args = CommandLine.arguments
    static func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static let shot = value("--shot")
    static let out = value("--out")
    static let latencyOut = value("--latency-test")
    static let oldGesture = args.contains("--old-gesture")
    static let cpuOut = value("--cpu")
    static let selfTestOut = value("--selftest")
    /// Run the latency test (or a shot) in real full screen.
    static let fullscreen = args.contains("--fullscreen")
    static let typeOut = value("--type-test")
    static var isAutomated: Bool { shot != nil || latencyOut != nil || selfTestOut != nil || typeOut != nil }
}

@main
struct YourTimeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var prefs = Model.shared.prefs
    private let model = Model.shared

    var body: some Scene {
        Window("YourTime", id: "main") {
            MainView()
                .environmentObject(model)
                .environmentObject(prefs)
                .environmentObject(model.tasks)
                .frame(minWidth: 720, minHeight: 480)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 760)
        .commands { AppCommands(model: model) }

        Settings {
            SettingsPanel()
                .environmentObject(model)
                .environmentObject(prefs)
                .preferredColorScheme(.dark)
        }

        MenuBarExtra(isInserted: Binding(get: { prefs.menuBarTime },
                                         set: { v in if prefs.menuBarTime != v { prefs.menuBarTime = v } })) {
            MenuContent().environmentObject(model)
        } label: {
            MenuLabel().environmentObject(model)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
    func applicationDidFinishLaunching(_ n: Notification) {
        if !Launch.isAutomated && Model.shared.prefs.notifications { Notifier.requestAuth() }
        guard Launch.isAutomated else { return }
        // Automation: make sure the window gets set up even if the view probe is late,
        // and never hang around.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if Model.shared.window == nil, let w = NSApp.windows.first(where: { $0.contentView != nil && $0.canBecomeMain }) {
                w.makeKeyAndOrderFront(nil)
                WindowSetup.Probe.configureOnce(w)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { NSApp.terminate(nil) }
    }
}

struct AppCommands: Commands {
    let model: Model
    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Mode") {
            ForEach(Mode.allCases) { m in
                Button(m.title) { model.select(m) }
                    .keyboardShortcut(KeyEquivalent(Character("\(m.rawValue + 1)")), modifiers: .command)
            }
        }
    }
}

struct MenuLabel: View {
    @EnvironmentObject var model: Model
    var body: some View {
        if model.menuTitle.isEmpty {
            Image(systemName: "timer")
        } else {
            Text(model.menuTitle).monospacedDigit()
        }
    }
}

struct MenuContent: View {
    @EnvironmentObject var model: Model
    var body: some View {
        Button("Show YourTime") {
            NSApp.activate(ignoringOtherApps: true)
            model.window?.makeKeyAndOrderFront(nil)
        }
        Divider()
        ForEach(Mode.allCases) { m in
            Button(m.title) {
                NSApp.activate(ignoringOtherApps: true)
                model.window?.makeKeyAndOrderFront(nil)
                model.select(m)
            }
        }
        Divider()
        Button("Quit YourTime") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

// MARK: - Window setup, screenshots, latency test

struct WindowSetup: NSViewRepresentable {
    final class Probe: NSView {
        private var done = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, !done else { return }
            done = true
            Self.configureOnce(window)
        }

        static func configureOnce(_ window: NSWindow) {
            guard Model.shared.window == nil else { return }
            configure(window)
        }

        private static func configure(_ window: NSWindow) {
            let model = Model.shared
            model.window = window
            window.backgroundColor = NSColor(Theme.bg)
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            // An empty unified toolbar makes the title bar 52 pt tall, so the window buttons
            // sit on the same centre line as the mode switcher.
            // In full screen macOS moves the toolbar into its own window over the top of the screen,
            // where it shows as a bar and swallows clicks on the mode switcher. So the toolbar is
            // hidden while in full screen and shown again when windowed.
            let bar = NSToolbar(identifier: "main")
            bar.showsBaselineSeparator = false
            window.toolbar = bar
            window.toolbarStyle = .unified
            window.titleVisibility = .hidden
            window.titlebarSeparatorStyle = .none
            let nc = NotificationCenter.default
            nc.addObserver(forName: NSWindow.didEnterFullScreenNotification, object: window, queue: .main) { _ in
                window.toolbar = nil
                model.isFullscreen = true
            }
            nc.addObserver(forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main) { _ in
                window.toolbar = bar
                window.toolbarStyle = .unified
            }
            nc.addObserver(forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main) { _ in model.isFullscreen = false }
            NSApp.activate(ignoringOtherApps: true)

            if let shot = Launch.shot {
                Shots.apply(shot, window: window)
            } else if let out = Launch.typeOut {
                window.setContentSize(NSSize(width: 1200, height: 760))
                window.center()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { TypeTest.run(window, out: out) }
            } else if let out = Launch.selfTestOut {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { SelfTest.run(out: out) }
            } else if let out = Launch.latencyOut {
                if Launch.fullscreen {
                    window.toggleFullScreen(nil)
                    // Wait for the Space animation, snapshot what full screen looks like, then click.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        Shots.snapshot(window, to: out + ".png")
                        // Any other window lying over the mode switcher would swallow real clicks.
                        // The mode switcher's real frame, in screen coordinates.
                        let mf = model.modeFrames.values.reduce(CGRect.null) { $0.union($1) }
                        let bar = NSRect(x: window.frame.minX + mf.minX, y: window.frame.maxY - mf.maxY, width: mf.width, height: mf.height)
                        let over = NSApp.windows.filter { $0 !== window && $0.isVisible && $0.frame.intersects(bar) }
                            .map { "\(type(of: $0)) \($0.frame) alpha \($0.alphaValue) onActiveSpace \($0.isOnActiveSpace) occluded \(!$0.occlusionState.contains(.visible)) screenTop \($0.screen?.frame.maxY ?? -1) visibleTop \($0.screen?.visibleFrame.maxY ?? -1) safeTop \($0.screen?.safeAreaInsets.top ?? -1)" }
                        try? ("windows over the top bar: " + (over.isEmpty ? "none" : over.joined(separator: "; ")) + "\n")
                            .write(toFile: out + ".windows", atomically: true, encoding: .utf8)
                        LatencyTest.run(window, out: out)
                    }
                } else {
                    window.setContentSize(NSSize(width: 1440, height: 900))
                    window.center()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { LatencyTest.run(window, out: out) }
                }
            } else if model.prefs.openFullscreen {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if !window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
                }
            }
        }
    }
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

enum Shots {
    static func apply(_ id: String, window: NSWindow) {
        let m = Model.shared
        let now = Date()
        var size = NSSize(width: 1440, height: 900)
        switch id {
        case "S02", "S05":
            m.mode = .pomodoro
            m.cycleDone = 2
            m.prefs.todayKey = Prefs.dayKey(); m.prefs.todayCount = 2
            m.pomo = Countdown(25 * 60); m.pomo.paused = 18 * 60 + 42
            if id == "S02" { m.pomo.start(now) } else { m.toggleSettings() }
        case "S03":
            m.mode = .timer
            m.prefs.timerLabel = "Tea"
            m.setTimer(seconds: 240)
        case "S04":
            m.mode = .stopwatch
            m.stopwatch.laps = [12.31, 13.02, 11.87, 14.40, 13.55]
            m.stopwatch.accumulated = 65.15 + 4.2
            m.stopwatch.start(now)
        case "S07":
            size = NSSize(width: 1920, height: 1080)
            m.mode = .clock
            m.prefs.showSeconds = true
            m.prefs.clockFormat = 1
        case "S06":
            size = NSSize(width: 820, height: 520)
            m.mode = .timer
            m.prefs.timerLabel = "Tea"
            m.setTimer(seconds: 240)
            m.timer.paused = 157
            m.timer.start(now)
        case "S08", "S09", "S11":
            m.tasks.edit { b in
                b = TaskBook()
                let w = b.add(title: "Write report", priority: .high, estimateMin: 45, now: now - 30)!
                b.add(title: "Fix login bug", priority: .medium, estimateMin: 60, now: now - 20)
                b.add(title: "Reply to emails", priority: .low, estimateMin: 15, now: now - 10)
                let done = b.add(title: "Plan the week", priority: .medium, estimateMin: 25, now: now - 40)!
                b.setDone(done, true, now: now - 5)
                b.currentID = w
                b.credit(20 * 60)
            }
            if id == "S08" {
                m.mode = .timer
                m.setTimer(seconds: 25 * 60)
                m.showTasks = true
            } else if id == "S11" {
                m.mode = .timer
                m.setTimer(seconds: 25 * 60)
                m.timer.paused = 25 * 60 - 74
                m.timer.start(now)
                m.tasks.edit { $0.taskClock = .timer }
                m.showTasks = true
            } else {
                m.mode = .pomodoro
                m.pomo = Countdown(25 * 60); m.pomo.paused = 18 * 60 + 40
                m.pomo.start(now)
                m.tasks.edit { $0.taskClock = .pomodoro }
            }
        case "S10":
            size = NSSize(width: 820, height: 520)
            m.tasks.edit { b in
                b = TaskBook()
                b.add(title: "Write the quarterly report for the leadership offsite and send it round", priority: .high, estimateMin: 90, now: now)
                b.credit(12 * 60)
            }
            m.mode = .timer
            m.setTimer(seconds: 25 * 60)
            m.showTasks = true
        default:
            m.mode = .clock
        }
        window.setContentSize(size)
        window.center()
        if let cpu = Launch.cpuOut {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { measureCPU(seconds: 10, label: id, out: cpu) }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            var target = window
            if id == "S05", let sw = NSApp.windows.first(where: { $0 !== window && $0.isVisible && $0.styleMask.contains(.titled) }) {
                target = sw
                sw.makeKeyAndOrderFront(nil)
            }
            if let out = Launch.out { snapshot(target, to: out) }
            NSApp.terminate(nil)
        }
    }

    /// Average CPU use of this process over a window of time, as a share of one core.
    static func measureCPU(seconds: Double, label: String, out: String) {
        func cpuTime() -> Double {
            var u = rusage()
            getrusage(RUSAGE_SELF, &u)
            return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
        }
        let c0 = cpuTime(), t0 = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            let pct = (cpuTime() - c0) / Date().timeIntervalSince(t0) * 100
            let line = String(format: "%@ %.1f%% of one core over %.0f s\n", label, pct, seconds)
            if let h = FileHandle(forWritingAtPath: out) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
            else { try? line.write(toFile: out, atomically: true, encoding: .utf8) }
            NSApp.terminate(nil)
        }
    }

    static func snapshot(_ window: NSWindow, to path: String) {
        // Include the title bar for titled utility windows (Settings); the main window hides it anyway.
        guard let v = window.contentView?.superview ?? window.contentView,
              let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else {
            FileHandle.standardError.write("snapshot: no view or rep\n".data(using: .utf8)!); return
        }
        v.cacheDisplay(in: v.bounds, to: rep)
        do {
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        } catch {
            FileHandle.standardError.write("snapshot: \(error)\n".data(using: .utf8)!)
        }
    }
}

/// Clicks each mode button with synthetic mouse events and times how long
/// the app takes to switch mode after the mouse button goes up.
enum LatencyTest {
    static var bag: AnyCancellable?

    static func run(_ window: NSWindow, out: String) {
        let model = Model.shared
        let order: [Mode] = [.pomodoro, .timer, .stopwatch, .clock, .pomodoro, .timer]
        var results: [String] = []
        var t0: CFTimeInterval = 0
        var waiting: Mode?

        bag = model.$mode.sink { m in
            if let w = waiting, m == w {
                results.append(String(format: "%@ %.1f ms", w.title, (CACurrentMediaTime() - t0) * 1000))
                waiting = nil
            }
        }

        func click(_ i: Int) {
            guard i < order.count else {
                var text = (Launch.oldGesture ? "with old double-click gesture\n" : "current build\n") + results.joined(separator: "\n") + "\n"
                guard Launch.fullscreen else {
                    try? text.write(toFile: out, atomically: true, encoding: .utf8)
                    NSApp.terminate(nil)
                    return
                }
                // In full screen, also check that Settings opens on the same Space as the clock.
                model.toggleSettings()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    let sw = NSApp.windows.first { $0 !== window && $0.isVisible && $0.styleMask.contains(.titled) }
                    text += sw.map { "settings window shown, on clock's Space \($0.isOnActiveSpace), key \($0.isKeyWindow)\n" }
                        ?? "settings window not shown\n"
                    sw?.close()
                    // Then leave full screen and check the windowed title row came back.
                    window.makeKeyAndOrderFront(nil)
                    window.toggleFullScreen(nil)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        let lights = window.standardWindowButton(.closeButton).map { b in b.convert(b.bounds, to: nil).midY } ?? -1
                        let barMid = model.modeFrames[.clock].map { window.contentView!.bounds.height - $0.midY } ?? -1
                        text += String(format: "after exit: fullscreen %@, toolbar %@, window button centre y %.1f, mode bar centre y %.1f\n",
                                       String(window.styleMask.contains(.fullScreen)), String(window.toolbar != nil), lights, barMid)
                        Shots.snapshot(window, to: out + ".exit.png")
                        try? text.write(toFile: out, atomically: true, encoding: .utf8)
                        NSApp.terminate(nil)
                    }
                }
                return
            }
            let target = order[i]
            guard let f = model.modeFrames[target], let cv = window.contentView else {
                results.append("\(target.title) no frame"); click(i + 1); return
            }
            let p = cv.isFlipped ? NSPoint(x: f.midX, y: f.midY) : NSPoint(x: f.midX, y: cv.bounds.height - f.midY)
            let wp = cv.convert(p, to: nil)
            func ev(_ type: NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: wp, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil, eventNumber: i, clickCount: 1, pressure: 1)!
            }
            // A real pointer moving to the button wakes auto-hidden controls first.
            model.mouseMoved()
            waiting = target
            if i == 0 {
                let frameView = cv.superview ?? cv
                let hit = frameView.hitTest(frameView.convert(wp, from: nil)).map { String(describing: type(of: $0)) } ?? "nil"
                results.append("debug fullscreen \(window.styleMask.contains(.fullScreen)) toolbar \(window.toolbar != nil) frame \(f) hit \(hit)")
            }
            NSApp.sendEvent(ev(.leftMouseDown))
            t0 = CACurrentMediaTime()
            NSApp.sendEvent(ev(.leftMouseUp))
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                if waiting != nil { results.append("\(target.title) no switch within 1 s (controls hidden \(model.controlsHidden))"); waiting = nil }
                click(i + 1)
            }
        }
        click(0)
    }
}
