# Brief: YourTime

Target: make YourTime (minimal fullscreen Mac clock, Pomodoro, timer, stopwatch) feel fast, polished and professional, with real configuration. Stack: SwiftUI + AppKit, built with swiftc (no Xcode project).
References: none. The first screenshots the user approves become the reference for later rounds.
Bar (UI rubric, critic median out of 10): layout 9, typography 9, color 9, polish and detail 9, clarity 9. Measured: mode switch reacts to a click with no added delay (target under 50 ms from mouse up to new mode drawn).
Calibration offset: none yet.
Rules: built-in macOS system sounds only, nothing downloaded. Default slop ban list (no eyebrow labels, no monospace uppercase text, no purple, no beige, no 01/02/03 counters, no glowing orbs, no shockwave rings, no decorative particles, no em dashes). Must include: instant clicks, settings (Timer, Pomodoro, Stopwatch laps, General), saved between launches.
Time: hard cap 3h. Started: 2026-12-17 20:51 IST. Cap at 23:51 IST.
Usage: 5h window, about 20% per hour, never 100%.
Hardware: user's Mac (Apple silicon). Keep redraw cheap: only the time text redraws per frame.
Deliverable: rebuilt YourTime.app replacing /Applications/YourTime.app, screenshots after each round.
Permissions: download no, push no, publish no. May quit and replace /Applications/YourTime.app. App may post notifications.
User's words: "the app is a bit slower. Like when I click on different options, it's moving after a certain time period, and also it's very bland. we don't have much options to configure the timer, and also the Pomodoro is like very basic, and we don't have options. Just make it like much better, professional."
Defaults accepted for the feature list: Timer (h/m/s entry, editable presets, label, repeat), Pomodoro (custom focus/short/long, rounds before long break, auto-start breaks and focus, daily goal and today count, end sound and volume), Stopwatch laps, General (settings via Cmd+comma, 12/24h, show seconds, open fullscreen, keep screen awake, menu bar time, notifications).
