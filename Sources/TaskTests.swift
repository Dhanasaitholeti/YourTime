import AppKit

/// Task list checks, run as part of `--selftest`.
enum TaskTests {
    /// Pure TaskBook logic, driven with fixed dates.
    static func run(check: (String, Bool, String) -> Void) {
        let d0 = Date(timeIntervalSince1970: 1_800_000_000)
        let dayLater = d0.addingTimeInterval(86_400)

        var b = TaskBook()
        let low = b.add(title: "Reply to emails", priority: .low, estimateMin: 15, now: d0)!
        let med = b.add(title: "Fix login bug", priority: .medium, estimateMin: 60, now: d0 + 1)!
        let high = b.add(title: "Write report", priority: .high, estimateMin: 45, now: d0 + 2)!
        check("tasks: sorted by priority", b.open.map(\.id) == [high, med, low], "")
        check("tasks: first added is current and stays current", b.currentID == low, "")
        check("tasks: blank title rejected",
              b.add(title: "   ", priority: .medium, estimateMin: 25, now: d0) == nil, "")
        let big = b.add(title: "Big", priority: .low, estimateMin: 1000, now: d0)!
        let tiny = b.add(title: "Tiny", priority: .low, estimateMin: 1, now: d0)!
        check("tasks: estimate clamped",
              b.items.first { $0.id == big }!.estimateMin == 480
                && b.items.first { $0.id == tiny }!.estimateMin == 5, "")

        b.credit(1200)   // current is "Reply to emails": 15 min estimate, 20 min spent
        check("tasks: progress over estimate", b.current?.progressText() == "5 min over",
              b.current?.progressText() ?? "nil")
        b.currentID = high
        b.credit(1200)
        check("tasks: progress under estimate", b.current?.progressText() == "20 of 45 min",
              b.current?.progressText() ?? "nil")

        b.setDone(high, true, now: d0 + 10)
        check("tasks: done moves current to next open", b.currentID == med, "\(String(describing: b.currentID))")
        check("tasks: done today listed", b.doneToday(now: d0 + 20).map(\.id) == [high], "")

        let removed = b.remove(med)!
        check("tasks: remove current picks next",
              b.currentID != nil && b.currentID == b.open.first?.id && b.currentID != med, "")
        b.restore(removed)
        check("tasks: undo restores time, keeps current",
              b.items.contains(removed) && b.currentID != med, "")

        b.pruneDone(now: dayLater)
        check("tasks: done tasks gone next day",
              !b.items.contains { $0.id == high } && b.current != nil, "")

        check("tasks: credit capped after sleep",
              TaskBook.creditable(last: d0, now: d0 + 3600) == 1
                && TaskBook.creditable(last: nil, now: d0) == 0
                && abs(TaskBook.creditable(last: d0, now: d0 + 0.2) - 0.2) < 0.001, "")

        let saved = try! JSONEncoder().encode(b)
        check("tasks: save and load round trip", TaskBook.decode(saved) == b, "")
        check("estimate: typed text parsed and clamped",
              TaskBook.parseEstimate("90", fallback: 25) == 90
                && TaskBook.parseEstimate(" 45 ", fallback: 25) == 45
                && TaskBook.parseEstimate("1000", fallback: 25) == 480
                && TaskBook.parseEstimate("0", fallback: 25) == 5
                && TaskBook.parseEstimate("", fallback: 25) == 25
                && TaskBook.parseEstimate("abc", fallback: 25) == 25
                && TaskBook.parseEstimate("99999999999999999999", fallback: 25) == 25, "")
        check("tasks: corrupt data loads empty",
              TaskBook.decode(Data("nope".utf8)).items.isEmpty && TaskBook.decode(nil).items.isEmpty, "")
    }

    /// Task list wired to the model: play, counting, keys, undo. Puts the model back afterwards.
    static func runModel(check: (String, Bool, String) -> Void) {
        let m = Model.shared
        m.tasks.edit { $0 = TaskBook() }
        var id: UUID!
        m.tasks.edit { id = $0.add(title: "Write report", priority: .high, estimateMin: 45, now: Date()) }

        m.mode = .timer
        m.timer = Countdown(240)
        m.play(id)
        check("play: idle timer set from estimate", m.timer.running && m.timer.duration == 2700, "\(m.timer.duration)")
        check("play: task clock is timer", m.tasks.book.taskClock == .timer, "")

        m.tasks.edit { $0.items[0].spent = 600 }
        m.timer = Countdown(100)
        m.timer.start(Date())
        m.play(id)
        check("play: running timer left alone", m.timer.duration == 100, "\(m.timer.duration)")

        m.mode = .pomodoro
        m.phase = .shortBreak
        m.pomo = Countdown(300)
        m.play(id)
        check("play: no focus start during a break", !m.pomo.running && m.phase == .shortBreak, "")

        m.phase = .focus
        m.pomo = Countdown(1500)
        m.tasks.edit { $0.taskClock = .pomodoro }
        m.pomo.start(Date())
        check("count: focus counts", m.taskClockRunning(), "")
        m.phase = .shortBreak
        check("count: break does not count", !m.taskClockRunning(), "")

        check("keys: text field takes keys",
              Model.ignoresKeys(firstResponder: NSTextView()) && !Model.ignoresKeys(firstResponder: nil), "")

        let before = m.tasks.book.items.count
        m.removeTask(id)
        let afterRemove = m.tasks.book.items.count
        m.undoRemove()
        check("undo: remove then undo restores", afterRemove == before - 1 && m.tasks.book.items.count == before,
              "\(before) \(afterRemove) \(m.tasks.book.items.count)")

        // Play on a paused clock keeps counting on the clock that is running (spec: same task clock).
        var other: UUID!
        m.tasks.edit { other = $0.add(title: "Fix login bug", priority: .medium, estimateMin: 60, now: Date()) }
        m.mode = .pomodoro; m.phase = .focus; m.pomo = Countdown(1500); m.pomo.start(Date())
        m.tasks.edit { $0.taskClock = .pomodoro }
        m.mode = .timer; m.timer = Countdown(300); m.timer.paused = 120
        m.play(other)
        check("play: paused clock keeps running task clock",
              m.tasks.book.taskClock == .pomodoro && m.tasks.book.currentID == other,
              "\(String(describing: m.tasks.book.taskClock))")

        // App Nap must not slow ticks while a task counts, even with Keep awake off.
        m.prefs.keepAwake = false
        check("activity: task counting holds off App Nap",
              m.activityOptions() == .userInitiatedAllowingIdleSystemSleep, "")
        m.prefs.keepAwake = true
        check("activity: keep awake still keeps the display on",
              m.activityOptions()?.contains(.idleDisplaySleepDisabled) == true, "")
        m.pomo = Countdown(1500)
        check("activity: nothing running, no activity", m.activityOptions() == nil, "")

        // Esc in any task field leaves it and cancels an inline edit.
        m.editingTask = other
        m.escapeFromField()
        check("keys: esc cancels an inline edit", m.editingTask == nil, "")

        // The current-task card's Start/Pause button.
        m.tasks.edit { $0.currentID = other; $0.taskClock = nil }
        m.pomo = Countdown(1500)
        m.mode = .timer; m.timerEntry = nil; m.timer = Countdown(300); m.timer.paused = 120
        m.startOrPauseCurrent()
        check("card: start resumes a paused timer for the task",
              m.timer.running && m.tasks.book.taskClock == .timer && abs(m.timer.paused - 120) < 1,
              "running \(m.timer.running) clock \(String(describing: m.tasks.book.taskClock))")
        m.startOrPauseCurrent()
        check("card: pause stops the task's clock", !m.timer.running && !m.taskClockRunning(), "")
        m.timer = Countdown(240)
        m.startOrPauseCurrent()
        check("card: start on a fresh timer sets it to the estimate",
              m.timer.running && m.timer.duration == 60 * 60, "\(m.timer.duration)")
        m.mode = .stopwatch
        m.startOrPauseCurrent()
        check("card: pause works from another mode", !m.timer.running, "")
        m.timer = Countdown(240)

        // Back to the state the older checks expect.
        m.tasks.edit { $0 = TaskBook() }
        m.pomo = Countdown(1500); m.phase = .focus; m.timer = Countdown(240); m.mode = .clock
    }
}
