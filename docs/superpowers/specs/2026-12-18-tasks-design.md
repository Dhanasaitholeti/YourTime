# Tasks in YourTime: design

Date: 2026-12-18
Status: draft, reviewed by a builder, waiting for approval

## Intent

The user wants a small list of tasks inside YourTime, so that while a timer or focus
session runs, the screen says what that block of time is for. Each task has a priority
and a timing. The user's words: "just a small list of tasks like a list, no need of
full task management".

"Timing" means **how long the task should take** (an estimate in minutes), not a time
of day. The user picked this over a schedule.

## Goals

- Keep a short list of tasks, each with a title, a priority and an estimate.
- Pick one task as the current task. It shows on the running screen in Timer,
  Pomodoro and Stopwatch.
- Starting a task sets up the timer from its estimate, so planning and timing are one step.
- See how much of the estimate is used while working.
- Mark tasks done and get them out of the way.

## Non-goals

- Due dates, times of day, calendars, reminders.
- Projects, tags, subtasks, notes, attachments.
- Sync, accounts, iCloud, import or export.
- History or reports beyond "done today".
- Showing tasks in the menu bar extra.

## Anti-goals (a failure even if it works)

- The full-screen running view gets busier than one extra line.
- It feels like a task manager: settings pages, filters, views.
- Opening the list or switching tasks lags (the app's mode switch is under 5 ms; the
  list must feel just as quick).
- Typing a task title triggers app shortcuts (space starts the timer, R resets, digits
  set the timer).

## Constraints

- SwiftUI, macOS 14, built with swiftc through build.sh. No new dependencies.
- Data stays on this Mac, saved the same way as other settings (UserDefaults).
- The dark, minimal look stays: same Theme colours, rounded type and per-mode accent.
- Works in real full screen and windowed. The top bar auto-hide stays as it is.
- The current key handling lives in `Model.handleKey` (Sources/Model.swift). Space,
  Return, Delete, Esc, arrows, digits (Timer), R, S, L and F are taken.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **A (picked)** | A panel that slides in from the right over the clock, opened with a list button in the top bar or the T key. | The timer stays visible next to the list. Adds one button to the top bar. |
| B | A fifth "Tasks" mode next to Clock, Pomodoro, Timer and Stopwatch. | Simple to build, but you lose sight of the timer while editing, and it makes tasks look like a main feature. |
| C | A small popover under a top-bar button. | Lightest, but popovers close on any outside click and feel cramped for editing several tasks. |

A was picked (the user handed the how to me): it keeps the list one keystroke away
without taking the timer off screen, and stays out of the way when closed.

## The design

### A task

| Field | Values |
|---|---|
| Title | Text, required, one line. |
| Priority | High, Medium or Low. Default Medium. |
| Estimate | Minutes. Quick picks 15, 25, 45, 60, 90; any value 5 to 480 by typing. Default 25. |
| Time spent | Seconds, counted by the app. |
| Done | Yes or no, plus when it was finished. |

### The list panel

```
                                         ┌──────────────────────────────┐
                                         │ Tasks                    ✕   │
                                         │ ┌──────────────────────────┐ │
         25:00                           │ │ New task…                │ │
                                         │ └──────────────────────────┘ │
                                         │  Medium ▾     25 min ▾       │
                                         │                              │
                                         │ ● Write report    20/45  ▶  │  ← current
                                         │ ● Fix login bug      0/60 ▶  │
                                         │ ○ Reply to emails    0/15 ▶  │
                                         │                              │
                                         │ ▸ Done today (2)             │
                                         └──────────────────────────────┘
```

- About 320 pt wide, slides in from the right over the stage. Opened and closed with a
  list button left of the gear, the T key, or Esc.
- Adding: type a title and press Return. Priority and estimate under the field keep
  their last values, so adding several tasks is fast.
- Order: High first, then Medium, then Low; inside a priority, oldest first. Priority
  shows as a small dot: filled in the mode accent for High, filled grey for Medium,
  hollow for Low. No other colours.
- Each row: done checkbox (on hover), dot, title, "spent/estimate" in minutes, and a
  play button. Click a row to make it current without starting anything. Double-click
  to edit title, priority and estimate in place.
- Removing: a trash button on hover, or Remove in the row's right-click menu. The Delete
  key never removes tasks (it already backspaces timer digits and stops alerts). After a
  removal a small "Removed · Undo" line shows at the bottom of the panel for 5 seconds.
  (My call: one stray click shouldn't lose a task and its counted time.)
- Done tasks fold into "Done today (n)" at the bottom. They are removed the next day.
- The panel stays open while a timer runs. Clicking outside it does not close it.

### Current task

- One task at most is current, stored by its ID. If none is picked, the top task in the
  list becomes current, and that choice is saved as the ID right away, so adding a new
  High task later does not silently take over. (My call.) With an empty list, nothing
  task-related shows anywhere.
- Where it shows, idle, running and paused alike (so you see what's up next):
  - **Timer:** the pill above the digits reads `● Write report · 20 of 45 min`, in place
    of the "Add label" pill. With no tasks, the label works as today.
  - **Stopwatch:** the same pill, in the empty slot above the digits.
  - **Pomodoro:** the existing phase chip carries it during focus:
    `Focus · Write report · 20 of 45 min`. During breaks the chip shows only the break
    name, as today. (My call: one chip, not two, keeps to the one-extra-line rule.)
- Past the estimate the time part reads `5 min over`.
- Clock mode shows nothing extra.

### Starting a task (play button)

Play acts on the mode on screen. Rule (my call): **play never throws away time already
on a clock.** If that mode's clock is already in use, play only makes the task current.

| Mode on screen | Clock idle | Clock running, paused or holding time |
|---|---|---|
| Timer | Sets the timer to the time left on the estimate (at least 1 min) and starts it. | Makes the task current; the timer carries on. |
| Pomodoro | Starts a focus round of the usual length. | Makes the task current. A running focus round carries on; during a break, focus starts when the break ends as usual. |
| Stopwatch | Starts the stopwatch. | Makes the task current; the stopwatch carries on (R resets, as today). |
| Clock | Switches to Pomodoro and plays there. | (same as Pomodoro) |

(My call on Clock: Pomodoro is the mode built for working on something.)

### Counting time

- The app lets Pomodoro, Timer and Stopwatch run at the same time. Time goes to the
  current task **once**, as wall-clock time, while its task clock runs. (My call.)
- The task clock is the clock that was started (by play, or by Start in that mode) while
  the task was current. Other clocks running at the same time, such as a "Tea" timer
  started with no task current, do not count.
- Breaks and paused time do not count.
- Switching the current task mid-run sends the following seconds to the new task, on
  the same task clock.

### Finishing

- Ticking a task done moves it to "Done today". If it was current, the next task in the
  list becomes current. A running timer keeps running.
- Reaching the estimate does nothing on its own beyond the "over" text. No alert.

### Keyboard

- T opens and closes the panel. Opening it puts the cursor in the "New task…" field,
  since you usually open it to add something. (My call.)
- While the title field (or an edit field) has focus, every key goes to the field;
  app shortcuts are off. `Model.handleKey` must step aside whenever a text field is
  first responder.
- Esc or a click on the stage leaves the field. The panel stays open and app shortcuts
  (space, R, S, L, F, digits) work again. A second Esc closes the panel.

### Saving

- Tasks and the current task are saved as JSON under one UserDefaults key on every change.

## Left to the builder

- Exact panel animation, spacing and type sizes, within the existing Theme.
- How the task pill is laid out in the small (compact) window.
- How to count seconds (from the existing Date-based timers, not a separate ticking timer).
- Self-test cases for ordering, counting time, done today rollover and saving.
