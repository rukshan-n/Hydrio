# Implementation Plan - Exercise & Hot-Day Adjustments

Implements [the spec](../_specs/exercise-hot-day-adjustments.md): users raise **today's** water target by entering exercise minutes and/or switching on "Hot day". The saved daily target never changes, and everything stays offline.

The work splits **base target** (recommended or custom) from **today's target** (base plus extra), stores the adjustment on each day's record, and points every feature at the correct one.

Baseline: `flutter test` passes 46 of 46 on the current working tree.

## User Review Required

> [!IMPORTANT]
> **Commit or stash first.** The working tree has uncommitted changes, including `export_helper.dart` and `export_test.dart`, which this work also edits. After that, create `claude/feature/exercise-hot-day-adjustments` from `claude/fix/first-round-test-defects`, not `dev`, which lacks that branch's latest fixes.

> [!NOTE]
> **The spec's open questions are still open.** This plan builds the spec as written:
> - The amounts (350 mL per 30 minutes, 500 mL, 6,000 mL ceiling) live as constants in one file, so they are easy to change after verification.
> - The weekly background score counts raised targets. Using the base target instead would need the score to subtract each day's extra.
> - Hot day resets daily, and past days cannot be edited.

> [!NOTE]
> **Gaps in the spec, filled here.** Please confirm:
> - If the base target is already 6,000 mL, the extra is 0. The card still lists the adjustments and says "Already at the daily maximum". The email note is left out; the CSV still records the inputs.
> - The weekly and monthly email "Daily target" stays an average of each day's target, so it includes extras.
> - "Clear local history" does not currently replace pending reminders. This plan fixes that, otherwise reminders would keep a raised target.

---

## Proposed Changes

Steps are in build order. The tests should pass at the end of each step.

### 1. Calculation Layer

#### [MODIFY] [target_calculator.dart](../lib/core/utils/target_calculator.dart)
- Add constants: 350 mL per 30 minutes, 50 mL rounding step, 500 mL hot day, 6,000 mL ceiling, 240 maximum minutes.
- Add a pure function taking base target, exercise minutes and hot day, returning a breakdown: base, exercise amount, hot-day amount, applied extra, today's target, and whether it was capped.
- Round the exercise amount to the nearest 50 mL before adding.
- Applied extra is the smaller of the raw sum and `6000 - base`, never below zero. The base target is never lowered.

---

### 2. Storage Layer

#### [MODIFY] [daily_summary_model.dart](../lib/core/models/daily_summary_model.dart)
- Add `exerciseMinutes`, `hotDay` and `extraMl`, defaulting to 0, false and 0 so existing callers still compile.
- Include them in `toMap`, `fromMap` and `copyWith`. `targetMl` remains the day's full target, so the base is `targetMl - extraMl`.

#### [MODIFY] [db_helper.dart](../lib/core/database/db_helper.dart)
- Raise the database version from 1 to 2 in both the normal and test open paths.
- Add `exercise_minutes`, `hot_day` and `extra_ml` to `daily_summary`, each `INTEGER NOT NULL DEFAULT 0`.
- Add `onUpgrade`. Check for each column before adding it, so reinstalling an older build and upgrading again cannot crash on a duplicate column.
- Expose the create and upgrade functions for testing.

---

### 3. State and Reminders

#### [MODIFY] [hydrio_provider.dart](../lib/core/providers/hydrio_provider.dart)
- Accept an optional clock in the constructor and use it everywhere the provider reads the current time, so day changes can be tested.
- Keep `calculatedDailyTarget` as the **base** target and document it as such.
- Add a private "today's record" getter that returns `_todaySummary` only if its day key is today. This stops yesterday's adjustment leaking into the new day before rollover runs.
- Add public getters for today's adjustment, breakdown and target. Compute them live from the base target and today's record, so a settings change shows immediately.
- Add `saveTodayAdjustment(dayKey, exerciseMinutes, hotDay)`. It rejects minutes outside 0–240, returns false if `dayKey` is no longer today, and otherwise writes the record, reloads history and replaces reminders. A reminder failure must not fail the save.
- **`_syncTodaySummary` must carry the existing adjustment forward.** It currently builds a fresh record, which would erase the adjustment on the next drink logged. It must also judge status and percentage against today's target.
- `loadTodayData` creates a new day's record with no adjustment.
- Run every write to today's record through one queue, so a drink logged during a save cannot overwrite it. Queued functions must not call each other.
- In `updateSettings`, sync today's record **before** rescheduling reminders (the current order is the reverse).
- Pass both today's target and the base target to the reminder scheduler.
- `clearHistoryOnly` replaces reminders after clearing.
- Use the today's-record getter in the weekly score, History and export period data.

#### [MODIFY] [notification_service.dart](../lib/core/notifications/notification_service.dart)
- Add a separate target for later days to `scheduleWindowReminders`. Today uses today's target minus intake; later days use the base target. Today it applies one value to both.
- Move the remaining-amount calculation into a pure static function so it can be tested at any time of day.

---

### 4. History and Export

#### [MODIFY] [hydrio_provider.dart](../lib/core/providers/hydrio_provider.dart) (`getHistoryData`)
- Daily view: target line, label and slot success use today's target.
- Weekly and monthly views: target line and label, and days without a record, use the base target.
- Adjusted days add a second tooltip line with the extra. [history_screen.dart](../lib/ui/screens/history_screen.dart) should need no change beyond checking the tooltip fits.

#### [MODIFY] [export_helper.dart](../lib/core/utils/export_helper.dart)
- CSV: append `Exercise (min)`, `Hot Day` (yes/no) and `Extra (unit)` after the existing summary columns.
- Email: when a day's extra is above zero, add "Includes +X: 45 min exercise, hot day", in both the daily layout and the day-by-day list.

---

### 5. User Interface

#### [NEW] `lib/ui/widgets/adjust_today_card.dart`
- Three states: not adjusted, adjusted (summary and "+X today"), and at the daily maximum.
- A single semantic label announcing the adjustments and extra.

#### [NEW] `lib/ui/widgets/adjust_today_sheet.dart`
- Modal bottom sheet, scroll-controlled, padded for the keyboard, using the palette surface so it follows light, dark and weekly states.
- Exercise chips (None, 15, 30, 45, 60, Custom). A saved value that matches no chip opens as Custom.
- Custom field accepts whole numbers 0–240. Otherwise show "Enter minutes between 0 and 240" and disable Save.
- Hot day switch, live preview from the shared calculation, ceiling note, health note and Save, with copy exactly as in the spec.
- Capture the day key when the sheet opens. If saving returns false, reload today and reset the sheet to the new day's empty state.
- Disable Save while a save is running. Closing any other way discards the draft.
- Mark the preview as a live region for screen readers.

#### [MODIFY] [hydrio_ui.dart](../lib/ui/widgets/hydrio_ui.dart)
- Give `PillChoice` button and selected semantics.

#### [MODIFY] [today_screen.dart](../lib/ui/screens/today_screen.dart)
- Use today's target for the water bowl, percentage, remaining amount and headline.
- Insert the card between the headline card and **Quick add**.
- After a save, show "Today's goal is now X. Sip at your own pace! 💧", or "Back to your usual goal." when everything is removed.

No change to onboarding or the Settings screen: both keep showing the base target.

---

### 6. Documentation

- [QA.md](../QA.md): add an Adjustments section with test cases, and update the History, Export and Reminders expectations.
- [.agents/AGENTS.md](../.agents/AGENTS.md): add the three new `daily_summary` columns.

---

## Verification Plan

### Automated Tests
Run `flutter test` and `flutter analyze`.

| Area | Cases |
| :--- | :--- |
| Calculation | The four spec examples; 0, 15 and 240 minutes; base at and just below 6,000 |
| Migration | A version 1 database with logs and summaries upgrades with all rows intact and zero defaults; running the upgrade twice is safe |
| Provider | Adjustment survives a drink log, delete, undo, settings change and new provider instance; saved base target unchanged; new day resets; past day unchanged; stale day key rejected; concurrent save and log keep both |
| Status | Raising a met goal returns to missed; removing it returns to success |
| Reminders | Today uses today's target, later days use base; saving and clearing history replace reminders; notifications off schedules nothing |
| History | Daily target is today's; weekly and monthly are base; adjusted tooltip |
| Export | New CSV columns in all three units; email note present and absent |
| Widgets | Card states; chips, custom validation, cap note, save and discard |

Existing tests to watch: the new card pushes **Quick add** and **+ ADD WATER** further down, so some widget tests may need `ensureVisible`. Widget tests that save must wrap database work in `tester.runAsync`.

### Manual Verification
- Install the current build, log data, then upgrade over it and confirm nothing is lost.
- On Android and iOS: add, change and remove adjustments, then check Today, all History views, email and CSV previews, and reminder text.
- Change the device date to cross midnight with the app open, resumed, and with the sheet open.
- Check light and dark themes across all three weekly background states, a small phone with large text and the keyboard open, a screen reader, and reduced motion.
- Confirm no new permission appears.

### Spec Acceptance Criteria
| Criterion | Covered by |
| :--- | :--- |
| 1 No change without adjustments | Existing tests |
| 2 Example targets | Calculation tests |
| 3 Features agree | Provider, History, Export and Reminder tests |
| 4 Saved target unchanged | Provider tests |
| 5, 6 Persist, reset, frozen history | Provider tests |
| 7 Safe upgrade | Migration tests and manual upgrade |
| 8 No network or permission | Review of manifest, `Info.plist` and dependency changes |
