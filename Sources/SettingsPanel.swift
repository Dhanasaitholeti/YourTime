import SwiftUI
import AppKit

struct SettingsPanel: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    @State private var presetsText = ""
    @FocusState private var presetsFocused: Bool
    @State private var confirmReset = false

    var body: some View {
        TabView {
            pane {
                Section {
                    Picker("Time format", selection: $prefs.clockFormat) {
                        Text("System").tag(0)
                        Text("12-hour").tag(1)
                        Text("24-hour").tag(2)
                    }
                    Toggle("Show seconds", isOn: $prefs.showSeconds)
                }
                Section {
                    Toggle("Open in full screen", isOn: $prefs.openFullscreen)
                    Toggle("Auto-hide controls", isOn: $prefs.autoHide)
                } footer: {
                    Text("Controls fade after 3 seconds without mouse movement, and return when you move the mouse.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Toggle("Keep display awake while running", isOn: $prefs.keepAwake)
                    Toggle("Show time in menu bar", isOn: $prefs.menuBarTime)
                }
            }
            .tabItem { Label("General", systemImage: "gearshape") }

            pane {
                Section {
                    minutes("Focus", $prefs.focusMin, 1...180)
                    minutes("Short break", $prefs.shortMin, 1...60)
                    minutes("Long break", $prefs.longMin, 1...90)
                    stepper("Long break every", "\(prefs.roundsBeforeLong) focus rounds", $prefs.roundsBeforeLong, 2...12)
                }
                Section {
                    Toggle("Start breaks automatically", isOn: $prefs.autoStartBreaks)
                    Toggle("Start focus automatically", isOn: $prefs.autoStartFocus)
                }
                Section {
                    stepper("Daily goal", "\(prefs.dailyGoal) focus rounds", $prefs.dailyGoal, 1...24)
                    LabeledContent("Done today") {
                        HStack(spacing: 10) {
                            Text("\(prefs.today)").monospacedDigit()
                            Button("Reset…") { confirmReset = true }
                                .controlSize(.small)
                                .disabled(prefs.today == 0)
                                .confirmationDialog("Reset today's count?", isPresented: $confirmReset) {
                                    Button("Reset", role: .destructive) { prefs.resetToday() }
                                } message: {
                                    Text("This sets the number of focus rounds done today back to 0.")
                                }
                        }
                    }
                }
            }
            .tabItem { Label("Pomodoro", systemImage: "target") }

            pane {
                Section {
                    LabeledContent("Presets") {
                        TextField("Presets", text: $presetsText, prompt: Text("1, 5, 10, 25"))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 200)
                            .focused($presetsFocused)
                    }
                    .onChange(of: presetsText) { _, v in applyPresets(v) }
                    Toggle("Repeat when finished", isOn: $prefs.timerRepeat)
                } footer: {
                    Text("Presets are minutes, separated by commas. You can also type digits in Timer to set any time.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .tabItem { Label("Timer", systemImage: "hourglass") }

            pane {
                Section {
                    Picker("Alert sound", selection: $prefs.sound) {
                        ForEach(Sounds.all, id: \.self) { Text($0).tag($0) }
                    }
                    .onChange(of: prefs.sound) { _, _ in model.previewSound() }
                    LabeledContent("Volume") {
                        HStack(spacing: 8) {
                            Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                            Slider(value: $prefs.volume, in: 0...1) { editing in
                                if !editing { model.previewSound() }
                            }
                            Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                        }
                        .frame(width: 220)
                    }
                    stepper("Repeat alert", prefs.soundRepeats == 1 ? "Once" : "\(prefs.soundRepeats) times", $prefs.soundRepeats, 1...10)
                }
                Section {
                    Toggle("Notify when time is up", isOn: $prefs.notifications)
                        .onChange(of: prefs.notifications) { _, on in if on { Notifier.requestAuth() } }
                }
            }
            .tabItem { Label("Sound", systemImage: "speaker.wave.2") }

            pane {
                Section {
                    shortcut("Start or pause", "Space")
                    shortcut("Reset", "R")
                    shortcut("Skip phase", "S")
                    shortcut("Lap", "L")
                    shortcut("Type a timer", "0 to 9")
                    shortcut("Change timer by a minute", "↑ ↓")
                    shortcut("Switch mode", "⌘1 to ⌘4")
                    shortcut("Full screen", "F")
                }
            }
            .tabItem { Label("Keyboard", systemImage: "keyboard") }
        }
        .frame(width: 500)
        .background(SettingsWindowSetup())
        .onAppear {
            presetsText = prefs.timerPresets.map { String($0 / 60) }.joined(separator: ", ")
            DispatchQueue.main.async { presetsFocused = false; model.window?.makeFirstResponder(nil) }
        }
    }

    /// One settings pane: a grouped form sized to its content.
    private func pane<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        Form { content() }
            .formStyle(.grouped)
            .toggleStyle(.switch)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func header(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.55))
    }

    private func minutes(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        stepper(title, "\(value.wrappedValue) min", value, range)
    }

    private func stepper(_ title: String, _ shown: String, _ value: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Text(shown).monospacedDigit().foregroundStyle(.secondary)
                Stepper(title, value: value, in: range).labelsHidden()
            }
        }
    }

    private func shortcut(_ title: String, _ keys: String) -> some View {
        LabeledContent(title) {
            Text(keys)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Theme.fill))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.stroke))
        }
    }

    private func applyPresets(_ text: String) {
        let mins = text.split(whereSeparator: { $0 == "," || $0 == " " })
            .compactMap { Int($0) }
            .filter { (1...5999).contains($0) }
        let unique = Array(Set(mins)).sorted().prefix(8).map { $0 * 60 }
        if !unique.isEmpty && unique != prefs.timerPresets { prefs.timerPresets = unique }
    }
}

/// Lets the Settings window appear over the fullscreen clock instead of switching Spaces.
struct SettingsWindowSetup: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let w = window else { return }
            w.collectionBehavior.insert(.fullScreenAuxiliary)
        }
    }
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
