# Exercise & Hot-Day Adjustments Spec

Exercise & Hot-Day Adjustments let a user raise **today's** water target when they have been active or the weather is hot. The user says what kind of day it is, Hydrio adds a clear, fixed amount on top of their usual target, and the app returns to the usual target the next day. Everything is entered by hand and stays on the device.

## Feature Overview

The daily target is currently the same every day: either the recommended amount for the user's gender or a custom amount set in Settings. This feature adds two optional, same-day adjustments:

1. **Exercise**: the user enters how many minutes they have exercised today.
2. **Hot day**: the user switches on "Hot day" for today.

Both can be used together. Neither changes the user's saved daily target.

### Terms

- **Base target**: the recommended or custom daily target, as it works today.
- **Extra**: the water added by today's adjustments.
- **Today's target**: base target plus extra. All progress for today is measured against this.

### Out of Scope

- Automatic weather lookup, location access or any network call.
- Importing workouts from Apple Health, Health Connect or wearables.
- Exercise type or intensity levels.
- Adjusting past or future days.
- Changes to onboarding.

---

## Adjustment Amounts

| Adjustment | Input | Extra added |
| :--- | :--- | :--- |
| **Exercise** | Total minutes today, 0–240 | 350 mL per 30 minutes, in proportion, rounded to the nearest 50 mL |
| **Hot day** | On / Off | Flat 500 mL |
| **Safety ceiling** | — | Today's target never exceeds 6,000 mL because of adjustments |

Examples:

| Base target | Exercise | Hot day | Extra | Today's target |
| :--- | :--- | :--- | :--- | :--- |
| 2,200 mL | 30 min | Off | 350 mL | 2,550 mL |
| 2,200 mL | 45 min | Off | 550 mL | 2,750 mL |
| 3,000 mL | 60 min | On | 1,200 mL | 4,200 mL |
| 5,500 mL | 60 min | On | 500 mL (capped) | 6,000 mL |

- The exercise rate works out to 700 mL per hour, inside the 0.4–0.8 L per hour range attributed to the American College of Sports Medicine's 2007 position stand on exercise and fluid replacement. That range describes drinking *during* exercise and varies with body size, intensity and conditions.
- The 500 mL hot-day amount is a **product choice**, not a clinical figure. Published heat guidance is mostly given per hour of outdoor work, which Hydrio does not track.
- The 6,000 mL ceiling matches the highest custom target allowed in Settings. If the base target is already 6,000 mL, the extra is zero.
- Amounts are the same for every age and gender.

The figures above should be confirmed against the primary sources before release (see Open Questions).

---

## State & Data

- **Per-day values**: each day records its exercise minutes, whether it was a hot day, and the resulting target.
- **Persistence**: today's adjustments survive closing the app and restarting the device.
- **Daily reset**: a new day starts with 0 minutes and Hot day off. Nothing carries over.
- **History is frozen**: a past day keeps the target and adjustments it ended with. Later settings changes do not rewrite it.
- **Days without a record** use the base target, never today's adjusted target.
- **Existing users**: upgrading keeps all logs and history. Earlier days are treated as having no adjustments.
- **Recalculation**: changing or removing an adjustment immediately updates today's target, percentage, remaining amount and goal status.
- **Base target changes**: if gender or custom target changes during the day, today's adjustments stay applied on top of the new base target, subject to the ceiling.
- **Settings**: the Daily Target row keeps showing the base target.

---

## Widgets & Layout

### Today Screen Entry Point

- A card labelled **"Adjust today"** sits between the progress headline card and **Quick add**.
- **No adjustment**: the card reads "Exercised or hot day? Adjust today's goal".
- **Adjusted**: the card summarises what is applied and the extra, for example "45 min exercise · Hot day" and "+1,050 mL today".
- Tapping the card opens the adjustment sheet.

### Adjustment Sheet

- **Title**: "Adjust today's goal".
- **Exercise**: chips for **None, 15, 30, 45, 60 min** and **Custom**. The value is today's total, so a second workout is entered as the new total. A hint says: "Enter your total exercise for today".
- **Custom minutes**: whole numbers from 0 to 240.
- **Hot day**: a switch with the helper text "Adds extra water for today only".
- **Live preview**: base target, extra for each adjustment, and today's target, updating as the user makes choices.
- **Ceiling note**: shown only when the ceiling reduces the extra: "We've capped today's goal to keep it comfortable and safe."
- **Health note**: "General guidance, not medical advice. If you've been told to limit fluids, follow your clinician's advice."
- **Primary button**: "Save". Closing the sheet any other way discards changes.

---

## Effect on Other Features

| Area | Behaviour |
| :--- | :--- |
| **Today progress** | Water bowl, percentage, `consumed / target`, headline and remaining amount use today's target |
| **Today's goal status** | Met or not met is judged against today's target |
| **Reminders** | Saving replaces pending reminders. Today's remaining amount uses today's target. Reminders for later days use the base target |
| **History: Daily view** | Target line and target label show today's target |
| **History: Weekly and Monthly views** | Target line and label show the base target. Each day's goal status uses that day's own target. A day's tooltip notes when it was adjusted |
| **Weekly background colour** | The 7-day score uses each day's own target, including extras |
| **Email summary** | Adjusted days show a short note, for example "Includes +1,050 mL: 45 min exercise, hot day" |
| **CSV export** | Daily summaries gain columns for exercise minutes, hot day (yes/no) and extra amount, added after the existing columns |
| **Clear local history** | Also removes all adjustments, including today's. Base target and settings are kept |

All amounts follow the selected unit (mL, L or fl oz). Stored values stay in millilitres.

---

## Interactions & Navigation

- Saving closes the sheet, returns to Today and shows an encouraging message, for example "Today's goal is now 3,250 mL. Sip at your own pace! 💧". When all adjustments are removed: "Back to your usual goal."
- The water bowl animates to the new percentage.
- Adjustments can be changed or removed at any time during the same day.
- Adjustments are available only after onboarding is complete.

---

## Design & Aesthetics Compliance

- Follow the existing card, chip, switch and button styles in light and dark themes and in all three weekly background states.
- Touch targets are at least 48×48 dp; the primary button is at least 52 dp high.
- Copy stays encouraging. A raised target is never presented as falling behind.
- Green remains reserved for goal met.

---

## Edge Cases & Accessibility

- **Goal already met, then raised**: today returns to in progress and shows the new remaining amount, without warning or negative wording. The sheet's preview makes the new target visible before saving.
- **Goal met by removing an adjustment**: if intake now reaches the lower target, today shows goal reached.
- **Midnight while the sheet is open**: saving must not apply yesterday's choices to the new day. The sheet refreshes to the new day's empty state.
- **App left open or resumed on a new day**: the card, target and reminders reset to the base target.
- **App not opened on a new day**: scheduled reminders already use the base target.
- **Invalid custom minutes** (empty, negative, decimal, above 240): show "Enter minutes between 0 and 240" and disable Save.
- **Notifications off**: adjustments work normally and no reminders are scheduled.
- **Rapid repeated saves**: the last saved values win and reminders are not duplicated.
- **Small screens, large text and open keyboard**: the sheet scrolls and Save stays reachable.
- **Screen readers**: the card announces the current adjustments and extra; chips announce their selected state; preview changes are announced.
- **Reduced motion**: sheet and progress changes do not rely on animation.
- **Privacy**: no new permissions, and no change to the "Everything stays on your device" promise.

---

## Acceptance Criteria

1. With no adjustments, the app behaves as it did before this feature.
2. The four examples in Adjustment Amounts produce the stated targets.
3. Today, Daily History, goal status, reminders and exports agree on today's target.
4. The saved daily target in Settings never changes because of an adjustment.
5. Adjustments persist across an app restart and reset on the next day.
6. Past days keep their own targets and adjustments.
7. Upgrading from the current version loses no logs or history.
8. No network access or new permission is introduced.

---

## Open Questions

1. **Amounts**: are 350 mL per 30 minutes, +500 mL for a hot day and the 6,000 mL ceiling approved, and who verifies them against primary health sources?
2. **Weekly score**: extras raise the weekly target, so an adjusted day can lower the background colour level. Should the score use the base target instead? This spec uses each day's own target.
3. **Heatwaves**: should Hot day be able to stay on for several days? This spec resets it daily.
4. **Forgotten entries**: should users be able to adjust yesterday? This spec does not allow it.
