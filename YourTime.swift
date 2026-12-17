import SwiftUI
import AppKit
import Combine

// MARK: - App

@main
struct YourTimeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = Model()

    var body: some Scene {
        Window("YourTime", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 480, minHeight: 300)
        }
        .windowStyle(.hiddenTitleBar)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

/// Grabs the hosting NSWindow once it exists and puts it into fullscreen.
struct FullscreenOnLaunch: NSViewRepresentable {
    final class Probe: NSView {
        private var done = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, !done else { return }
            done = true
            window.backgroundColor = .black
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                if !window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
            }
        }
    }
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Model

enum Mode: String, CaseIterable, Identifiable {
    case clock = "Clock", pomodoro = "Pomodoro", timer = "Timer", stopwatch = "Stopwatch"
    var id: String { rawValue }
}

enum Phase {
    case focus, shortBreak, longBreak
    var label: String {
        switch self {
        case .focus: "Focus"
        case .shortBreak: "Break"
        case .longBreak: "Long break"
        }
    }
    var duration: TimeInterval {
        switch self {
        case .focus: 25 * 60
        case .shortBreak: 5 * 60
        case .longBreak: 15 * 60
        }
    }
}

final class Model: ObservableObject {
    @Published var mode: Mode = .clock
    @Published var now = Date()
    @Published var alert = false
    @Published var lastMouseMove = Date()

    // Stopwatch
    @Published var swElapsed: TimeInterval = 0
    @Published var swRunning = false

    // Timer
    @Published var timerSet: TimeInterval = 5 * 60
    @Published var timerLeft: TimeInterval = 5 * 60
    @Published var timerRunning = false

    // Pomodoro
    @Published var phase: Phase = .focus
    @Published var pomoLeft: TimeInterval = Phase.focus.duration
    @Published var pomoRunning = false
    @Published var focusDone = 0

    private var lastTick: Date?
    private var keyMonitor: Any?
    private var awake: NSObjectProtocol?

    init() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self else { return e }
            return self.handleKey(e) ? nil : e
        }
    }

    var running: Bool {
        switch mode {
        case .clock: false
        case .pomodoro: pomoRunning
        case .timer: timerRunning
        case .stopwatch: swRunning
        }
    }

    var anyRunning: Bool { swRunning || timerRunning || pomoRunning }

    /// 0...1 for countdown modes, nil otherwise.
    var progress: Double? {
        switch mode {
        case .timer: timerSet > 0 ? 1 - timerLeft / timerSet : 0
        case .pomodoro: 1 - pomoLeft / phase.duration
        default: nil
        }
    }

    // Called every ~50ms. All modes keep running in the background.
    func tick(_ date: Date) {
        let dt = lastTick.map { date.timeIntervalSince($0) } ?? 0
        lastTick = date
        now = date

        if swRunning { swElapsed += dt }

        if timerRunning {
            timerLeft -= dt
            if timerLeft <= 0 {
                timerLeft = 0
                timerRunning = false
                ring()
            }
        }

        if pomoRunning {
            pomoLeft -= dt
            if pomoLeft <= 0 {
                pomoRunning = false
                if phase == .focus {
                    focusDone += 1
                    phase = focusDone % 4 == 0 ? .longBreak : .shortBreak
                } else {
                    phase = .focus
                }
                pomoLeft = phase.duration
                ring()
            }
        }

        updateAwake()
    }

    // MARK: Actions

    func toggle() {
        alert = false
        switch mode {
        case .clock: break
        case .stopwatch: swRunning.toggle()
        case .timer:
            if timerLeft <= 0 { timerLeft = timerSet }
            timerRunning.toggle()
        case .pomodoro: pomoRunning.toggle()
        }
    }

    func reset() {
        alert = false
        switch mode {
        case .clock: break
        case .stopwatch: swRunning = false; swElapsed = 0
        case .timer: timerRunning = false; timerLeft = timerSet
        case .pomodoro:
            pomoRunning = false
            pomoLeft = phase.duration
        }
    }

    /// Pomodoro: jump to next phase.
    func skip() {
        guard mode == .pomodoro else { return }
        alert = false
        pomoRunning = false
        if phase == .focus {
            focusDone += 1
            phase = focusDone % 4 == 0 ? .longBreak : .shortBreak
        } else {
            phase = .focus
        }
        pomoLeft = phase.duration
    }

    func setTimer(minutes: Int) {
        alert = false
        timerRunning = false
        timerSet = TimeInterval(max(1, min(minutes, 999)) * 60)
        timerLeft = timerSet
    }

    func adjustTimer(by minutes: Int) {
        guard mode == .timer, !timerRunning else { return }
        setTimer(minutes: Int(timerSet / 60) + minutes)
    }

    func select(_ m: Mode) {
        alert = false
        mode = m
    }

    private func ring() {
        alert = true
        NSApp.requestUserAttention(.informationalRequest)
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 1.2) {
                NSSound(named: "Glass")?.play()
            }
        }
    }

    private func updateAwake() {
        if anyRunning, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(
                options: [.idleDisplaySleepDisabled, .userInitiated],
                reason: "Timer running")
        } else if !anyRunning, let a = awake {
            ProcessInfo.processInfo.endActivity(a)
            awake = nil
        }
    }

    // MARK: Keys

    private func handleKey(_ e: NSEvent) -> Bool {
        if e.modifierFlags.contains(.command) { return false }
        let shift = e.modifierFlags.contains(.shift)
        switch e.keyCode {
        case 49: toggle(); return true                       // space
        case 126: adjustTimer(by: shift ? 5 : 1); return true // up
        case 125: adjustTimer(by: shift ? -5 : -1); return true // down
        case 53: alert = false; return true                  // esc
        default: break
        }
        switch e.charactersIgnoringModifiers?.lowercased() {
        case "1": select(.clock)
        case "2": select(.pomodoro)
        case "3": select(.timer)
        case "4": select(.stopwatch)
        case "r": reset()
        case "s": skip()
        case "f": NSApp.keyWindow?.toggleFullScreen(nil)
        default: return false
        }
        return true
    }
}

// MARK: - Formatting

func format(_ t: TimeInterval, centis: Bool = false) -> String {
    let t = max(0, t)
    let s = centis ? Int(t) : Int(t.rounded(.up))
    let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    var out = h > 0
        ? String(format: "%d:%02d:%02d", h, m, sec)
        : String(format: "%02d:%02d", m, sec)
    if centis { out += String(format: ".%02d", Int((t - t.rounded(.down)) * 100)) }
    return out
}

// MARK: - Views

struct ContentView: View {
    @EnvironmentObject var model: Model
    private let ticker = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private var idle: Bool {
        model.running && model.now.timeIntervalSince(model.lastMouseMove) > 2.5
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            FullscreenOnLaunch().frame(width: 0, height: 0)

            VStack(spacing: 0) {
                ModeBar()
                    .padding(.top, 28)
                    .opacity(idle ? 0 : 1)

                Spacer(minLength: 0)
                BigTime()
                Spacer(minLength: 0)

                Controls()
                    .padding(.bottom, 40)
                    .opacity(idle ? 0 : 1)
            }
            .animation(.easeInOut(duration: 0.4), value: idle)

            if let p = model.progress {
                VStack {
                    Spacer()
                    GeometryReader { g in
                        Rectangle()
                            .fill(.white.opacity(0.35))
                            .frame(width: g.size.width * max(0, min(1, p)), height: 2)
                    }
                    .frame(height: 2)
                }
                .ignoresSafeArea()
            }
        }
        .foregroundStyle(.white)
        .onReceive(ticker) { model.tick($0) }
        .onContinuousHover { _ in model.lastMouseMove = Date() }
        .onTapGesture(count: 2) { NSApp.keyWindow?.toggleFullScreen(nil) }
        .onChange(of: idle) { _, isIdle in
            if isIdle { NSCursor.setHiddenUntilMouseMoves(true) }
        }
    }
}

struct ModeBar: View {
    @EnvironmentObject var model: Model

    var body: some View {
        HStack(spacing: 28) {
            ForEach(Mode.allCases) { m in
                Button(m.rawValue) { model.select(m) }
                    .buttonStyle(.plain)
                    .font(.system(size: 14, weight: .medium))
                    .opacity(model.mode == m ? 1 : 0.35)
            }
        }
    }
}

struct BigTime: View {
    @EnvironmentObject var model: Model

    private var text: String {
        switch model.mode {
        case .clock: model.now.formatted(date: .omitted, time: .shortened)
        case .pomodoro: format(model.pomoLeft)
        case .timer: format(model.timerLeft)
        case .stopwatch: format(model.swElapsed, centis: true)
        }
    }

    private var caption: String {
        switch model.mode {
        case .clock: model.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
        case .pomodoro: "\(model.phase.label)  ·  \(model.focusDone) done"
        case .timer: model.timerRunning || model.timerLeft != model.timerSet ? "" : "↑ ↓ to adjust"
        case .stopwatch: ""
        }
    }

    private var blinkOff: Bool {
        model.alert && Int(model.now.timeIntervalSince1970 * 2) % 2 == 0
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(text)
                .font(.system(size: 400, weight: .thin))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.05)
                .padding(.horizontal, 60)
                .opacity(blinkOff ? 0.2 : 1)

            Text(caption.isEmpty ? " " : caption)
                .font(.system(size: 16, weight: .regular))
                .opacity(0.4)
        }
    }
}

struct Controls: View {
    @EnvironmentObject var model: Model

    var body: some View {
        VStack(spacing: 22) {
            if model.mode == .timer && !model.timerRunning {
                HStack(spacing: 18) {
                    ForEach([1, 5, 10, 15, 25, 45, 60], id: \.self) { m in
                        Button("\(m)m") { model.setTimer(minutes: m) }
                            .buttonStyle(.plain)
                            .font(.system(size: 13))
                            .opacity(Int(model.timerSet / 60) == m ? 0.9 : 0.35)
                    }
                }
            }

            if model.mode != .clock {
                HStack(spacing: 36) {
                    Pill(model.running ? "Pause" : "Start") { model.toggle() }
                    Pill("Reset") { model.reset() }
                    if model.mode == .pomodoro {
                        Pill("Skip") { model.skip() }
                    }
                }
            }
        }
        .frame(height: 80, alignment: .bottom)
    }
}

struct Pill: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 88, height: 34)
                .background(Capsule().stroke(.white.opacity(hover ? 0.6 : 0.25), lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
