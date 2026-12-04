# QA round 2: fix plan

Source: Google Sheet "Hydrio - Test cases and Defects", read 4 Dec 2026.
Baseline: `dev` at `0e63aa1` plus uncommitted platform changes; `flutter test` passes (86 tests).
Causes below come from reading the code; none has been reproduced on a device yet.
Rows already marked "Fixed" in the sheet are not repeated.

## Before starting

Commit the uncommitted Android/iOS changes (reminder receiver, iOS notification delegate,
Gradle/Kotlin upgrade, build 3) separately. Reminder retests depend on them.

## Phase 1: reminders

| ID | Problem | Cause | Fix | Test |
|---|---|---|---|---|
| REM-012, REM-013 | Notifications continue after the goal, repeating the same congratulation | `_replaceReminders` still schedules every remaining slot today; with nothing left, `buildReminderMessage` returns the congratulation for each | Skip today's slots when remaining <= 0. Show one congratulation when a drink first crosses the target, and store the day so it is not repeated. Keep later days scheduled | Unit: no slots today once met; one congratulation per day; slots return if the target is raised |
| REM-022, SET-014 | Interval cannot be changed after onboarding | Settings has no interval row | Add "Reminder interval" row (60/90/120/180) under Hydration Goals; `updateSettings` already reschedules | Widget test |

## Phase 2: layout

| ID | Problem | Cause | Fix |
|---|---|---|---|
| HOME-001, UI-006 | Bottom content sits under the tab bar | `extendBody: true` with a fixed 110 px bottom padding; the bar plus the device inset can be taller | Use `MediaQuery.paddingOf(context).bottom + 16` on Today, History and Settings |
| HIS-003 | Labels 30 and 31 collide | The last day is always labelled as well as every 5th | Label the last day only when it is at least 3 days after the previous multiple of 5 |
| UI-008 (graph) | "ml" overlaps axis values and values wrap at large text | Left axis `reservedSize: 40` and chart height are fixed | Scale both with the text scaler; keep axis values on one line |
| UI-008 (email) | Long email cut off on Export | Single-line field | Let the field wrap |
| Seen in screenshot, not reported | "Wee..." and "Mon..." on the Export period chips | Three chips with icons in one row | Scale the label down, or drop the icons at large text |

Test: widget tests at text scale 2.0 on a small screen, then a device check.

## Phase 3: input validation

| ID | Problem | Cause | Fix |
|---|---|---|---|
| HOME-009, HOME-010 | In litres the error reads "between 1 and 2000 L" | `add_water_screen.dart` converts the limits for oz only | Format both limits in the active unit |
| EXP-011 | Email error appears while still typing (Export and Settings) | Validation runs in `onChanged` | Validate on focus loss and on Save/Share; clear the error as soon as the value is valid |
| Found in code | Hyphenated domains are rejected on Export; Export and Settings use different rules | Two separate regexes | One shared validator |
| LOG-016 | Decimals could not be typed in litres | Fix already in code (decimal keyboard and formatter) | Retest on device only |

## Phase 4: edit and delete drinks (missing feature)

LOG-003 to LOG-008. The provider has `deleteDrink` and `undoDelete`, but no screen calls them,
and there is no edit method.

- Add a "Today's drinks" list (time and amount) on Today.
- Swipe to delete with confirmation and Undo; tap to edit the amount (same 1-2000 mL rule).
- Add `updateDrink` to the provider and database.
- LOG-007 and LOG-008 need past days too: open a day's entries from History, and recalculate
  that day's summary against its own stored target (the current sync handles today only).

## Decisions needed

| Question | Rows | Recommendation |
|---|---|---|
| Include past-day editing now? | LOG-007, LOG-008 | Yes, after today's list |
| Custom drink limit above 2000 mL? | HOME-009, HOME-010 | Keep 2000 mL and mark expected |
| Custom wake/sleep time in onboarding? | ONB-012 to ONB-015 | Add a "Custom" chip using the Settings time picker and its 4-20 hour rule |
| Ask on every gender change while keeping a custom target? | TGT-007, TGT-008 | Keep; it never changes the target silently |

## Reply to the tester (no code change proposed)

- **ONB-011, manual age:** the age field accepts typing in the current code. Retest on the latest build.
- **ONB-013:** onboarding only offers preset times, so wake and sleep cannot be made equal there.
- **TGT-011, exercise and hot day:** tap the adjustment card on Today, below the progress card. Retest on the latest build.
- **HIS-006, daily average:** total intake divided by days from first use (or period start, if later) to today. Skipped days count as 0.
- **LOG-001, LOG-002:** entries are visible only in the Export preview today; Phase 4 adds a list.
- **EXP-017, offline email:** the mail app queues the message and sends it when online. Expected.
- **ONB-001:** the app says "Private. Offline. No account needed."; the test case expects "Private · Offline · Simple". Confirm which is right.

## Also

- Update `QA.md` (SET-19, section on known gaps, and SET-02/SET-03, which describe the old gender-change behaviour).
- Retest on device the items in the retest tracker still marked pending, plus REM-028 and REM-029 (not tested).
- Most "First round testing" cells in the sheet are blank, so untested and passed rows cannot be told apart.

## Order

Phase 1, 2, 3, then 4: one branch and PR per phase.
