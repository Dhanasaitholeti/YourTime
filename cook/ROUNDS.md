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
- 20:51 "when I click on different options, it's moving after a certain time period" | round 1 | open
- 20:51 "it's very bland" | round 1 | open
- 20:51 "we don't have much options to configure the timer" | round 1 | open
- 20:51 "the Pomodoro is like very basic, and we don't have options" | round 1 | open

---
