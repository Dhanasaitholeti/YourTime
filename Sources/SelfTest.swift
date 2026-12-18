import AppKit

/// `--selftest out.txt`: drives the model through its main flows and writes PASS/FAIL lines.
enum SelfTest {
    static func run(out: String) {
        let m = Model.shared
        var lines: [String] = []
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            lines.append("\(ok ? "PASS" : "FAIL")  \(name)\(detail.isEmpty ? "" : "  (\(detail))")")
        }
        TaskTests.run(check: check)
        TaskTests.runModel(check: check)

        // Timer digit entry: 1 5 0 0 -> 15:00
        m.mode = .timer
        for c in "1500" { m.typeDigit(c) }
        check("entry shows 15:00", m.entryText == "15:00", m.entryText)
        m.commitEntry()
        check("entry sets 900 s", m.timer.duration == 900, "\(m.timer.duration)")
        for c in "13000" { m.typeDigit(c) }
        check("entry 1 3 0 0 0 is 1:30:00", m.entryText == "1:30:00" && m.entrySeconds == 5400, "\(m.entryText)")
        m.timerEntry = nil
        m.adjustTimer(by: 60)
        check("arrow adds a minute", m.timer.duration == 960, "\(m.timer.duration)")

        // Timer finishes, then repeat restarts it
        m.prefs.timerRepeat = true
        m.setTimer(seconds: 2)
        m.toggle()
        check("timer starts", m.timer.running)
        m.timer.endDate = Date().addingTimeInterval(-0.1)

        // Pomodoro: focus finishing goes to a break, counts today, auto-starts the break
        m.prefs.resetToday()
        m.mode = .pomodoro
        m.cycleDone = 0
        m.pomo = Countdown(25 * 60)
        m.toggle()
        check("pomodoro starts", m.pomo.running)
        m.pomo.endDate = Date().addingTimeInterval(-0.1)

        // Stopwatch laps
        m.stopwatch = Stopwatch()
        m.stopwatch.start(Date().addingTimeInterval(-10))
        m.mode = .stopwatch
        m.lap()
        check("lap recorded", m.stopwatch.laps.count == 1 && abs(m.stopwatch.laps[0] - 10) < 0.5, "\(m.stopwatch.laps)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            check("timer repeat restarted", m.timer.running && m.timer.duration == 2, "running \(m.timer.running)")
            check("focus done -> short break", m.phase == .shortBreak, "\(m.phase)")
            check("today count is 1", m.prefs.today == 1, "\(m.prefs.today)")
            check("break auto-started", m.pomo.running)
            check("break length 5 min", m.pomo.duration == 300, "\(m.pomo.duration)")

            // Skip through to long break after 4 rounds
            m.mode = .pomodoro
            m.cycleDone = 3
            m.pomo.reset(to: 300); m.phase = .focus
            m.pomo = Countdown(1500)
            m.pomo.start(Date()); m.pomo.endDate = Date().addingTimeInterval(-0.1)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                check("4th focus -> long break", m.phase == .longBreak, "\(m.phase)")
                check("long break 15 min", m.pomo.duration == 900, "\(m.pomo.duration)")
                m.skip()
                check("after long break -> focus, cycle reset", m.phase == .focus && m.cycleDone == 0, "\(m.phase) \(m.cycleDone)")
                check("focus not auto-started on skip", !m.pomo.running)

                // Settings change updates a fresh countdown
                m.prefs.focusMin = 50
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    check("focus length follows settings", m.pomo.duration == 3000, "\(m.pomo.duration)")
                    let fails = lines.filter { $0.hasPrefix("FAIL") }.count
                    lines.append("\(lines.count - fails) passed, \(fails) failed")
                    try? (lines.joined(separator: "\n") + "\n").write(toFile: out, atomically: true, encoding: .utf8)
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
