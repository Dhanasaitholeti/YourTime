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
        check("tasks: corrupt data loads empty",
              TaskBook.decode(Data("nope".utf8)).items.isEmpty && TaskBook.decode(nil).items.isEmpty, "")
    }
}
