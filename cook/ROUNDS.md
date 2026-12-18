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

## Round 02

Time: 21:13 to 21:22 | total elapsed 0.5h
Usage: not readable
Focus: S05 settings and vertical rhythm, because lowest scores and both critics' top gaps.

Changes:
- Shared stage column: top slot, digits, sub slot, controls; one digit size for all timer modes so digits sit at the same height everywhere.
- Labels under transport buttons; flat background (gradient removed); higher secondary contrast.
- Settings: value and stepper on the right, quiet headers, rounded presets field, neutral picker tint, material background, bottom margin; content scales and shifts left when open.
- Laps: headers, live lap brightest, Fastest/Slowest tags, fade; live lap row is the only per-frame redraw.
- Compact window: icon-only switcher under 900 pt, smaller buttons.
- Self-test `--selftest`: 17 of 17 pass (cook/measure/r02-selftest.txt).
- S07 added (1920x1080 clock, 12 h with seconds); fixed seconds hanging below the digit baseline.

Stills: `cook/stills/r02/`

Scores, eyeballed: critic median of 2 (opus + sonnet), out of 10

| Shot | Layout | Type | Color | Polish | Clarity | vs r01 |
|---|---|---|---|---|---|---|
| S01 | 7.8 | 8.1 | 8.1 | 7.1 | 8.2 | +0.7 |
| S02 | 7.8 | 8.1 | 8.2 | 7.3 | 8.1 | +0.5 |
| S03 | 7.5 | 7.7 | 7.8 | 6.9 | 7.6 | +0.6 |
| S04 | 6.9 | 7.7 | 8.1 | 7.1 | 7.8 | +0.3 |
| S05 | 7.2 | 7.9 | 7.8 | 6.5 | 7.5 | +0.9 |
| S06 | 7.1 | 7.6 | 8.2 | 7.2 | 7.0 | +0.4 |

Measured:
- CPU over 10 s: S02 5.0%, S04 14.1% of one core.
- Self-test 17/17 pass.

Not checked this round: sound by ear, notifications, real fullscreen.

Top gaps from critics:
1. Everything under the digits not tied to digit width: progress bar overhangs, lap table narrower and columns offset about 18 pt (likely reserved scrollbar), transport labels on different baselines.
2. 1 px stubs at the ends of every capsule (stroke overlay).
3. Timer amber too close to Pomodoro orange; wordy timer hint; settings toggles small, reset today without confirmation, cryptic labels.

Stop check: bar no | cap not reached | stills approved no | final no -> next round
Next focus: one width rule tied to measured digit width, label baseline, capsule strokes, stopwatch centring, timer accent, settings details.

## Round 03

Time: 21:22 to 21:27 | total elapsed 0.6h
Focus: everything under the digits tied to measured digit width (critic A's weakest area).

Changes:
- Digit width measured via preference key; progress bar and lap table size from it.
- Capsules: fill only, no stroke overlay (removes 1 px end stubs).
- Transport labels on one baseline (fixed-height slot), 55% white; "+1 min".
- Stopwatch centres the whole readout including hundredths; lap table no reserved scroller; single best/worst marker.
- Timer accent moved to yellow 0xFFD23F (apart from Pomodoro orange); shorter hint.
- Settings: floating rounded inspector, native switches, "Long break every", "Repeat alert", "Reset…" with confirmation.
- Compact switcher threshold 760 pt.

Scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r02 |
|---|---|---|---|---|---|---|
| S01 | 8.0 | 8.2 | 8.1 | 7.6 | 8.4 | +0.2 |
| S02 | 7.8 | 7.9 | 8.0 | 7.7 | 8.3 | +0.0 |
| S03 | 7.7 | 7.8 | 7.8 | 7.4 | 8.2 | +0.3 |
| S04 | 7.0 | 7.5 | 7.8 | 7.2 | 7.9 | +0.0 |
| S05 | 7.2 | 7.8 | 7.6 | 7.0 | 7.6 | +0.0 |
| S06 | 6.9 | 7.8 | 8.1 | 7.4 | 8.2 | +0.2 |
| S07 | 7.3 | 7.1 | 7.9 | 7.2 | 7.9 | new |

Measured: latency 0.6 to 4.9 ms click to mode switch; CPU S01 0.5%, S02 5.1%, S04 14.7%, S06 4.9%; self-test 17/17.
Top gaps: transport row moved between modes (stopwatch laps pushed it down); uneven vertical gaps; PM weight clash; glow on primary button; S07 shot is clamped to the display (1470x923), not true 1920x1080.

## Round 04

Time: 21:27 to 21:30 | total elapsed 0.65h
Focus: layout consistency across modes (both critics' weakest).

Changes:
- Stopwatch with laps keeps the same column height: digits shrink, lap list grows, transport row stays put.
- Spacing scale: sub slot 100, gap 36, bar-to-status 20; bar trimmed to 90% of digit box (glyph edges).
- Primary button glow removed; disabled labels dim with icons.
- Timer shows "Ends at 9:41 PM" under the bar while running.
- Clock: AM/PM medium at 50% white, seconds 50% white, both on the digit baseline; group raised to optical centre.
- Presets read "60 min"; inspector radius 14; Reset… is a small bordered button; lap tags never truncate.

Measured: CPU S02 5.1%, S04 14.3%; self-test 17/17.
Decision: S07 cannot be captured above the display size with a real window; logged as limit, real fullscreen still not checked.

Round 04 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r03 |
|---|---|---|---|---|---|---|
| S01 | 8.1 | 8.3 | 8.5 | 7.7 | 8.3 | +0.1 |
| S02 | 8.2 | 8.4 | 8.2 | 7.8 | 8.3 | +0.2 |
| S03 | 7.8 | 8.0 | 8.1 | 7.6 | 8.0 | +0.2 |
| S04 | 7.5 | 8.0 | 7.9 | 7.4 | 8.2 | +0.4 |
| S05 | 7.2 | 7.9 | 7.6 | 7.1 | 7.8 | +0.1 |
| S06 | 7.7 | 8.1 | 8.5 | 7.7 | 8.6 | +0.4 |
| S07 | 7.3 | 7.5 | 8.4 | 7.3 | 8.3 | +0.2 |

Both critics: weakest is Settings (re-layout on open, control contrast), then clock satellites off-centre.

## Round 05

Time: 21:30 to 21:36 | total elapsed 0.75h
Focus: S05 settings (both critics' weakest).

Changes:
- Settings opens over a 50% scrim; main view no longer scales or shifts; bottom fade in the panel.
- Clock: whole group (time plus AM/PM and seconds) centred, date centred on it, gap halved, date 7.5% of digit size, medium, 60% white.
- Selected mode pill 18% white; switcher labels medium.
- Laps: fastest/slowest shown by green/red split value, no badges.
- Reset… button neutral grey.

Measured: self-test 17/17.

Round 05 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r04 |
|---|---|---|---|---|---|---|
| S01 | 8.0 | 8.4 | 8.0 | 7.7 | 8.3 | -0.1 |
| S02 | 7.8 | 8.3 | 8.4 | 7.8 | 8.2 | +0.0 |
| S03 | 7.6 | 7.9 | 7.9 | 7.5 | 8.3 | +0.0 |
| S04 | 7.3 | 7.9 | 8.0 | 7.5 | 8.2 | +0.0 |
| S05 | 7.4 | 7.8 | 7.8 | 7.3 | 7.7 | +0.1 |
| S06 | 7.7 | 8.0 | 8.0 | 7.6 | 8.2 | -0.2 |
| S07 | 7.4 | 7.5 | 8.0 | 7.3 | 8.0 | +0.0 |

Plateau at about 7.9. Both critics: the in-window settings drawer is the weakest; A asks for a native Settings window.

## Round 06

Time: 21:35 to 21:40 | total elapsed 0.8h
Focus: S05, structural change (drawer replaced, not polished again).
Decision: Settings moved to a native SwiftUI Settings scene (Cmd+comma, gear button via openSettings). Window joins the fullscreen Space (fullScreenAuxiliary). Keyboard shortcuts ignore keys while the Settings window is key. Native system accent in that window.

Changes:
- Native Settings window, grouped Form, system controls.
- Clock: AM/PM top-aligned to digits, seconds on the baseline.
- Contrast pass: secondary text 70%/50% white, captions 13 pt at 65%, track 14%, Total column brighter.

Measured: self-test 17/17.
Not checked: Settings window over a real fullscreen Space (cannot be captured in automation).

Round 06 scores, eyeballed: critic median of 2 (B misread S05 width as 240 pt; logged as is)

| Shot | Layout | Type | Color | Polish | Clarity | vs r05 |
|---|---|---|---|---|---|---|
| S01 | 8.0 | 8.0 | 8.3 | 7.5 | 8.3 | -0.1 |
| S02 | 7.9 | 7.9 | 8.3 | 7.6 | 8.1 | -0.1 |
| S03 | 7.7 | 7.8 | 8.2 | 7.4 | 7.8 | -0.1 |
| S04 | 6.9 | 7.6 | 8.1 | 7.0 | 7.9 | -0.3 |
| S05 | 7.2 | 7.5 | 7.9 | 6.8 | 7.7 | -0.1 |
| S06 | 7.1 | 7.8 | 8.2 | 7.4 | 8.2 | -0.2 |
| S07 | 7.3 | 7.6 | 8.2 | 7.4 | 7.7 | +0.0 |

Critic A alone rose (S05 7.9 to 8.3); B dropped on every shot. Median flat at about 7.8.

## Round 07

Time: 21:41 to 21:46 | total elapsed 0.9h
Focus: idle states and secondary type (A: hierarchy; B: disabled Reset, crowded timer).

Changes:
- Side buttons that can do nothing are hidden (Reset at fresh state; +1 min until the timer has run; Lap while stopped). Fade 0.2 s.
- Stopwatch with laps shrinks the digits less (sub slot 196 instead of 240), about 4 laps visible.
- Lap rows regular weight; date regular weight at 7% of digit size.
- Stills now include title bars: real traffic lights on the main window, "YourTime Settings" title on S05; settings window 520 pt wide.

Measured: self-test 17/17.

Round 07 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r06 |
|---|---|---|---|---|---|---|
| S01 | 7.9 | 8.3 | 8.0 | 7.3 | 7.8 | -0.1 |
| S02 | 8.0 | 8.1 | 7.9 | 7.5 | 8.1 | +0.0 |
| S03 | 7.7 | 7.8 | 7.6 | 7.2 | 7.8 | -0.1 |
| S04 | 7.3 | 7.8 | 7.7 | 7.1 | 7.7 | +0.1 |
| S05 | 7.4 | 7.8 | 7.4 | 6.8 | 7.7 | +0.0 |
| S06 | 7.4 | 7.7 | 7.9 | 7.3 | 8.1 | +0.0 |
| S07 | 7.5 | 7.4 | 7.9 | 7.2 | 8.0 | +0.0 |

A about 8.0, B about 7.2 (B trends down every round regardless of change; noted as critic variance). Both: Settings should use toolbar tabs.

## Round 08

Time: 21:46 to 21:50 | total elapsed 1.0h
Focus: S05 structure (both critics asked for tabbed Settings).

Changes:
- Settings split into native toolbar tabs: General, Pomodoro, Timer, Sound, Keyboard; each pane sized to content (no clipped rows); window title is the pane name.
- One noun: "focus rounds" for daily goal and long break interval.
- Keyboard pane lists digit entry and arrow keys.
- PM light weight at 60% white like the seconds; secondary buttons 13% fill, 92% glyph; unselected mode labels 60% white.

Measured: self-test 17/17.

Round 08 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r07 |
|---|---|---|---|---|---|---|
| S01 | 8.3 | 8.7 | 8.4 | 8.0 | 8.4 | +0.3 |
| S02 | 8.4 | 8.5 | 8.6 | 8.2 | 8.2 | +0.4 |
| S03 | 8.1 | 8.2 | 8.3 | 7.8 | 8.1 | +0.4 |
| S04 | 7.7 | 8.2 | 8.3 | 7.4 | 8.1 | +0.4 |
| S05 | 8.0 | 8.1 | 8.2 | 7.3 | 8.0 | +0.5 |
| S06 | 7.6 | 8.1 | 8.3 | 7.7 | 8.3 | +0.3 |
| S07 | 7.7 | 8.0 | 8.3 | 7.5 | 8.2 | +0.4 |

A about 8.4 (S01 8.7), B about 7.8. Median about 8.1, first clear rise since r04.

## Round 09

Time: 21:47 to 21:53 | total elapsed 1.0h
Focus: chrome and idle timer (A: two chrome rows, leading zero; B: clipped lap row).

Changes:
- Top bar moved into the title bar row (level with the window buttons, 8 pt lower in fullscreen); more height for digits.
- Fullscreen button removed (green window button and F key remain); only the Settings gear stays.
- Durations under an hour drop the leading zero ("4:00", "18:41").
- Lap list shows whole rows only; last row dims only when more laps are below.
- "Auto-hide controls" label.

Measured: self-test 17/17; CPU S02 4.7%, S04 13.7%.

Round 09 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r08 |
|---|---|---|---|---|---|---|
| S01 | 8.3 | 8.7 | 8.4 | 7.9 | 8.4 | +0.0 |
| S02 | 8.2 | 8.2 | 8.3 | 7.8 | 7.9 | -0.2 |
| S03 | 8.0 | 8.1 | 7.9 | 7.6 | 8.0 | -0.1 |
| S04 | 7.6 | 8.0 | 8.2 | 7.4 | 8.0 | -0.1 |
| S05 | 8.0 | 8.5 | 7.8 | 7.7 | 8.3 | +0.2 |
| S06 | 7.7 | 7.9 | 8.3 | 7.7 | 8.2 | +0.0 |
| S07 | 7.9 | 7.7 | 8.3 | 7.4 | 8.1 | +0.0 |

A about 8.3, B about 7.8. Both: toolbar 6 pt off the traffic lights; lap headers 18 pt off (reserved scroller, fixed after shooting); S05 captured inactive so switches looked grey.

## Round 10

Time: 21:51 to 21:57 | total elapsed 1.1h
Focus: chrome alignment and Settings grouping.

Changes:
- Empty unified NSToolbar makes the title bar 52 pt; window buttons, mode switcher and gear share one centre line.
- Gear is borderless (fill on hover only).
- Lap list never reserves a scroller, so columns sit under their headers.
- Phase chip 16 pt semibold, 34 pt tall; meta reads "2 of 8 rounds today"; "Ends at" regular with fixed-width digits.
- Settings General: Window group with a footer explaining auto-hide, While running group; Notify moved to Sound. S05 captured with the window key.

Measured: self-test 17/17.

Round 10 scores, eyeballed: critic median of 2

| Shot | Layout | Type | Color | Polish | Clarity | vs r09 |
|---|---|---|---|---|---|---|
| S01 | 8.4 | 8.6 | 8.4 | 8.0 | 8.2 | +0.0 |
| S02 | 8.2 | 8.5 | 8.4 | 7.9 | 8.2 | +0.1 |
| S03 | 8.2 | 8.2 | 8.3 | 7.9 | 8.3 | +0.2 |
| S04 | 7.8 | 8.2 | 8.3 | 7.8 | 8.0 | +0.2 |
| S05 | 7.9 | 8.2 | 8.4 | 7.3 | 8.2 | +0.0 |
| S06 | 7.9 | 8.2 | 8.3 | 7.9 | 8.3 | +0.2 |
| S07 | 7.9 | 8.0 | 8.0 | 7.5 | 7.9 | +0.0 |

A about 8.4, B about 7.8; median about 8.1. Plateau over r08 to r10 (8.1, 8.1, 8.1).
Recurring asks that conflict with user requirements or native behaviour, logged as decisions:
- Remove "rounds today" from Pomodoro: kept, the user asked for a daily goal and today count.
- Settings toolbar "custom tiles": this is the native SwiftUI Settings TabView rendering on this macOS; not changed.
- Same digit size in Stopwatch with laps: no room for 4 laps below the buttons at 900 pt; kept the milder shrink.

## Round 11

Time: 21:55 to 21:59 | total elapsed 1.1h
Focus: small polish from both critics.

Changes:
- Colon drawn in a thin cut so its dots match the digit strokes.
- Lap rows keep full brightness; only the last few points fade when the list scrolls.
- Gear glyph 16 pt at 62% white, fill on hover only.

Measured: self-test 17/17.

## Ship

Time: 22:00 | total elapsed 1.2h
User approved in chat ("Install it now") after round 11 stills.
- Quit the running copy; old /Applications/YourTime.app moved to Trash; round 11 build copied with ditto.
- codesign --verify passed; installed binary is byte-identical to the build.
- Launched from /Applications; process still running after 5 s.
Round 11 critic B: about 7.6. Critic A for round 11 not used (shipped before it reported).
Final bar: not met. Median about 8.1 of 10 against a bar of 9; plateau r08 to r11.
Not checked: alert sounds and notifications by ear/eye, Settings window over a real fullscreen Space, menu bar clock in daily use.

## Ship fix

Time: 22:02
Round 11 critic A (arrived after install): the thin-colon change split the digits into several text runs, which loses the font's raised time-separator colon, so the colon sat 45 to 65 pt low in every mode. Reverted to a single text run; checked S01 and S07 (colon centred on the digits). Reinstalled: old copy to Trash, codesign verified, binary matches build, relaunched and running.

## Full-screen fix (user feedback)

User: "when I'm making it full screen, that I'm getting a bar on top which is not looking good, and also I can't access the remaining features when I'm on the full screen."
Cause: the empty unified NSToolbar (used to align the traffic lights with the top bar) is moved by macOS into its own NSToolbarFullScreenWindow in full screen. That window drew a grey bar 66 pt tall over the top of the screen and sat over the mode switcher and gear, so real clicks never reached them.
Fix: remove the toolbar once full screen is entered (didEnter) and put it back after leaving (didExit). Removing or hiding it in willEnter stopped full screen from starting at all. In full screen the top bar now sits 36 pt down, below the 32 pt title strip macOS slides in when the pointer reaches the top edge.
Measured (--latency-test --fullscreen): before, a window covered the switcher; after, none does. Mode clicks 0.4 to 4.4 ms. Settings opens on the clock's Space and takes focus. After leaving full screen the toolbar is back and the window buttons share the bar's centre line (y 897.0 for both). Self-test 17/17.
Not checked: real mouse clicks in full screen (user declined screen control); synthetic events skip the window server, so the overlap check is the evidence.
