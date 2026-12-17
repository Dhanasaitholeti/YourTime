import SwiftUI

struct SettingsPanel: View {
    @EnvironmentObject var model: Model
    @EnvironmentObject var prefs: Prefs
    @State private var presetsText = ""
    @FocusState private var presetsFocused: Bool
    @State private var confirmReset = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Settings")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                IconButton(symbol: "xmark", help: "Close (Esc)") { model.toggleSettings() }
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 6)

            Form {
                Section(header: header("Pomodoro")) {
                    minutes("Focus", $prefs.focusMin, 1...180)
                    minutes("Short break", $prefs.shortMin, 1...60)
                    minutes("Long break", $prefs.longMin, 1...90)
                    stepper("Long break every", "\(prefs.roundsBeforeLong) focus rounds", $prefs.roundsBeforeLong, 2...12)
                    Toggle("Start breaks automatically", isOn: $prefs.autoStartBreaks)
                    Toggle("Start focus automatically", isOn: $prefs.autoStartFocus)
                    stepper("Daily goal", "\(prefs.dailyGoal) sessions", $prefs.dailyGoal, 1...24)
                    LabeledContent("Done today") {
                        HStack(spacing: 10) {
                            Text("\(prefs.today)").monospacedDigit()
                            Button("Reset…") { confirmReset = true }
                                .controlSize(.small)
                                .tint(.gray)
                                .disabled(prefs.today == 0)
                                .confirmationDialog("Reset today's count?", isPresented: $confirmReset) {
                                    Button("Reset", role: .destructive) { prefs.resetToday() }
                                } message: {
                                    Text("This sets the number of focus rounds done today back to 0.")
                                }
                        }
                    }
                }

                Section {
                    LabeledContent("Presets") {
                        TextField("Presets", text: $presetsText, prompt: Text("1, 5, 10, 25"))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 190)
                            .focused($presetsFocused)
                    }
                        .onChange(of: presetsText) { _, v in applyPresets(v) }
                    Toggle("Repeat when finished", isOn: $prefs.timerRepeat)
                } header: {
                    header("Timer")
                } footer: {
                    Text("Presets are minutes, separated by commas. In Timer you can also type digits to set any time.")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.6))
                }

                Section(header: header("Sound")) {
                    Picker("Alert sound", selection: $prefs.sound) {
                        ForEach(Sounds.all, id: \.self) { Text($0).tag($0) }
                    }
                    .tint(Color.white.opacity(0.85))
                    .onChange(of: prefs.sound) { _, _ in model.previewSound() }
                    LabeledContent("Volume") {
                        HStack(spacing: 8) {
                            Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                            Slider(value: $prefs.volume, in: 0...1) { editing in
                                if !editing { model.previewSound() }
                            }
                            Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                        }
                    }
                    stepper("Repeat alert", prefs.soundRepeats == 1 ? "Once" : "\(prefs.soundRepeats) times", $prefs.soundRepeats, 1...10)
                }

                Section(header: header("Clock")) {
                    Picker("Time format", selection: $prefs.clockFormat) {
                        Text("System").tag(0)
                        Text("12-hour").tag(1)
                        Text("24-hour").tag(2)
                    }
                    .tint(Color.white.opacity(0.85))
                    Toggle("Show seconds", isOn: $prefs.showSeconds)
                }

                Section(header: header("General")) {
                    Toggle("Open in full screen", isOn: $prefs.openFullscreen)
                    Toggle("Hide controls while running", isOn: $prefs.autoHide)
                    Toggle("Keep display awake while running", isOn: $prefs.keepAwake)
                    Toggle("Show time in menu bar", isOn: $prefs.menuBarTime)
                    Toggle("Notify when time is up", isOn: $prefs.notifications)
                        .onChange(of: prefs.notifications) { _, on in if on { Notifier.requestAuth() } }
                }

                Section(header: header("Keyboard")) {
                    shortcut("Start or pause", "Space")
                    shortcut("Reset", "R")
                    shortcut("Skip phase", "S")
                    shortcut("Lap", "L")
                    shortcut("Switch mode", "⌘1 to ⌘4")
                    shortcut("Full screen", "F")
                }
            }
            .formStyle(.grouped)
            .toggleStyle(.switch)
            .controlSize(.regular)
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, 28, for: .scrollContent)
            .overlay(alignment: .bottom) {
                // Fade at the bottom says the list continues.
                LinearGradient(colors: [Theme.panel.opacity(0), Theme.panel], startPoint: .top, endPoint: .bottom)
                    .frame(height: 28)
                    .allowsHitTesting(false)
            }
        }
        .background(Theme.panel.opacity(0.85))
        .background(.ultraThickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
        .shadow(color: .black.opacity(0.45), radius: 24, x: -6)
        .padding(10)
        .onAppear {
            presetsText = prefs.timerPresets.map { String($0 / 60) }.joined(separator: ", ")
            DispatchQueue.main.async { presetsFocused = false; model.window?.makeFirstResponder(nil) }
        }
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
