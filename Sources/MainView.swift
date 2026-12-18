import SwiftUI
import AppKit

struct MainView: View {
    @EnvironmentObject var model: Model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        GeometryReader { g in
            ZStack {
                Theme.bg.ignoresSafeArea()
                WindowSetup().frame(width: 0, height: 0)

                VStack(spacing: 0) {
                    // Sits in the title bar row, level with the window buttons.
                    TopBar(compact: g.size.width < 760)
                        .frame(height: 52)
                        // In full screen the menu bar and title strip slide down over the top
                        // 32 pt when the pointer reaches the screen edge; keep the bar below them.
                        .padding(.top, model.isFullscreen ? 36 : 0)
                        .opacity(model.controlsHidden ? 0 : 1)
                    HStack(spacing: 0) {
                        VStack(spacing: 0) {
                            Stage()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                // A click anywhere on the stage leaves a task field, so app keys work again.
                                .contentShape(Rectangle())
                                .simultaneousGesture(TapGesture().onEnded { if model.showTasks { model.endEditing() } })
                            ElsewhereRow()
                                .padding(.bottom, 22)
                                .opacity(model.controlsHidden ? 0 : 1)
                        }
                        // The panel pushes the stage aside instead of covering the digits.
                        if model.showTasks {
                            TasksPanel()
                                .transition(.move(edge: .trailing))
                        }
                    }
                }
                .ignoresSafeArea(.container, edges: .top)

            }
        }
        .foregroundStyle(Theme.text)
        .onChange(of: model.settingsRequest) { openSettings() }
        .tint(model.accent)
        .onContinuousHover { _ in model.mouseMoved() }
        .modifier(OldGesture())
    }
}

/// Re-adds the old root double-click gesture, only for the latency comparison.
struct OldGesture: ViewModifier {
    func body(content: Content) -> some View {
        if Launch.oldGesture {
            content.onTapGesture(count: 2) { Model.shared.toggleFullscreen() }
        } else {
            content
        }
    }
}

// MARK: - Top bar

struct TopBar: View {
    @EnvironmentObject var model: Model
    let compact: Bool

    var body: some View {
        HStack {
            Color.clear.frame(width: compact ? 70 : 120, height: 1)
            Spacer(minLength: 8)
            ModeSwitcher(showLabels: !compact)
            Spacer(minLength: 8)
            // Full screen lives on the green window button and the F key; only Settings stays here.
            HStack(spacing: 4) {
                IconButton(symbol: "checklist", help: "Tasks (T)") { model.toggleTasks() }
                IconButton(symbol: "gearshape", help: "Settings (⌘,)") { model.toggleSettings() }
            }
            .frame(width: compact ? 70 : 120, alignment: .trailing)
        }
        .padding(.horizontal, 16)
    }
}

struct ModeSwitcher: View {
    @EnvironmentObject var model: Model
    let showLabels: Bool
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases) { m in
                let on = model.mode == m
                Button { model.select(m) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: m.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(on ? model.accent : Theme.text2)
                        if showLabels {
                            Text(m.title)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(on ? Theme.text : Color.white.opacity(0.6))
                        }
                    }
                    .padding(.horizontal, showLabels ? 14 : 12)
                    .frame(height: 30)
                    .background {
                        if on {
                            Capsule().fill(Color.white.opacity(0.18))
                                .matchedGeometryEffect(id: "sel", in: ns)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .help("\(m.title) (⌘\(m.rawValue + 1))")
                .background {
                    if Launch.latencyOut != nil {
                        GeometryReader { g in
                            Color.clear
                                .onAppear { model.modeFrames[m] = g.frame(in: .global) }
                                .onChange(of: g.frame(in: .global)) { _, f in model.modeFrames[m] = f }
                        }
                    }
                }
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.white.opacity(0.07)))
    }
}

// MARK: - Stage

/// Shared measurements so the hero digits sit at the same height in every timer mode.
struct Metrics {
    let fs: CGFloat
    let compact: Bool
    let primary: CGFloat
    let side: CGFloat
    let topSlot: CGFloat
    let subSlot: CGFloat
    let gap: CGFloat

    /// One digit size for every timer mode, sized so the widest layout
    /// (stopwatch MM:SS with centiseconds on both sides for balance) fits.
    init(_ size: CGSize, tallSub: Bool = false) {
        let widestEm = emWidth("00:00") + 0.42 * emWidth(".00") + 0.3
        compact = size.height < 600
        primary = compact ? 60 : 76
        side = compact ? 44 : 52
        topSlot = compact ? 34 : 44
        let normalSub: CGFloat = compact ? 48 : 100
        gap = compact ? 18 : 36
        let chrome = topSlot + gap + primary + 22 + 16
        let base = max(44, min((size.height - chrome - normalSub) / 1.06, size.height * 0.42, (size.width - 96) / widestEm))
        if tallSub {
            // Same total column height as the other modes, so the buttons never move:
            // the lap list takes room from the digits.
            let wantSub: CGFloat = compact ? 100 : 196
            let column = base * 1.06 + normalSub
            fs = max(44, min(base, (column - wantSub) / 1.06))
            subSlot = column - fs * 1.06
        } else {
            fs = base
            subSlot = normalSub
        }
    }
}

struct Stage: View {
    @EnvironmentObject var model: Model

    var body: some View {
        GeometryReader { g in
            Group {
                switch model.mode {
                case .clock: ClockFace(size: g.size)
                case .pomodoro: PomodoroStage(m: Metrics(g.size), width: g.size.width)
                case .timer: TimerStage(m: Metrics(g.size), width: g.size.width)
                case .stopwatch: StopwatchStage(m: Metrics(g.size, tallSub: !model.stopwatch.laps.isEmpty), width: g.size.width)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .id(model.mode)
            .transition(.opacity.combined(with: .scale(scale: 0.985)))
        }
    }
}

struct DigitWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct DigitWidthEnv: EnvironmentKey { static let defaultValue: CGFloat = 400 }
extension EnvironmentValues {
    var digitWidth: CGFloat {
        get { self[DigitWidthEnv.self] }
        set { self[DigitWidthEnv.self] = newValue }
    }
}

/// Top slot, digits, sub slot, then transport controls, as one centred column.
/// Everything under the digits sizes itself to the measured digit width.
struct StageColumn<Top: View, Digits: View, Sub: View, Controls: View>: View {
    let m: Metrics
    @ViewBuilder var top: Top
    @ViewBuilder var digits: Digits
    @ViewBuilder var sub: Sub
    @ViewBuilder var controls: Controls
    @EnvironmentObject var model: Model
    @State private var digitW: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            top
                .environment(\.digitWidth, digitW > 0 ? digitW * 0.9 : m.fs * 2.5)
                .frame(height: m.topSlot)
            digits
                .background(GeometryReader { g in Color.clear.preference(key: DigitWidthKey.self, value: g.size.width) })
                .frame(height: m.fs * 1.06)
                .onPreferenceChange(DigitWidthKey.self) { w in if abs(w - digitW) > 2 { digitW = w } }
            sub
                .environment(\.digitWidth, digitW > 0 ? digitW * 0.9 : m.fs * 2.5)
                .frame(height: m.subSlot, alignment: .top)
            Color.clear.frame(height: m.gap)
            controls.opacity(model.controlsHidden ? 0 : 1)
        }
    }
}

struct BigDigits: View {
    let text: String
    let size: CGFloat
    var color: Color = Theme.text
    var tabular = true

    var body: some View {
        // One text run, so the font's raised time-separator colon stays centred on the digits.
        Text(text)
            .font(Theme.digits(size))
            .monospacedDigit(tabular)
            .tracking(-size * 0.015)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
    }
}

extension Text {
    func monospacedDigit(_ on: Bool) -> Text { on ? self.monospacedDigit() : self }
}

struct ProgressTrack: View {
    let progress: Double
    let color: Color
    @Environment(\.digitWidth) private var width

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.14))
            Capsule().fill(color).frame(width: progress > 0 ? max(4, width * progress) : 0)
        }
        .frame(width: width, height: 4)
    }
}

private func blink(_ on: Bool, _ date: Date) -> Double {
    on && Int(date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 0.25 : 1
}

// MARK: Clock

struct ClockFace: View {
    @EnvironmentObject var prefs: Prefs
    let size: CGSize

    var body: some View {
        TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: Date().timeIntervalSinceReferenceDate.rounded(.down)), by: 1)) { ctx in
            let c = Calendar.current.dateComponents([.hour, .minute, .second], from: ctx.date)
            let h24 = c.hour ?? 0
            let h = prefs.uses24h ? h24 : (h24 % 12 == 0 ? 12 : h24 % 12)
            let hm = prefs.uses24h ? String(format: "%02d:%02d", h, c.minute ?? 0) : String(format: "%d:%02d", h, c.minute ?? 0)
            let extraEm: CGFloat = (prefs.showSeconds || !prefs.uses24h) ? 0.7 : 0
            let fs = min(size.height * 0.5, (size.width - 120) / (emWidth(hm) + extraEm))

            let side = prefs.showSeconds || !prefs.uses24h
            // AM/PM sits at the top of the digits, seconds on their baseline.
            let sideStack = VStack(alignment: .leading, spacing: 0) {
                if !prefs.uses24h {
                    Text(h24 < 12 ? "AM" : "PM")
                        .padding(.top, fs * 0.02)
                        .font(.system(size: fs * 0.13, weight: .light, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.6))
                }
                if prefs.showSeconds {
                    if !prefs.uses24h { Spacer(minLength: 0) }
                    Text(String(format: "%02d", c.second ?? 0))
                        .font(Theme.digits(fs * 0.26))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.6))
                }
            }
            .frame(height: prefs.showSeconds && !prefs.uses24h ? fs * 0.74 : nil, alignment: .top)
            VStack(spacing: fs * 0.015) {
                HStack(alignment: .lastTextBaseline, spacing: fs * 0.05) {
                    BigDigits(text: hm, size: fs, tabular: false)
                    if side { sideStack }
                }
                Text(ctx.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.system(size: max(17, fs * 0.07), weight: .regular, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .offset(y: -size.height * 0.06)
        }
    }
}

// MARK: Pomodoro

struct PomodoroStage: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    @EnvironmentObject var tasks: TaskStore
    let m: Metrics
    let width: CGFloat

    var body: some View {
        let ringing = model.alertMode == .pomodoro
        StageColumn(m: m) {
            PhaseChip(phase: model.phase, task: tasks.book.current)
        } digits: {
            TimelineView(.animation(minimumInterval: 0.2, paused: !(model.pomo.running || ringing))) { ctx in
                BigDigits(text: formatDuration(model.pomo.remaining(at: ctx.date)), size: m.fs)
                    .opacity(blink(ringing, ctx.date))
            }
        } sub: {
            VStack(spacing: m.compact ? 10 : 20) {
                TimelineView(.animation(minimumInterval: 0.5, paused: !model.pomo.running)) { ctx in
                    ProgressTrack(progress: model.pomo.progress(at: ctx.date), color: model.phase.color)
                }
                .frame(height: 4)
                HStack(spacing: 12) {
                    RoundDots(done: model.cycleDone, total: prefs.roundsBeforeLong, inFocus: model.phase == .focus)
                    Text(roundText)
                        .foregroundStyle(Theme.text2)
                    Text("·").foregroundStyle(Color.white.opacity(0.4))
                    Text("\(prefs.today) of \(prefs.dailyGoal) rounds today")
                        .foregroundStyle(prefs.today >= prefs.dailyGoal ? Theme.rest : Theme.text2)
                }
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .monospacedDigit()
            }
            .padding(.top, m.compact ? 4 : 8)
        } controls: {
            Transport(m: m, rightSymbol: "forward.end.fill", rightLabel: "Skip", rightHelp: "Skip to the next phase (S)") { model.skip() }
        }
    }

    private var roundText: String {
        let total = prefs.roundsBeforeLong
        switch model.phase {
        case .focus: return "Round \(min(model.cycleDone + 1, total)) of \(total)"
        case .shortBreak: return "Break after round \(model.cycleDone)"
        case .longBreak: return "Long break"
        }
    }
}

struct PhaseChip: View {
    let phase: Phase
    var task: TaskItem? = nil
    @Environment(\.digitWidth) private var digitWidth
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(phase.color).frame(width: 7, height: 7)
            HStack(spacing: 0) {
                Text(phase.title).fixedSize()
                // During focus the chip also names the current task: "Focus · Write report · 20 of 45 min".
                if phase == .focus, let task {
                    Text(" · \(task.title)").lineLimit(1).truncationMode(.tail)
                    Text(" · \(task.progressText())").fixedSize().monospacedDigit().opacity(0.8)
                }
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(phase.color)
        }
        .padding(.horizontal, 16)
        .frame(height: 34)
        .background(Capsule().fill(phase.color.opacity(0.13)))
        // Never wider than the digits; a long task name truncates.
        .frame(maxWidth: digitWidth)
    }
}

struct RoundDots: View {
    let done: Int
    let total: Int
    let inFocus: Bool

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(1, total), id: \.self) { i in
                Group {
                    if i < done {
                        Circle().fill(Theme.focus)
                    } else if i == done && inFocus {
                        Circle().strokeBorder(Theme.focus, lineWidth: 1.5)
                    } else {
                        Circle().fill(Color.white.opacity(0.16))
                    }
                }
                .frame(width: 8, height: 8)
            }
        }
        .help("Focus rounds before a long break")
    }
}

// MARK: Timer

struct TimerStage: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    @EnvironmentObject var tasks: TaskStore
    let m: Metrics
    let width: CGFloat
    @State private var editingLabel = false

    var body: some View {
        let ringing = model.alertMode == .timer
        let idle = model.timer.isFresh && !ringing
        let entering = model.timerEntry != nil
        StageColumn(m: m) {
            if let task = tasks.book.current {
                TaskPill(task: task)
            } else {
            Button { editingLabel = true } label: {
                HStack(spacing: 7) {
                    Image(systemName: prefs.timerLabel.isEmpty ? "plus" : "pencil")
                        .font(.system(size: 11, weight: .bold))
                    Text(prefs.timerLabel.isEmpty ? "Add label" : prefs.timerLabel)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(prefs.timerLabel.isEmpty ? Theme.text3 : Theme.text2)
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Capsule().fill(Theme.fill))
                .contentShape(Capsule())
            }
            .buttonStyle(PressStyle())
            .help("Name this timer")
            .popover(isPresented: $editingLabel, arrowEdge: .bottom) { LabelEditor(done: { editingLabel = false }) }
            }
        } digits: {
            TimelineView(.animation(minimumInterval: 0.2, paused: !(model.timer.running || ringing))) { ctx in
                let text = entering ? model.entryText : formatDuration(model.timer.remaining(at: ctx.date))
                BigDigits(text: text, size: m.fs, color: entering ? Theme.timer : Theme.text)
                    .opacity(blink(ringing, ctx.date))
            }
        } sub: {
            Group {
                if entering {
                    Text("Return to set  ·  Esc to cancel")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.text2)
                } else if idle {
                    VStack(spacing: m.compact ? 8 : 16) {
                        PresetsRow(compact: m.compact)
                        if !m.compact {
                            Text("Type digits to set any time  ·  ↑ ↓ to change by a minute")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.6))
                        }
                    }
                } else {
                    VStack(spacing: m.compact ? 10 : 20) {
                        TimelineView(.animation(minimumInterval: 0.5, paused: !model.timer.running)) { ctx in
                            ProgressTrack(progress: model.timer.progress(at: ctx.date), color: Theme.timer)
                        }
                        .frame(height: 4)
                        Text(model.timer.endDate.map { "Ends at \($0.formatted(date: .omitted, time: .shortened))" } ?? "Paused")
                            .font(.system(size: 14, weight: .regular, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Theme.text2)
                    }
                }
            }
            .padding(.top, m.compact ? 4 : 8)
        } controls: {
            Transport(m: m, rightSymbol: "plus", rightLabel: "+1 min", rightHelp: "Add one minute",
                      rightEnabled: !model.timer.isFresh) { model.addMinute() }
        }
    }
}

struct LabelEditor: View {
    @EnvironmentObject var prefs: Prefs
    let done: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            TextField("Label", text: $prefs.timerLabel, prompt: Text("Tea, Laundry, Stretch"))
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
                .onSubmit(done)
            Button("Done", action: done).keyboardShortcut(.defaultAction)
        }
        .padding(12)
    }
}

struct PresetsRow: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    var compact = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(compact ? Array(prefs.timerPresets.prefix(5)) : prefs.timerPresets, id: \.self) { s in
                let on = Int(model.timer.duration) == s
                Button { model.setTimer(seconds: s) } label: {
                    Text(presetTitle(s))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(on ? Theme.timer : Color.white.opacity(0.72))
                        .padding(.horizontal, 14)
                        .frame(minWidth: 58)
                        .frame(height: 32)
                        .background(Capsule().fill(on ? Theme.timer.opacity(0.18) : Color.white.opacity(0.07)))
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}

// MARK: Stopwatch

struct StopwatchStage: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var tasks: TaskStore
    let m: Metrics
    let width: CGFloat

    var body: some View {
        let sw = model.stopwatch
        StageColumn(m: m) {
            if let task = tasks.book.current {
                TaskPill(task: task)
            } else {
                Color.clear
            }
        } digits: {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !sw.running)) { ctx in
                let t = formatStopwatch(sw.elapsed(at: ctx.date))
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    BigDigits(text: t.main, size: m.fs)
                    Text(t.frac)
                        .font(Theme.digits(m.fs * 0.42))
                        .monospacedDigit()
                        .foregroundStyle(Theme.text2)
                }
            }
        } sub: {
            if sw.laps.isEmpty {
                Text(sw.running ? "Press L or the flag to mark a lap" : " ")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.text3)
                    .padding(.top, 14)
            } else {
                LapList(laps: sw.laps, compact: m.compact, height: m.subSlot - 12)
                    .padding(.top, 12)
            }
        } controls: {
            Transport(m: m, rightSymbol: "flag.fill", rightLabel: "Lap", rightHelp: "Mark a lap (L)",
                      rightEnabled: sw.running) { model.lap() }
        }
    }
}

struct LapList: View {
    @EnvironmentObject var model: Model
    @Environment(\.digitWidth) private var digitWidth
    let laps: [TimeInterval]
    let compact: Bool
    let height: CGFloat

    var body: some View {
        // Show whole rows only; fade the last one only when there are more below it.
        let rowH: CGFloat = 37
        let rows = max(1, Int((height - (compact ? 0 : 24)) / rowH))
        let overflow = laps.count + 1 > rows
        let best = laps.count >= 2 ? laps.min() : nil
        let worst = laps.count >= 2 ? laps.max() : nil
        VStack(spacing: 0) {
            if !compact {
                HStack {
                    Text("Lap")
                    Spacer()
                    Text("Split").frame(width: 110, alignment: .trailing)
                    Text("Total").frame(width: 110, alignment: .trailing)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.text3)
                .frame(height: 24)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    // Live lap is the only part that redraws every frame.
                    TimelineView(.animation(minimumInterval: 1.0 / 15, paused: !model.stopwatch.running)) { ctx in
                        let total = model.stopwatch.elapsed(at: ctx.date)
                        LapRow(name: "Lap \(laps.count + 1)", tag: nil, lap: total - laps.reduce(0, +), total: total,
                               color: Theme.text, tagColor: nil, nameColor: Theme.text)
                    }
                    ForEach(Array(laps.enumerated().reversed()), id: \.offset) { i, lap in
                        let isBest = lap == best, isWorst = lap == worst
                        LapRow(name: "Lap \(i + 1)", tag: isBest ? "Fastest" : (isWorst ? "Slowest" : nil),
                               lap: lap, total: laps[0...i].reduce(0, +),
                               color: isBest ? Theme.best : (isWorst ? Theme.worst : Theme.text2), tagColor: nil,
                               nameColor: Theme.text2)
                    }
                }
            }
            .scrollIndicators(.never)  // a reserved scroller would shift the columns off their headers
            .frame(height: CGFloat(rows) * rowH)
            // Only the last few points fade, as a hint that the list scrolls; rows keep full brightness.
            .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                         .init(color: .black, location: overflow ? 1 - 0.25 / CGFloat(rows) : 1),
                                         .init(color: .black.opacity(overflow ? 0.35 : 1), location: 1)],
                                 startPoint: .top, endPoint: .bottom))
        }
        .frame(width: min(460, max(420, digitWidth * 0.66)))
    }
}

struct LapRow: View {
    let name: String
    let tag: String?
    let lap: TimeInterval
    let total: TimeInterval
    let color: Color
    let tagColor: Color?
    let nameColor: Color

    var body: some View {
        let l = formatStopwatch(lap), t = formatStopwatch(total)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(name).foregroundStyle(nameColor).fixedSize()
                if let tag, let tc = tagColor {
                    Text(tag)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(tc)
                        .padding(.horizontal, 7)
                        .frame(height: 18)
                        .background(Capsule().fill(tc.opacity(0.15)))
                        .fixedSize()
                }
                Spacer()
                Text(l.main + l.frac).foregroundStyle(color).frame(width: 110, alignment: .trailing)
                Text(t.main + t.frac).foregroundStyle(Theme.text2).frame(width: 110, alignment: .trailing)
            }
            .font(.system(size: 15, weight: .regular, design: .rounded))
            .monospacedDigit()
            .frame(height: 36)
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
        }
    }
}

// MARK: - Transport

struct Transport: View {
    @EnvironmentObject var model: Model
    let m: Metrics
    let rightSymbol: String
    let rightLabel: String
    let rightHelp: String
    var rightEnabled = true
    let right: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: m.compact ? 26 : 36) {
            // Side buttons that can do nothing right now step out of the way.
            LabeledCircle(label: "Reset", height: m.primary, enabled: model.canReset) {
                CircleButton(symbol: "arrow.counterclockwise", size: m.side, help: "Reset (R)", enabled: model.canReset) { model.reset() }
            }
            .opacity(model.canReset ? 1 : 0)
            .allowsHitTesting(model.canReset)
            LabeledCircle(label: model.runningHere ? "Pause" : "Start", height: m.primary) {
                PrimaryButton(running: model.runningHere, color: model.accent, size: m.primary) { model.toggle() }
            }
            LabeledCircle(label: rightLabel, height: m.primary, enabled: rightEnabled) {
                CircleButton(symbol: rightSymbol, size: m.side, help: rightHelp, enabled: rightEnabled, action: right)
            }
            .opacity(rightEnabled ? 1 : 0)
            .allowsHitTesting(rightEnabled)
        }
        .animation(.easeOut(duration: 0.2), value: model.canReset)
        .animation(.easeOut(duration: 0.2), value: rightEnabled)
    }
}

struct LabeledCircle<Content: View>: View {
    let label: String
    let height: CGFloat
    var enabled = true
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 8) {
            content.frame(height: height)
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.white.opacity(enabled ? 0.65 : 0.32))
        }
        .frame(minWidth: 64)
    }
}

/// Small pills for modes that are running while you look at another one.
struct ElsewhereRow: View {
    @EnvironmentObject var model: Model

    var body: some View {
        let others = Mode.allCases.filter { $0 != model.mode && model.isRunning($0) }
        HStack(spacing: 10) {
            ForEach(others) { m in
                Button { model.select(m) } label: {
                    TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                        HStack(spacing: 7) {
                            Image(systemName: m.symbol).font(.system(size: 11, weight: .semibold))
                            Text(text(m, ctx.date)).monospacedDigit()
                        }
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.text2)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Capsule().fill(Color.white.opacity(0.07)))
                        .contentShape(Capsule())
                    }
                }
                .buttonStyle(PressStyle())
                .help("Go to \(m.title)")
            }
        }
        .frame(height: 28)
    }

    private func text(_ m: Mode, _ d: Date) -> String {
        switch m {
        case .pomodoro: "\(model.phase.title) \(formatDuration(model.pomo.remaining(at: d)))"
        case .timer: formatDuration(model.timer.remaining(at: d))
        case .stopwatch: formatDuration(model.stopwatch.elapsed(at: d), roundUp: false)
        case .clock: ""
        }
    }
}

// MARK: - Buttons

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.14), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let running: Bool
    let color: Color
    var size: CGFloat = 76
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(color)
                Circle().fill(Color.white.opacity(hover ? 0.14 : 0))
                Image(systemName: running ? "pause.fill" : "play.fill")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.85))
                    .offset(x: running ? 0 : size * 0.03)
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .help(running ? "Pause (Space)" : "Start (Space)")
    }
}

struct CircleButton: View {
    let symbol: String
    var size: CGFloat = 52
    var help: String = ""
    var enabled = true
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.32, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(width: size, height: size)
                .background(Circle().fill(hover && enabled ? Color.white.opacity(0.19) : Color.white.opacity(0.13)))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .onHover { hover = $0 }
        .help(help)
    }
}

struct IconButton: View {
    let symbol: String
    var help: String = ""
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(hover ? Theme.text : Color.white.opacity(0.62))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(hover ? 0.12 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .help(help)
    }
}
