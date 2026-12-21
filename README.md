# YourTime

A minimal fullscreen clock for macOS with Pomodoro, Timer and Stopwatch modes. Native SwiftUI, no dependencies.

![Clock](cook/stills/r11/S01.png)

| Pomodoro | Timer | Stopwatch |
|---|---|---|
| ![Pomodoro](cook/stills/r11/S02.png) | ![Timer](cook/stills/r11/S03.png) | ![Stopwatch](cook/stills/r11/S04.png) |

![Tasks](cook/stills/tasks/S11.png)

## Features

- **Clock**: 12 or 24 hour, optional seconds, date.
- **Pomodoro**: custom focus, short and long break lengths, long break every N rounds, auto-start breaks or focus, daily goal with today's count.
- **Timer**: type any duration (digits), editable presets, label, repeat, "Ends at" time, +1 minute.
- **Stopwatch**: laps with fastest and slowest highlighted.
- **Tasks**: a short list for the day, each with a priority and a time estimate. The current task shows as a card in the task panel and above the clock, and counts the time you spend on it.
- Alert sounds from macOS system sounds with volume and repeat count, notifications, menu bar time, keep display awake, auto-hiding controls.
- Native Settings window (Cmd+,).

## Keyboard

| Key | Action |
|---|---|
| Space | Start or pause |
| R | Reset |
| S | Skip Pomodoro phase |
| L | Lap |
| 0 to 9 | Type a timer duration |
| Up / Down | Change timer by a minute (Shift: 5) |
| Cmd+1 to Cmd+4 | Switch mode |
| T | Open or close tasks |
| F | Full screen |

## Install

Download `YourTime.zip` from the latest release, unzip, and move `YourTime.app` to Applications. The app is ad-hoc signed, not notarized: on first launch, right-click it and choose Open.

Requires macOS 14 or later on Apple silicon.

## Build from source

```bash
./build.sh
```

Needs the Xcode command line tools (`swiftc`). Produces `YourTime.app` in the project folder.

## Design process

The `cook/` folder holds the iteration log: screenshots of each round, reviewer scores and measurements (click-to-switch latency, CPU use, logic self-test).
