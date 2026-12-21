import SwiftUI

// MARK: - Pieces shared by the panel and the stages

/// High: filled in the mode accent. Medium: filled grey. Low: hollow grey.
struct PriorityDot: View {
    let priority: Priority
    let accent: Color
    var size: CGFloat = 8

    var body: some View {
        Group {
            switch priority {
            case .high: Circle().fill(accent)
            case .medium: Circle().fill(Theme.text3)
            case .low: Circle().strokeBorder(Theme.text3, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
    }
}

/// The current task above the digits: "Write report · 20 of 45 min".
struct TaskPill: View {
    let task: TaskItem
    @EnvironmentObject var model: Model
    @Environment(\.digitWidth) private var digitWidth

    var body: some View {
        Button { if !model.showTasks { model.toggleTasks() } } label: {
            HStack(spacing: 8) {
                PriorityDot(priority: task.priority, accent: model.accent)
                Text(task.title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(Theme.text)
                Text("· \(task.progressText())")
                    .fixedSize()
                    .monospacedDigit()
                    .foregroundStyle(Theme.text2)
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(Capsule().fill(Theme.fill))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        // Never wider than the digits; a long title truncates.
        .frame(maxWidth: digitWidth)
        .help("Current task (T for the list)")
    }
}

// MARK: - Panel

struct TasksPanel: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var store: TaskStore
    @State private var newTitle = ""
    @State private var newPriority: Priority = .medium
    @State private var newEstimate = 25
    @State private var showDone = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        let book = store.book
        let done = book.doneToday(now: Date())
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Tasks")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                IconButton(symbol: "xmark", help: "Close (T)") { model.toggleTasks() }
            }
            .padding(.leading, 20)
            .padding(.trailing, 12)
            .frame(height: 48)

            VStack(alignment: .leading, spacing: 10) {
                TextField("", text: $newTitle, prompt: Text("New task…").foregroundColor(Theme.text3))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, design: .rounded))
                    .focused($fieldFocused)
                    .onSubmit { _ = add() }
                    .onExitCommand { fieldFocused = false }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.fill))
                HStack(spacing: 8) {
                    PriorityMenu(priority: $newPriority)
                    EstimateField(minutes: $newEstimate, onCommit: { _ = add() })
                    Spacer()
                    AddButton(enabled: canAdd, accent: model.accent) { _ = add() }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)

            if let cur = book.current {
                Group {
                    if model.editingTask == cur.id {
                        TaskEditor(task: cur) { model.editingTask = nil }
                    } else {
                        CurrentTaskCard(task: cur)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }

            ScrollView {
                VStack(spacing: 2) {
                    // The current task sits in the card above.
                    ForEach(book.open.filter { $0.id != book.currentID }) { t in
                        TaskRow(task: t, isCurrent: false)
                    }
                    if book.open.isEmpty {
                        Text("Add what you want to work on. Press play on a task to start its timer.")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(Theme.text3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.top, 6)
                    }
                    if !done.isEmpty {
                        DoneSection(tasks: done, expanded: $showDone)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 12)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.never)

            if model.lastRemoved != nil {
                HStack(spacing: 6) {
                    Text("Removed").foregroundStyle(Theme.text2)
                    Text("·").foregroundStyle(Theme.text3)
                    Button("Undo") { model.undoRemove() }
                        .buttonStyle(.plain)
                        .foregroundStyle(model.accent)
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .padding(.horizontal, 20)
                .frame(height: 40)
                .transition(.opacity)
            }
        }
        .frame(width: 320)
        .frame(maxHeight: .infinity, alignment: .top)
        // Stay under the top bar: a plain background would spread into the title bar row.
        .background(Theme.panel, ignoresSafeAreaEdges: [])
        .overlay(alignment: .leading) { Rectangle().fill(Theme.stroke).frame(width: 1) }
        .onAppear {
            model.submitTaskDraft = { add() }
            if !Launch.isAutomated { DispatchQueue.main.async { fieldFocused = true } }
        }
        .onDisappear { model.submitTaskDraft = nil }
        .animation(.easeOut(duration: 0.2), value: model.lastRemoved?.id)
    }

    private var canAdd: Bool { !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Adds the typed task with the chosen priority and estimate. False when the box is empty.
    @discardableResult
    private func add() -> Bool {
        let title = newTitle
        var added = false
        store.edit { added = $0.add(title: title, priority: newPriority, estimateMin: newEstimate, now: Date()) != nil }
        guard added else { return false }
        newTitle = ""
        fieldFocused = true
        return true
    }
}

/// Filled in the mode accent once there is a title to add.
struct AddButton: View {
    let enabled: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Add")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(enabled ? Color.black.opacity(0.85) : Theme.text3)
                .padding(.horizontal, 16)
                .frame(height: 26)
                .background(Capsule().fill(enabled ? accent : Theme.fill))
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .background(GeometryReader { g in
            // Only the typing test needs to know where the button is.
            Color.clear
                .onAppear { if Launch.typeOut != nil { TypeTest.addFrame = g.frame(in: .global) } }
                .onChange(of: g.frame(in: .global)) { _, f in if Launch.typeOut != nil { TypeTest.addFrame = f } }
        })
        .help("Add task (Return)")
        .accessibilityLabel("Add task")
    }
}

/// The task being worked on: title, priority, a bar of time spent against the estimate,
/// and one button to start or pause its clock.
struct CurrentTaskCard: View {
    let task: TaskItem
    @EnvironmentObject var model: Model
    @EnvironmentObject var store: TaskStore

    var body: some View {
        let running = model.taskClockRunning()
        let fraction = min(1, task.spent / Double(max(1, task.estimateMin * 60)))
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(running ? "Working on" : "Current task")
                Spacer()
                PriorityDot(priority: task.priority, accent: model.accent, size: 7)
                Text(task.priority.title)
            }
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(Theme.text3)

            Text(task.title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { model.editingTask = task.id }

            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(model.accent).frame(width: max(4, g.size.width * fraction))
                }
            }
            .frame(height: 4)

            HStack(spacing: 8) {
                Text(task.progressText())
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text2)
                Spacer()
                Button { store.edit { $0.setDone(task.id, true, now: Date()) } } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.text2)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.06)))
                        .contentShape(Circle())
                }
                .buttonStyle(PressStyle())
                .help("Mark done")
                Button { model.startOrPauseCurrent() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: running ? "pause.fill" : "play.fill").font(.system(size: 10, weight: .bold))
                        Text(running ? "Pause" : "Start")
                    }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.black.opacity(0.85))
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background(Capsule().fill(model.accent))
                    .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .help(running ? "Pause this task" : "Start this task")
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(model.accent.opacity(running ? 0.45 : 0), lineWidth: 1))
        .contextMenu {
            Button("Edit") { model.editingTask = task.id }
            Button("Mark Done") { store.edit { $0.setDone(task.id, true, now: Date()) } }
            Divider()
            Button("Remove") { model.removeTask(task.id) }
        }
        .animation(.easeOut(duration: 0.2), value: running)
    }
}

struct PriorityMenu: View {
    @Binding var priority: Priority
    @EnvironmentObject var model: Model

    var body: some View {
        Menu {
            ForEach(Priority.allCases, id: \.self) { p in
                Button(p.title) { priority = p }
            }
        } label: {
            HStack(spacing: 6) {
                PriorityDot(priority: priority, accent: model.accent)
                Text(priority.title)
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .foregroundStyle(Theme.text2)
        .tint(Theme.text2)
        .help("Priority")
    }
}

/// Minutes, typed (5 to 480) or picked from the quick list. The value updates as you type,
/// so a Save click never misses it; the box shows the clamped value once you leave it.
struct EstimateField: View {
    @Binding var minutes: Int
    var onCommit: (() -> Void)? = nil
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 32)
                .focused($focused)
                .onAppear { text = String(minutes) }
                .onChange(of: text) { _, t in
                    let v = TaskBook.parseEstimate(t, fallback: minutes)
                    if v != minutes { minutes = v }
                }
                .onChange(of: minutes) { _, v in if !focused { text = String(v) } }
                .onChange(of: focused) { _, f in if !f { text = String(minutes) } }
                .onSubmit {
                    text = String(minutes)
                    onCommit?()
                }
            Menu {
                ForEach([15, 25, 45, 60, 90], id: \.self) { m in
                    Button("\(m) min") { minutes = m; text = String(m) }
                }
            } label: {
                Text("min")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.visible)
            .fixedSize()
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .foregroundStyle(Theme.text2)
        .tint(Theme.text2)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(Capsule().fill(Theme.fill))
        .help("Estimate in minutes")
    }
}

struct TaskRow: View {
    let task: TaskItem
    let isCurrent: Bool
    @EnvironmentObject var model: Model
    @EnvironmentObject var store: TaskStore
    @State private var hover = false

    var body: some View {
        if model.editingTask == task.id {
            TaskEditor(task: task) { model.editingTask = nil }
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 10) {
            ZStack {
                if hover {
                    Button { store.edit { $0.setDone(task.id, true, now: Date()) } } label: {
                        Image(systemName: "circle")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.text2)
                    }
                    .buttonStyle(PressStyle())
                    .help("Mark done")
                } else {
                    PriorityDot(priority: task.priority, accent: model.accent)
                }
            }
            .frame(width: 18)

            // Only the title area selects and edits, so the row's buttons never change the current task.
            HStack(spacing: 0) {
                Text(task.title)
                    .font(.system(size: 14, weight: isCurrent ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(isCurrent ? Theme.text : Theme.text2)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 6)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            // Selecting fires on the first click, so there is no double-click wait.
            .simultaneousGesture(TapGesture().onEnded { store.edit { $0.currentID = task.id } })
            .simultaneousGesture(TapGesture(count: 2).onEnded { model.editingTask = task.id })
            if hover {
                Button { model.removeTask(task.id) } label: {
                    Image(systemName: "trash").font(.system(size: 12))
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(Theme.text3)
                .help("Remove")
            }
            Text("\(task.spentMin)/\(task.estimateMin)")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(task.spentMin > task.estimateMin ? Theme.text2 : Theme.text3)
            Button { model.play(task.id) } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(isCurrent ? model.accent : Theme.text2)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.fill))
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .help("Start this task")
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(isCurrent ? Theme.fill : (hover ? Color.white.opacity(0.03) : .clear)))
        .contextMenu {
            Button("Edit") { model.editingTask = task.id }
            Button("Mark Done") { store.edit { $0.setDone(task.id, true, now: Date()) } }
            Divider()
            Button("Remove") { model.removeTask(task.id) }
        }
        .onHover { hover = $0 }
    }
}

/// Inline edit of one task. Return saves, Esc cancels.
struct TaskEditor: View {
    let task: TaskItem
    let done: () -> Void
    @EnvironmentObject var store: TaskStore
    @State private var title: String
    @State private var priority: Priority
    @State private var minutes: Int
    @FocusState private var focused: Bool

    init(task: TaskItem, done: @escaping () -> Void) {
        self.task = task
        self.done = done
        _title = State(initialValue: task.title)
        _priority = State(initialValue: task.priority)
        _minutes = State(initialValue: task.estimateMin)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .focused($focused)
                .onSubmit(save)
                .onExitCommand(perform: done)
            HStack(spacing: 8) {
                PriorityMenu(priority: $priority)
                EstimateField(minutes: $minutes, onCommit: save)
                Spacer()
                Button("Save", action: save)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.fill))
        .onAppear { DispatchQueue.main.async { focused = true } }
    }

    private func save() {
        store.edit { $0.update(task.id, title: title, priority: priority, estimateMin: minutes) }
        done()
    }
}

struct DoneSection: View {
    let tasks: [TaskItem]
    @Binding var expanded: Bool
    @EnvironmentObject var store: TaskStore

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button { withAnimation(.snappy(duration: 0.2)) { expanded.toggle() } } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                    Text("Done today (\(tasks.count))")
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.text3)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                ForEach(tasks) { t in
                    HStack(spacing: 10) {
                        Button { store.edit { $0.setDone(t.id, false, now: Date()) } } label: {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 15))
                        }
                        .buttonStyle(PressStyle())
                        .help("Not done")
                        Text(t.title).strikethrough().lineLimit(1)
                        Spacer()
                        Text("\(t.spentMin) min").monospacedDigit()
                    }
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(Theme.text3)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                }
            }
        }
    }
}
