import Foundation

enum Priority: Int, Codable, CaseIterable {
    case high = 0, medium = 1, low = 2
    var title: String { ["High", "Medium", "Low"][rawValue] }
}

struct TaskItem: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var priority: Priority
    var estimateMin: Int
    var spent: TimeInterval
    var doneAt: Date?
    let created: Date

    var spentMin: Int { Int(spent / 60) }

    /// "20 of 45 min", or "5 min over" past the estimate.
    func progressText() -> String {
        spentMin > estimateMin ? "\(spentMin - estimateMin) min over" : "\(spentMin) of \(estimateMin) min"
    }
}

/// The task list and which task is current. A value type, so the self-test can drive it with fixed dates.
struct TaskBook: Codable, Equatable {
    static let estimateRange = 5...480

    var items: [TaskItem] = []
    var currentID: UUID?
    /// The clock that counts time for the current task.
    var taskClock: Mode?

    /// Not done, High first, oldest first inside a priority.
    var open: [TaskItem] {
        items.filter { $0.doneAt == nil }
            .sorted { ($0.priority.rawValue, $0.created) < ($1.priority.rawValue, $1.created) }
    }

    /// Done on `now`'s day, newest first.
    func doneToday(now: Date) -> [TaskItem] {
        let day = Prefs.dayKey(now)
        return items.filter { $0.doneAt.map { Prefs.dayKey($0) == day } ?? false }
            .sorted { $0.doneAt! > $1.doneAt! }
    }

    var current: TaskItem? {
        guard let id = currentID else { return nil }
        return items.first { $0.id == id && $0.doneAt == nil }
    }

    mutating func ensureCurrent() {
        if current == nil { currentID = open.first?.id }
    }

    @discardableResult
    mutating func add(title: String, priority: Priority, estimateMin: Int, now: Date) -> UUID? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let item = TaskItem(id: UUID(), title: t, priority: priority, estimateMin: Self.clamp(estimateMin),
                            spent: 0, doneAt: nil, created: now)
        items.append(item)
        ensureCurrent()
        return item.id
    }

    mutating func update(_ id: UUID, title: String, priority: Priority, estimateMin: Int) {
        guard let i = index(id) else { return }
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { items[i].title = t }
        items[i].priority = priority
        items[i].estimateMin = Self.clamp(estimateMin)
    }

    mutating func setDone(_ id: UUID, _ done: Bool, now: Date) {
        guard let i = index(id) else { return }
        items[i].doneAt = done ? now : nil
        if done && currentID == id { currentID = nil }
        ensureCurrent()
    }

    @discardableResult
    mutating func remove(_ id: UUID) -> TaskItem? {
        guard let i = index(id) else { return nil }
        let item = items.remove(at: i)
        if currentID == id { currentID = nil }
        ensureCurrent()
        return item
    }

    /// Puts a removed task back as it was. It does not take "current" back.
    mutating func restore(_ item: TaskItem) {
        guard index(item.id) == nil else { return }
        items.append(item)
        ensureCurrent()
    }

    mutating func pruneDone(now: Date) {
        let today = Prefs.dayKey(now)
        items.removeAll { $0.doneAt.map { Prefs.dayKey($0) != today && $0 < now } ?? false }
        ensureCurrent()
    }

    mutating func credit(_ seconds: TimeInterval) {
        guard let id = current?.id, let i = index(id), seconds > 0 else { return }
        items[i].spent += seconds
    }

    /// Seconds to credit for one tick: at most 1, so sleep or a stall never adds a big jump.
    static func creditable(last: Date?, now: Date) -> TimeInterval {
        guard let last else { return 0 }
        return min(max(0, now.timeIntervalSince(last)), 1)
    }

    /// Minutes typed into an estimate box, clamped to 5...480. Text that isn't a number keeps `fallback`.
    static func parseEstimate(_ text: String, fallback: Int) -> Int {
        guard let v = Int(text.trimmingCharacters(in: .whitespaces)) else { return clamp(fallback) }
        return clamp(v)
    }

    static func decode(_ data: Data?) -> TaskBook {
        guard let data, let b = try? JSONDecoder().decode(TaskBook.self, from: data) else { return TaskBook() }
        return b
    }

    private static func clamp(_ m: Int) -> Int { min(max(m, estimateRange.lowerBound), estimateRange.upperBound) }
    private func index(_ id: UUID) -> Int? { items.firstIndex { $0.id == id } }
}

/// Owns the task list, saves it as JSON, and batches time credits so views are not
/// republished five times a second.
final class TaskStore: ObservableObject {
    private static let key = "tasks"
    private let d: UserDefaults
    @Published private(set) var book: TaskBook
    private var pending: TimeInterval = 0

    init(defaults: UserDefaults) {
        d = defaults
        var b = TaskBook.decode(defaults.data(forKey: Self.key))
        b.ensureCurrent()
        book = b
    }

    /// Applies a change, keeps a current task picked, and saves right away.
    func edit(_ change: (inout TaskBook) -> Void) {
        var b = book
        b.credit(pending)
        pending = 0
        change(&b)
        b.ensureCurrent()
        if b != book { book = b }
        save()
    }

    /// Adds seconds to the current task. Published when the shown minute changes, or every 10 s.
    func credit(_ seconds: TimeInterval) {
        guard seconds > 0, let cur = book.current else { return }
        pending += seconds
        if pending >= 10 || Int((cur.spent + pending) / 60) != cur.spentMin { flush() }
    }

    func flush() {
        guard pending > 0 else { return }
        var b = book
        b.credit(pending)
        pending = 0
        book = b
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(book) { d.set(data, forKey: Self.key) }
    }
}
