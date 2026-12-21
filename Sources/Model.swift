import SwiftUI
import AppKit
import Combine
import UserNotifications

enum Mode: Int, CaseIterable, Identifiable, Codable {
    case clock, pomodoro, timer, stopwatch
    var id: Int { rawValue }
    var title: String { ["Clock", "Pomodoro", "Timer", "Stopwatch"][rawValue] }
    var symbol: String { ["clock", "target", "hourglass", "stopwatch"][rawValue] }
}

enum Phase: String {
    case focus, shortBreak, longBreak
    var title: String {
        switch self {
        case .focus: "Focus"
        case .shortBreak: "Short break"
        case .longBreak: "Long break"
        }
    }
    var color: Color { self == .focus ? Theme.focus : Theme.rest }
}

/// A countdown kept as dates, so nothing has to tick to stay accurate.
struct Countdown {
    var duration: TimeInterval
    var paused: TimeInterval
    var endDate: Date?

    init(_ d: TimeInterval) { duration = d; paused = d; endDate = nil }

    var running: Bool { endDate != nil }
    var isFresh: Bool { !running && paused == duration }

    func remaining(at now: Date) -> TimeInterval {
        endDate.map { max(0, $0.timeIntervalSince(now)) } ?? paused
    }
    func progress(at now: Date) -> Double {
        duration > 0 ? min(1, max(0, 1 - remaining(at: now) / duration)) : 0
    }
    mutating func start(_ now: Date) {
        guard endDate == nil, paused > 0 else { return }
        endDate = now.addingTimeInterval(paused)
    }
    mutating func pause(_ now: Date) { paused = remaining(at: now); endDate = nil }
    mutating func reset(to d: TimeInterval) { self = Countdown(d) }
}

struct Stopwatch {
    var accumulated: TimeInterval = 0
    var startDate: Date?
    var laps: [TimeInterval] = []

    var running: Bool { startDate != nil }
    func elapsed(at now: Date) -> TimeInterval {
        accumulated + (startDate.map { now.timeIntervalSince($0) } ?? 0)
    }
    mutating func start(_ now: Date) { if startDate == nil { startDate = now } }
    mutating func pause(_ now: Date) { accumulated = elapsed(at: now); startDate = nil }
    mutating func lap(_ now: Date) { laps.append(elapsed(at: now) - laps.reduce(0, +)) }
}

final class Model: ObservableObject {
    static let shared = Model()

    let prefs: Prefs
    let tasks: TaskStore
    @Published var mode: Mode = .clock
    @Published var pomo: Countdown
    @Published var phase: Phase = .focus
    @Published var cycleDone = 0
    @Published var timer: Countdown
    @Published var timerEntry: String?
    @Published var stopwatch = Stopwatch()
    @Published var alertMode: Mode?
    @Published var showSettings = false
    @Published var controlsHidden = false
    @Published var menuTitle = ""
    @Published var isFullscreen = false
    @Published var showTasks = false
    /// The last removed task, offered for Undo for 5 seconds.
    @Published var lastRemoved: TaskItem?

    weak var window: NSWindow?
    var modeFrames: [Mode: CGRect] = [:]   // used by the latency test only

    private var alertStarted = Date.distantPast
    private var lastMove = Date()
    private var checker: Timer?
    private var keyMonitor: Any?
    private var awake: NSObjectProtocol?
    private var awakeOptions: ProcessInfo.ActivityOptions?
    private var bag = Set<AnyCancellable>()
    private let chime = Chime()
    private var lastCreditTick: Date?
    private var lastDayKey = Prefs.dayKey()

    private init() {
        if Launch.isAutomated {
            let suite = "local.minimal.yourtime.automation"
            UserDefaults().removePersistentDomain(forName: suite)
            let d = UserDefaults(suiteName: suite)!
            d.set(false, forKey: "menuBarTime")
            d.set(false, forKey: "openFullscreen")
            d.set(false, forKey: "notifications")
            prefs = Prefs(defaults: d)
            tasks = TaskStore(defaults: d)
        } else {
            prefs = Prefs()
            tasks = TaskStore(defaults: .standard)
        }
        pomo = Countdown(TimeInterval(prefs.focusMin * 60))
        timer = Countdown(TimeInterval(prefs.lastTimer))

        prefs.objectWillChange
            .sink { [weak self] _ in DispatchQueue.main.async { self?.syncFromPrefs() } }
            .store(in: &bag)

        checker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(checker!, forMode: .common)

        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.tasks.flush()
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self else { return e }
            return self.handleKey(e) ? nil : e
        }
    }

    // MARK: Derived

    var accent: Color {
        switch mode {
        case .clock: Theme.clock
        case .pomodoro: phase.color
        case .timer: Theme.timer
        case .stopwatch: Theme.stopwatch
        }
    }

    func isRunning(_ m: Mode) -> Bool {
        switch m {
        case .clock: false
        case .pomodoro: pomo.running
        case .timer: timer.running
        case .stopwatch: stopwatch.running
        }
    }
    var runningHere: Bool { isRunning(mode) }
    var anyRunning: Bool { pomo.running || timer.running || stopwatch.running }

    func duration(of p: Phase) -> TimeInterval {
        switch p {
        case .focus: TimeInterval(prefs.focusMin * 60)
        case .shortBreak: TimeInterval(prefs.shortMin * 60)
        case .longBreak: TimeInterval(prefs.longMin * 60)
        }
    }

    var canReset: Bool {
        switch mode {
        case .clock: false
        case .pomodoro: !pomo.isFresh
        case .timer: !timer.isFresh || timerEntry != nil
        case .stopwatch: stopwatch.elapsed(at: Date()) > 0
        }
    }

    // MARK: Actions

    func select(_ m: Mode) {
        guard m != mode else { return }
        if m != .timer { timerEntry = nil }
        withAnimation(.snappy(duration: 0.28)) { mode = m }
    }

    /// Bumped to ask the main view to open the Settings window (openSettings lives in the view environment).
    @Published var settingsRequest = 0
    func toggleSettings() { settingsRequest += 1 }

    func toggleFullscreen() { window?.toggleFullScreen(nil) }

    func toggle() {
        let now = Date()
        acknowledge()
        let wasRunning = runningHere
        defer { if !wasRunning && runningHere { clockStarted(mode) } }
        switch mode {
        case .clock: return
        case .pomodoro:
            if pomo.running { pomo.pause(now) } else { pomo.start(now) }
        case .timer:
            if timerEntry != nil { commitEntry() }
            if timer.running { timer.pause(now) } else { timer.start(now) }
        case .stopwatch:
            if stopwatch.running { stopwatch.pause(now) } else { stopwatch.start(now) }
        }
        lastMove = now
    }

    // MARK: Tasks

    func toggleTasks() {
        if showTasks { endEditing() }
        withAnimation(.snappy(duration: 0.28)) { showTasks.toggle() }
    }

    /// Takes the cursor out of any task field, so the app's keys work again.
    func endEditing() {
        if let w = window, Model.ignoresKeys(firstResponder: w.firstResponder) { w.makeFirstResponder(nil) }
    }

    /// A clock was started in mode `m`: it counts for the current task, if there is one.
    private func clockStarted(_ m: Mode) {
        if tasks.book.current != nil {
            if tasks.book.taskClock != m { tasks.edit { $0.taskClock = m } }
        } else if tasks.book.taskClock == m {
            tasks.edit { $0.taskClock = nil }
        }
    }

    /// The task's play button. Never throws away time already on a clock.
    func play(_ id: UUID) {
        tasks.edit { $0.currentID = id }
        guard let task = tasks.book.current else { return }
        if mode == .clock { select(.pomodoro) }
        let now = Date()
        acknowledge()
        switch mode {
        case .clock: return
        case .timer:
            if timer.isFresh && timerEntry == nil {
                setTimer(seconds: max(60, task.estimateMin * 60 - Int(task.spent)))
                timer.start(now)
            }
        case .pomodoro:
            if pomo.isFresh && phase == .focus { pomo.start(now) }
        case .stopwatch:
            if !stopwatch.running && stopwatch.accumulated == 0 { stopwatch.start(now) }
        }
        // A paused or idle clock here doesn't take over; a running one does (spec: same task clock).
        if isRunning(mode) && tasks.book.taskClock != mode { tasks.edit { $0.taskClock = mode } }
        lastMove = now
    }

    /// The current-task card's button. Pauses the task's clock while it runs, wherever it runs.
    /// Otherwise starts work: a paused clock here resumes (its time is kept), else as play.
    func startOrPauseCurrent() {
        guard let cur = tasks.book.current else { return }
        if taskClockRunning(), let c = tasks.book.taskClock {
            if mode != c { select(c) }
            toggle()
            return
        }
        if mode != .clock, !runningHere, canReset { toggle() } else { play(cur.id) }
    }

    /// True while the current task's clock runs (Pomodoro only in focus).
    func taskClockRunning() -> Bool {
        guard tasks.book.current != nil, let c = tasks.book.taskClock else { return false }
        switch c {
        case .clock: return false
        case .pomodoro: return pomo.running && phase == .focus
        case .timer: return timer.running
        case .stopwatch: return stopwatch.running
        }
    }

    func removeTask(_ id: UUID) {
        var removed: TaskItem?
        tasks.edit { removed = $0.remove(id) }
        guard let removed else { return }
        lastRemoved = removed
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if self?.lastRemoved?.id == removed.id { self?.lastRemoved = nil }
        }
    }

    func undoRemove() {
        guard let item = lastRemoved else { return }
        tasks.edit { $0.restore(item) }
        lastRemoved = nil
    }

    /// The task being edited inline in the panel.
    @Published var editingTask: UUID?
    /// Set by the open task panel: adds the typed task, false when the box is empty.
    /// Return uses it, so a typed task is added even after the box lost the cursor.
    var submitTaskDraft: (() -> Bool)?

    /// Esc in any task field: leave the field and cancel an inline edit.
    func escapeFromField() {
        editingTask = nil
        endEditing()
    }

    /// What to hold while clocks run. Keep awake keeps the display on; a counting task at least
    /// holds off App Nap, so ticks stay 0.2 s apart and the 1 s credit cap stays accurate.
    func activityOptions() -> ProcessInfo.ActivityOptions? {
        if prefs.keepAwake && anyRunning { return [.idleDisplaySleepDisabled, .userInitiated] }
        if taskClockRunning() { return .userInitiatedAllowingIdleSystemSleep }
        return nil
    }

    /// Keys belong to a text field whenever one is being edited.
    static func ignoresKeys(firstResponder r: NSResponder?) -> Bool {
        if let tv = r as? NSTextView { return tv.isEditable }
        return r is NSText
    }

    func reset() {
        acknowledge()
        switch mode {
        case .clock: break
        case .pomodoro: pomo.reset(to: duration(of: phase))
        case .timer: timerEntry = nil; timer.reset(to: timer.duration)
        case .stopwatch: stopwatch = Stopwatch()
        }
    }

    func skip() {
        guard mode == .pomodoro else { return }
        acknowledge()
        advancePhase(completed: false, now: Date())
    }

    func lap() {
        guard mode == .stopwatch, stopwatch.running else { return }
        stopwatch.lap(Date())
    }

    func addMinute() {
        guard mode == .timer else { return }
        if timer.running {
            timer.endDate = timer.endDate?.addingTimeInterval(60)
            timer.duration += 60
        } else {
            setTimer(seconds: Int(timer.duration) + 60)
        }
    }

    func setTimer(seconds: Int) {
        acknowledge()
        timerEntry = nil
        let s = max(1, min(seconds, 99 * 3600 + 59 * 60 + 59))
        timer.reset(to: TimeInterval(s))
        prefs.lastTimer = s
    }

    func adjustTimer(by seconds: Int) {
        guard mode == .timer, !timer.running else { return }
        setTimer(seconds: Int(timer.duration) + seconds)
    }

    func previewSound() { chime.play(prefs.sound, volume: prefs.volume, times: 1) }

    func mouseMoved() {
        lastMove = Date()
        if controlsHidden { controlsHidden = false }
    }

    /// Stops a ringing alert. A finished timer goes back to its set time.
    func acknowledge() {
        guard alertMode != nil else { return }
        alertMode = nil
        chime.stop()
        if !timer.running && timer.paused <= 0 { timer.reset(to: timer.duration) }
    }

    // MARK: Timer digit entry (type 1 5 0 0 for 15:00)

    func typeDigit(_ c: Character) {
        guard mode == .timer, !timer.running else { return }
        acknowledge()
        var s = timerEntry ?? ""
        if s.isEmpty && c == "0" { return }
        if s.count < 6 { s.append(c) }
        timerEntry = s
    }

    func backspace() {
        guard var s = timerEntry, !s.isEmpty else { return }
        s.removeLast()
        timerEntry = s.isEmpty ? nil : s
    }

    private var entryDigits: [Int] {
        let d = (timerEntry ?? "").compactMap { Int(String($0)) }
        return Array(repeating: 0, count: max(0, 6 - d.count)) + d
    }

    var entrySeconds: Int {
        let d = entryDigits
        return (d[0] * 10 + d[1]) * 3600 + (d[2] * 10 + d[3]) * 60 + d[4] * 10 + d[5]
    }

    var entryText: String {
        let d = entryDigits
        let hh = d[0] * 10 + d[1]
        let mm = String(format: "%d%d", d[2], d[3]), ss = String(format: "%d%d", d[4], d[5])
        return hh > 0 ? "\(hh):\(mm):\(ss)" : "\(mm):\(ss)"
    }

    func commitEntry() {
        guard timerEntry != nil else { return }
        let s = entrySeconds
        timerEntry = nil
        if s > 0 { setTimer(seconds: s) }
    }

    // MARK: Phases

    private func advancePhase(completed: Bool, now: Date) {
        let next: Phase
        if phase == .focus {
            if completed { cycleDone += 1; prefs.addToday() }
            next = cycleDone >= prefs.roundsBeforeLong ? .longBreak : .shortBreak
        } else {
            if phase == .longBreak { cycleDone = 0 }
            next = .focus
        }
        withAnimation(.snappy(duration: 0.4)) { phase = next }
        pomo.reset(to: duration(of: next))
        let auto = next == .focus ? prefs.autoStartFocus : prefs.autoStartBreaks
        if completed && auto { pomo.start(now) }
    }

    private func syncFromPrefs() {
        if pomo.isFresh && pomo.duration != duration(of: phase) { pomo.reset(to: duration(of: phase)) }
        if cycleDone > prefs.roundsBeforeLong { cycleDone = prefs.roundsBeforeLong }
    }

    // MARK: Tick (5 times a second; publishes only when something changes)

    private func tick() {
        let now = Date()

        // Credit the current task before any clock finishes this tick.
        if taskClockRunning() { tasks.credit(TaskBook.creditable(last: lastCreditTick, now: now)) }
        lastCreditTick = now
        let day = Prefs.dayKey(now)
        if day != lastDayKey {
            lastDayKey = day
            tasks.edit { $0.pruneDone(now: now) }
        }

        if timer.running && timer.remaining(at: now) <= 0 {
            let d = timer.duration
            timer.endDate = nil
            timer.paused = 0
            let title = prefs.timerLabel.isEmpty ? "Time is up" : prefs.timerLabel
            ring(.timer, title: title, body: "Your \(presetTitle(Int(d))) timer has finished.")
            if prefs.timerRepeat { timer.reset(to: d); timer.start(now) }
        }

        if pomo.running && pomo.remaining(at: now) <= 0 {
            let was = phase
            advancePhase(completed: true, now: now)
            if was == .focus {
                ring(.pomodoro, title: "Focus session done",
                     body: "Take a \(phase == .longBreak ? "long " : "")break of \(Int(duration(of: phase) / 60)) min.")
            } else {
                ring(.pomodoro, title: "Break is over", body: "Ready for the next focus session.")
            }
        }

        if let a = alertMode, isRunning(a), now.timeIntervalSince(alertStarted) > 6 { alertMode = nil }

        let hide = prefs.autoHide && (runningHere || mode == .clock) && !showSettings && !showTasks && now.timeIntervalSince(lastMove) > 3
        if hide != controlsHidden {
            withAnimation(.easeInOut(duration: 0.5)) { controlsHidden = hide }
            if hide { NSCursor.setHiddenUntilMouseMoves(true) }
        }

        let mt = menuText(now)
        if mt != menuTitle { menuTitle = mt }

        let want = activityOptions()
        if want != awakeOptions {
            if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
            if let want { awake = ProcessInfo.processInfo.beginActivity(options: want, reason: "Timer running") }
            awakeOptions = want
        }
    }

    private func menuText(_ now: Date) -> String {
        guard prefs.menuBarTime else { return "" }
        if pomo.running { return formatDuration(pomo.remaining(at: now)) }
        if timer.running { return formatDuration(timer.remaining(at: now)) }
        if stopwatch.running { return formatDuration(stopwatch.elapsed(at: now), roundUp: false) }
        return ""
    }

    private func ring(_ m: Mode, title: String, body: String) {
        guard !Launch.isAutomated else { return }
        alertMode = m
        alertStarted = Date()
        if mode != m { select(m) }
        chime.play(prefs.sound, volume: prefs.volume, times: prefs.soundRepeats)
        if prefs.notifications { Notifier.post(title, body) }
        NSApp.requestUserAttention(.informationalRequest)
    }

    // MARK: Keys

    private func handleKey(_ e: NSEvent) -> Bool {
        // Automated runs take focus when they open; keys typed in another app must not reach them.
        // The typing test posts its own keys, so it lets them through.
        if Launch.isAutomated && Launch.typeOut == nil { return true }
        let flags = e.modifierFlags.intersection([.command, .control, .option])
        if !flags.isEmpty { return false }
        lastMove = Date()
        if Model.ignoresKeys(firstResponder: NSApp.keyWindow?.firstResponder) {
            if e.keyCode == 53, NSApp.keyWindow === window { escapeFromField(); return true }   // esc
            return false
        }

        // Keys typed into the Settings window belong to it.
        if let w = window, NSApp.keyWindow !== w { return false }

        let shift = e.modifierFlags.contains(.shift)
        switch e.keyCode {
        case 49: toggle(); return true                                 // space
        case 36, 76:                                                     // return, enter
            if timerEntry != nil { commitEntry() }
            else if showTasks, submitTaskDraft?() == true {}
            else { toggle() }
            return true
        case 51: if timerEntry != nil { backspace() } else { acknowledge() }; return true // delete
        case 53:                                                         // esc
            if alertMode != nil { acknowledge(); return true }
            if timerEntry != nil { timerEntry = nil; return true }
            if showTasks { toggleTasks(); return true }
            return false
        case 126: adjustTimer(by: shift ? 300 : 60); return true        // up
        case 125: adjustTimer(by: shift ? -300 : -60); return true      // down
        default: break
        }

        guard let ch = e.charactersIgnoringModifiers?.lowercased().first else { return false }
        if ch.isNumber, mode == .timer { typeDigit(ch); return true }
        switch ch {
        case "r": reset()
        case "s": skip()
        case "l": lap()
        case "f": toggleFullscreen()
        case "t": toggleTasks()
        default: acknowledge(); return false
        }
        return true
    }
}

enum Notifier {
    static func requestAuth() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
    static func post(_ title: String, _ body: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}
