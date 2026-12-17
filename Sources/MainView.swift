import SwiftUI
import AppKit

struct MainView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        ZStack {
            Backdrop(accent: model.accent)
            WindowSetup().frame(width: 0, height: 0)

            VStack(spacing: 0) {
                TopBar()
                    .frame(height: 72)
                    .opacity(model.controlsHidden ? 0 : 1)
                CenterStage()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                BottomBar()
                    .opacity(model.controlsHidden ? 0 : 1)
            }

            if model.showSettings {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { model.toggleSettings() }
                    .transition(.opacity)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    SettingsPanel()
                        .frame(width: 400)
                        .transition(.move(edge: .trailing))
                }
                .ignoresSafeArea()
            }
        }
        .foregroundStyle(Theme.text)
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

struct Backdrop: View {
    let accent: Color
    var body: some View {
        ZStack {
            Theme.bg
            LinearGradient(stops: [.init(color: accent.opacity(0), location: 0),
                                   .init(color: accent.opacity(0.025), location: 0.45),
                                   .init(color: accent.opacity(0.07), location: 1)],
                           startPoint: UnitPoint(x: 0.5, y: 0.25), endPoint: .bottom)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.5), value: accent)
    }
}

// MARK: - Top bar

struct TopBar: View {
    @EnvironmentObject var model: Model

    var body: some View {
        HStack {
            Color.clear.frame(width: 120, height: 1)
            Spacer(minLength: 12)
            ModeSwitcher()
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                IconButton(symbol: "gearshape", help: "Settings (⌘,)") { model.toggleSettings() }
                IconButton(symbol: model.isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                           help: "Full screen (F)") { model.toggleFullscreen() }
            }
            .frame(width: 120, alignment: .trailing)
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
    }
}

struct ModeSwitcher: View {
    @EnvironmentObject var model: Model
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases) { m in
                let on = model.mode == m
                Button { model.select(m) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: m.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(on ? model.accent : Theme.text3)
                        Text(m.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(on ? Theme.text : Theme.text2)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background {
                        if on {
                            Capsule().fill(Color.white.opacity(0.11))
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
                            Color.clear.onAppear { model.modeFrames[m] = g.frame(in: .global) }
                        }
                    }
                }
            }
        }
        .padding(4)
        .background(Capsule().fill(Theme.fill))
        .overlay(Capsule().strokeBorder(Theme.stroke))
    }
}

// MARK: - Center

struct CenterStage: View {
    @EnvironmentObject var model: Model

    var body: some View {
        GeometryReader { g in
            Group {
                switch model.mode {
                case .clock: ClockFace(size: g.size)
                case .pomodoro: PomodoroFace(size: g.size)
                case .timer: TimerFace(size: g.size)
                case .stopwatch: StopwatchFace(size: g.size)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .id(model.mode)
            .transition(.opacity.combined(with: .scale(scale: 0.985)))
        }
    }
}

/// Font size that fits `text` in the area, capped by a share of the height.
func fitSize(_ text: String, in s: CGSize, heightShare: CGFloat) -> CGFloat {
    min(s.height * heightShare, (s.width - 96) / max(1, emWidth(text)))
}

struct BigDigits: View {
    let text: String
    let size: CGFloat
    var color: Color = Theme.text
    var animate = true

    var body: some View {
        Text(text)
            .font(Theme.digits(size))
            .monospacedDigit()
            .tracking(-size * 0.015)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
    }
}

struct ProgressTrack: View {
    let progress: Double
    let color: Color
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.08))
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
            let extraEm: CGFloat = (prefs.showSeconds ? 0.6 : 0) + (prefs.uses24h ? 0 : 0.55)
            let fs = min(size.height * 0.46, (size.width - 120) / (emWidth(hm) + extraEm))

            VStack(spacing: fs * 0.1) {
                HStack(alignment: .firstTextBaseline, spacing: fs * 0.06) {
                    BigDigits(text: hm, size: fs)
                    if prefs.showSeconds || !prefs.uses24h {
                        VStack(alignment: .leading, spacing: fs * 0.02) {
                            if !prefs.uses24h {
                                Text(h24 < 12 ? "AM" : "PM")
                                    .font(.system(size: fs * 0.13, weight: .medium, design: .rounded))
                                    .foregroundStyle(Theme.text2)
                            }
                            if prefs.showSeconds {
                                Text(String(format: "%02d", c.second ?? 0))
                                    .font(Theme.digits(fs * 0.26))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.text3)
                            }
                        }
                    }
                }
                Text(ctx.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.system(size: max(15, fs * 0.075), weight: .regular, design: .rounded))
                    .foregroundStyle(Theme.text2)
            }
        }
    }
}

// MARK: Pomodoro

struct PomodoroFace: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    let size: CGSize

    var body: some View {
        let ringing = model.alertMode == .pomodoro
        TimelineView(.animation(minimumInterval: 0.2, paused: !(model.pomo.running || ringing))) { ctx in
            let text = formatDuration(model.pomo.remaining(at: ctx.date))
            let fs = fitSize("00:00", in: size, heightShare: 0.40)
            VStack(spacing: 0) {
                PhaseChip(phase: model.phase)
                    .padding(.bottom, fs * 0.08)
                BigDigits(text: text, size: fs)
                    .opacity(blink(ringing, ctx.date))
                ProgressTrack(progress: model.pomo.progress(at: ctx.date), color: model.phase.color,
                              width: min(size.width * 0.5, fs * 2.6))
                    .padding(.top, fs * 0.06)
                HStack(spacing: 18) {
                    RoundDots(done: model.cycleDone, total: prefs.roundsBeforeLong,
                              inFocus: model.phase == .focus)
                    Text("\(prefs.today) of \(prefs.dailyGoal) today")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(prefs.today >= prefs.dailyGoal ? Theme.rest : Theme.text2)
                        .monospacedDigit()
                }
                .padding(.top, 26)
            }
        }
    }
}

struct PhaseChip: View {
    let phase: Phase
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(phase.color).frame(width: 8, height: 8)
            Text(phase.title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
        }
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background(Capsule().fill(phase.color.opacity(0.14)))
        .overlay(Capsule().strokeBorder(phase.color.opacity(0.25)))
    }
}

struct RoundDots: View {
    let done: Int
    let total: Int
    let inFocus: Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<max(1, total), id: \.self) { i in
                if i < done {
                    Circle().fill(Theme.focus)
                } else if i == done && inFocus {
                    Circle().strokeBorder(Theme.focus, lineWidth: 1.5)
                } else {
                    Circle().fill(Color.white.opacity(0.14))
                }
            }
            .frame(width: 9, height: 9)
        }
        .help("\(done) of \(total) focus sessions before a long break")
    }
}

// MARK: Timer

struct TimerFace: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    let size: CGSize
    @State private var editingLabel = false

    var body: some View {
        let ringing = model.alertMode == .timer
        let idle = model.timer.isFresh && !ringing
        TimelineView(.animation(minimumInterval: 0.2, paused: !(model.timer.running || ringing))) { ctx in
            let entering = model.timerEntry != nil
            let text = entering ? model.entryText : formatDuration(model.timer.remaining(at: ctx.date))
            let fs = fitSize(text.count > 5 ? "0:00:00" : "00:00", in: size, heightShare: 0.38)
            VStack(spacing: 0) {
                Button { editingLabel = true } label: {
                    HStack(spacing: 6) {
                        if prefs.timerLabel.isEmpty {
                            Image(systemName: "pencil").font(.system(size: 12, weight: .semibold))
                        }
                        Text(prefs.timerLabel.isEmpty ? "Add label" : prefs.timerLabel)
                            .font(.system(size: 18, weight: .medium, design: .rounded))
                    }
                    .foregroundStyle(prefs.timerLabel.isEmpty ? Theme.text3 : Theme.text2)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .popover(isPresented: $editingLabel, arrowEdge: .bottom) { LabelEditor(done: { editingLabel = false }) }
                .padding(.bottom, fs * 0.04)

                BigDigits(text: text, size: fs, color: entering ? Theme.timer : Theme.text, animate: !entering)
                    .opacity(blink(ringing, ctx.date))

                ProgressTrack(progress: model.timer.progress(at: ctx.date), color: Theme.timer,
                              width: min(size.width * 0.5, fs * 2.6))
                    .padding(.top, fs * 0.06)
                    .opacity(idle || entering ? 0 : 1)

                Group {
                    if entering {
                        Text("Return to set  ·  Esc to cancel")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.text3)
                            .frame(height: 34)
                    } else if idle {
                        VStack(spacing: 14) {
                            PresetsRow()
                            Text("Type digits for any time  ·  ↑ ↓ adjust by a minute")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.text3)
                        }
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
                .padding(.top, 24)
            }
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

    var body: some View {
        HStack(spacing: 8) {
            ForEach(prefs.timerPresets, id: \.self) { s in
                let on = Int(model.timer.duration) == s
                Button { model.setTimer(seconds: s) } label: {
                    Text(presetTitle(s))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(on ? Theme.timer : Theme.text2)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(on ? Theme.timer.opacity(0.14) : Theme.fill))
                        .overlay(Capsule().strokeBorder(on ? Theme.timer.opacity(0.35) : Theme.stroke))
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
        .frame(height: 34)
        .help("Or type digits to set any time, and use ↑ ↓ to adjust by a minute")
    }
}

// MARK: Stopwatch

struct StopwatchFace: View {
    @EnvironmentObject var model: Model
    let size: CGSize

    var body: some View {
        let sw = model.stopwatch
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !sw.running)) { ctx in
            let e = sw.elapsed(at: ctx.date)
            let t = formatStopwatch(e)
            let hasLaps = !sw.laps.isEmpty
            let fs = min(size.height * (hasLaps ? 0.27 : 0.40), (size.width - 120) / (emWidth(t.main) + 0.62 * 2 * 0.5 + 0.2))
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    BigDigits(text: t.main, size: fs, animate: false)
                    Text(t.frac)
                        .font(Theme.digits(fs * 0.5))
                        .monospacedDigit()
                        .foregroundStyle(Theme.text3)
                }
                if hasLaps {
                    LapList(laps: sw.laps, current: e - sw.laps.reduce(0, +), total: e)
                        .frame(width: min(560, size.width * 0.7), height: min(260, size.height * 0.42))
                        .padding(.top, 20)
                }
            }
        }
    }
}

struct LapList: View {
    let laps: [TimeInterval]
    let current: TimeInterval
    let total: TimeInterval

    var body: some View {
        let best = laps.count >= 2 ? laps.min() : nil
        let worst = laps.count >= 2 ? laps.max() : nil
        ScrollView {
            LazyVStack(spacing: 0) {
                row("Lap \(laps.count + 1)", current, total, color: Theme.text2)
                ForEach(Array(laps.enumerated().reversed()), id: \.offset) { i, lap in
                    let upTo = laps[0...i].reduce(0, +)
                    let c: Color = lap == best ? Theme.best : (lap == worst ? Theme.worst : Theme.text)
                    row("Lap \(i + 1)", lap, upTo, color: c)
                }
            }
        }
        .scrollIndicators(.never)
        .mask(LinearGradient(colors: [.black, .black, .black.opacity(0)], startPoint: .top, endPoint: .bottom))
    }

    private func row(_ name: String, _ lap: TimeInterval, _ upTo: TimeInterval, color: Color) -> some View {
        let l = formatStopwatch(lap), u = formatStopwatch(upTo)
        return VStack(spacing: 0) {
            HStack {
                Text(name).foregroundStyle(Theme.text2)
                Spacer()
                Text(l.main + l.frac).foregroundStyle(color)
                Text(u.main + u.frac).foregroundStyle(Theme.text3).frame(width: 120, alignment: .trailing)
            }
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .monospacedDigit()
            .frame(height: 40)
            Rectangle().fill(Theme.stroke).frame(height: 1)
        }
    }
}

// MARK: - Bottom bar

struct BottomBar: View {
    @EnvironmentObject var model: Model

    var body: some View {
        VStack(spacing: 18) {
            ElsewhereRow()
            if model.mode != .clock {
                HStack(spacing: 30) {
                    CircleButton(symbol: "arrow.counterclockwise", help: "Reset (R)", enabled: model.canReset) { model.reset() }
                    PrimaryButton(running: model.runningHere, color: model.accent) { model.toggle() }
                    switch model.mode {
                    case .pomodoro:
                        CircleButton(symbol: "forward.end.fill", help: "Skip to next phase (S)") { model.skip() }
                    case .stopwatch:
                        CircleButton(symbol: "flag.fill", help: "Lap (L)", enabled: model.stopwatch.running) { model.lap() }
                    default:
                        CircleButton(symbol: "plus", help: "Add one minute") { model.addMinute() }
                    }
                }
            } else {
                Color.clear.frame(height: 76)
            }
        }
        .padding(.bottom, 40)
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
                        .background(Capsule().fill(Theme.fill))
                        .overlay(Capsule().strokeBorder(Theme.stroke))
                        .contentShape(Capsule())
                    }
                }
                .buttonStyle(PressStyle())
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
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(color)
                Circle().fill(Color.white.opacity(hover ? 0.12 : 0))
                Image(systemName: running ? "pause.fill" : "play.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.82))
                    .offset(x: running ? 0 : 2)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 76, height: 76)
            .shadow(color: color.opacity(0.28), radius: 14, y: 4)
            .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .help(running ? "Pause (Space)" : "Start (Space)")
        .animation(.easeInOut(duration: 0.4), value: color)
    }
}

struct CircleButton: View {
    let symbol: String
    var help: String = ""
    var enabled = true
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 54, height: 54)
                .background(Circle().fill(hover && enabled ? Theme.fillHover : Theme.fill))
                .overlay(Circle().strokeBorder(Theme.stroke))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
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
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(hover ? Theme.text : Theme.text2)
                .frame(width: 34, height: 34)
                .background(Circle().fill(hover ? Theme.fillHover : Theme.fill))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .onHover { hover = $0 }
        .help(help)
    }
}
