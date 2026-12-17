# Cook ledger: YourTime


Started: 2026-12-17 20:51 IST
Time: floor none | cap 3h (23:51 IST)
Bar (out of 10): layout 9 | typography 9 | color 9 | polish 9 | clarity 9 | click latency under 50 ms (measured)
Calibration offset: none yet
Usage: 5h window, about 20% per hour, never 100%
Gate: screenshots approved no | final install not done
Best so far: none yet

## Decisions

Made without asking, one line each.
- 20:52 No references; judge on UI rubric out of 10, because user accepted defaults and gave none.
- 20:52 Lag cause: root view had a double-click gesture, so SwiftUI delays every single click to wait for a possible second click. Remove it; fullscreen via F key and a button.
- 20:52 Redraw cost: old model published `now` 20 times a second, redrawing the whole tree. Switch to date-based state and TimelineView for the time text only.
- 20:52 Mode switching moves to Cmd+1..4 so plain digits can type a timer duration.
- 20:52 Settings live in an in-window side panel (works in fullscreen) and open with Cmd+comma.

## User feedback inbox

Exact words. Close an item only when a still or clip proves it.
- 20:51 "when I click on different options, it's moving after a certain time period" | round 1 | done, proof: cook/measure/r01-latency.txt (0.3 to 2.4 ms vs 351 to 356 ms)
- 20:51 "it's very bland" | round 1 | open
- 20:51 "we don't have much options to configure the timer" | round 1 | open
- 20:51 "the Pomodoro is like very basic, and we don't have options" | round 1 | open

---

## Round 01

Time: 20:51 to 21:13 | total elapsed 0.4h
Usage: not readable
Focus: user feedback (lag, bland, no timer options, basic Pomodoro), because all four inbox items open.

Changes:
- Rewrote app into Sources/ (Theme, Prefs, Model, App, MainView, SettingsPanel). Date-based countdowns, TimelineView only around digits.
- Removed root double-click gesture (the lag). Mode switch on Cmd+1..4, digits type timer duration.
- New look: near-black, accent per mode (focus orange, break mint, timer amber, stopwatch blue), segmented mode switcher, circular transport buttons, progress track, round dots, today count.
- Settings side panel: Pomodoro durations, long break interval, auto-start breaks/focus, daily goal, timer presets, repeat, label, sound picker, volume, repeat count, clock format, seconds, fullscreen, auto-hide, keep awake, menu bar time, notifications, shortcut list.
- Stopwatch laps with best/worst. Menu bar extra with remaining time. Other running modes shown as pills.
- Harness: `--shot SNN --out`, `--latency-test`, `--cpu`, `cook/shoot.sh`.
- Found and fixed: menu bar binding feedback loop (infinite update when menu bar item off). Found and fixed: numericText digit transition blurs 400pt glyphs on CPU.

Stills: `cook/stills/r01/` (taken before the settings row fix, gradient fix, timer hint and blur removal)

Scores, eyeballed: critic median of 2 (opus + sonnet), out of 10, no calibration yet

| Shot | Layout | Type | Color | Polish | Clarity |
|---|---|---|---|---|---|
| S01 | 7.4 | 7.6 | 6.5 | 7.0 | 7.6 |
| S02 | 7.5 | 7.4 | 7.6 | 7.3 | 7.3 |
| S03 | 7.3 | 7.3 | 7.2 | 6.9 | 6.4 |
| S04 | 7.1 | 7.8 | 7.4 | 7.2 | 7.2 |
| S05 | 6.3 | 6.5 | 6.8 | 6.0 | 6.6 |
| S06 | 6.8 | 7.1 | 7.2 | 6.7 | 7.4 |

Own score (logged, never decides): about 7.5

Measured (command and result):
- Click to mode switch, synthetic clicks (`--latency-test`): current 0.3 to 2.4 ms. Same build with old double-click gesture: 351 to 356 ms. File: cook/measure/r01-latency*.txt
- CPU, share of one core over 10 s (`--cpu`): before blur fix S01 0.4%, S02 56.4%, S04 15.7%. After: S01 0.2%, S02 4.2%, S04 13.6%, S06 5.3%.

Not checked this round:
- Sounds and notifications by ear or eye (automation mode mutes them).
- Fullscreen layout (shots are windowed 1440x900).

Top gaps from critics:
1. S05 settings: values beside labels, custom-looking steppers, uneven rows, panel clips digits, weak scrim, cut off at bottom.
2. All: dead band of about 200 px between content and bottom controls; hero digits at different heights per mode.
3. All: low-contrast secondary UI (preset chips, icon buttons without labels), muddy banded bottom gradient; S04 lap list lacks headers and live lap emphasis; S02 dots vs "of 8 today" ambiguity.

Stop check: bar no | floor n/a (cap) | stills approved no | final checked no -> next round
Next focus: S05 settings panel, then vertical rhythm (controls closer to content, shared hero baseline), then contrast of secondary UI.
