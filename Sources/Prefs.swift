import SwiftUI
import AppKit

/// User settings, saved to UserDefaults on every change.
final class Prefs: ObservableObject {
    private let d: UserDefaults

    // Pomodoro
    @Published var focusMin: Int { didSet { d.set(focusMin, forKey: "focusMin") } }
    @Published var shortMin: Int { didSet { d.set(shortMin, forKey: "shortMin") } }
    @Published var longMin: Int { didSet { d.set(longMin, forKey: "longMin") } }
    @Published var roundsBeforeLong: Int { didSet { d.set(roundsBeforeLong, forKey: "roundsBeforeLong") } }
    @Published var autoStartBreaks: Bool { didSet { d.set(autoStartBreaks, forKey: "autoStartBreaks") } }
    @Published var autoStartFocus: Bool { didSet { d.set(autoStartFocus, forKey: "autoStartFocus") } }
    @Published var dailyGoal: Int { didSet { d.set(dailyGoal, forKey: "dailyGoal") } }
    @Published var todayCount: Int { didSet { d.set(todayCount, forKey: "todayCount") } }
    @Published var todayKey: String { didSet { d.set(todayKey, forKey: "todayKey") } }

    // Timer
    @Published var timerPresets: [Int] { didSet { d.set(timerPresets, forKey: "timerPresets") } } // seconds
    @Published var lastTimer: Int { didSet { d.set(lastTimer, forKey: "lastTimer") } }
    @Published var timerLabel: String { didSet { d.set(timerLabel, forKey: "timerLabel") } }
    @Published var timerRepeat: Bool { didSet { d.set(timerRepeat, forKey: "timerRepeat") } }

    // Sound
    @Published var sound: String { didSet { d.set(sound, forKey: "sound") } }
    @Published var volume: Double { didSet { d.set(volume, forKey: "volume") } }
    @Published var soundRepeats: Int { didSet { d.set(soundRepeats, forKey: "soundRepeats") } }

    // Clock + general
    @Published var clockFormat: Int { didSet { d.set(clockFormat, forKey: "clockFormat") } } // 0 system, 1 12h, 2 24h
    @Published var showSeconds: Bool { didSet { d.set(showSeconds, forKey: "showSeconds") } }
    @Published var openFullscreen: Bool { didSet { d.set(openFullscreen, forKey: "openFullscreen") } }
    @Published var keepAwake: Bool { didSet { d.set(keepAwake, forKey: "keepAwake") } }
    @Published var menuBarTime: Bool { didSet { d.set(menuBarTime, forKey: "menuBarTime") } }
    @Published var notifications: Bool { didSet { d.set(notifications, forKey: "notifications") } }
    @Published var autoHide: Bool { didSet { d.set(autoHide, forKey: "autoHide") } }

    init(defaults: UserDefaults = .standard) {
        d = defaults
        func int(_ k: String, _ v: Int) -> Int { defaults.object(forKey: k) as? Int ?? v }
        func bool(_ k: String, _ v: Bool) -> Bool { defaults.object(forKey: k) as? Bool ?? v }
        func str(_ k: String, _ v: String) -> String { defaults.string(forKey: k) ?? v }

        focusMin = int("focusMin", 25)
        shortMin = int("shortMin", 5)
        longMin = int("longMin", 15)
        roundsBeforeLong = int("roundsBeforeLong", 4)
        autoStartBreaks = bool("autoStartBreaks", true)
        autoStartFocus = bool("autoStartFocus", false)
        dailyGoal = int("dailyGoal", 8)
        todayCount = int("todayCount", 0)
        todayKey = str("todayKey", "")

        timerPresets = (defaults.array(forKey: "timerPresets") as? [Int]) ?? [60, 180, 300, 600, 900, 1500, 2700, 3600]
        lastTimer = int("lastTimer", 300)
        timerLabel = str("timerLabel", "")
        timerRepeat = bool("timerRepeat", false)

        let s = str("sound", "Glass")
        sound = Sounds.all.contains(s) ? s : (Sounds.all.first ?? "Glass")
        volume = defaults.object(forKey: "volume") as? Double ?? 0.8
        soundRepeats = int("soundRepeats", 3)

        clockFormat = int("clockFormat", 0)
        showSeconds = bool("showSeconds", false)
        openFullscreen = bool("openFullscreen", true)
        keepAwake = bool("keepAwake", true)
        menuBarTime = bool("menuBarTime", true)
        notifications = bool("notifications", true)
        autoHide = bool("autoHide", true)
    }

    static func dayKey(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }

    var today: Int { todayKey == Prefs.dayKey() ? todayCount : 0 }

    func addToday() {
        let k = Prefs.dayKey()
        if todayKey != k { todayKey = k; todayCount = 0 }
        todayCount += 1
    }

    func resetToday() { todayKey = Prefs.dayKey(); todayCount = 0 }

    var uses24h: Bool {
        switch clockFormat {
        case 1: return false
        case 2: return true
        default:
            let f = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "H"
            return !f.contains("a")
        }
    }
}

enum Sounds {
    static let dir = "/System/Library/Sounds"
    static let all: [String] = {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []
        return files.filter { $0.hasSuffix(".aiff") }.map { String($0.dropLast(5)) }.sorted()
    }()
}

/// Plays the alert sound a number of times; can be stopped.
final class Chime {
    private var current: NSSound?
    private var left = 0
    private var next: DispatchWorkItem?

    func play(_ name: String, volume: Double, times: Int) {
        stop()
        left = max(1, times)
        playOne(name, volume)
    }

    private func playOne(_ name: String, _ volume: Double) {
        guard left > 0,
              let s = NSSound(contentsOfFile: "\(Sounds.dir)/\(name).aiff", byReference: true) else { return }
        left -= 1
        s.volume = Float(volume)
        s.play()
        current = s
        guard left > 0 else { return }
        let w = DispatchWorkItem { [weak self] in self?.playOne(name, volume) }
        next = w
        DispatchQueue.main.asyncAfter(deadline: .now() + s.duration + 0.35, execute: w)
    }

    func stop() {
        next?.cancel()
        next = nil
        current?.stop()
        left = 0
    }
}
