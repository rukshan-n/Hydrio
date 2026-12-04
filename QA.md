# Hydrio – QA Feature Guide

Hydrio is an offline-first hydration tracker (Flutter; Android + iOS). All data is stored on-device (SQLite for logs/summaries, SharedPreferences for settings). There is no account, backend, or sync.

Derived from `lib/`, `_specs/`, `test/` on branch `claude/fix/first-round-test-defects`. Items marked **⚠ Verify** are behaviours where the code and a spec/expectation may differ, or that cannot be confirmed from code alone.

---

## 1. Test setup

| Item | Detail |
|---|---|
| Platforms | Android (incl. API 31+ for exact-alarm permission), iOS |
| Devices | At least one small phone (overflow checks) and one large phone |
| Locales | English (`.` decimal) and a comma-decimal locale (e.g. de/fr) |
| Reset state | Settings → *Clear local history* clears logs only. For a true first-run, uninstall/reinstall (or clear app data) |
| Time-dependent tests | Change device clock/timezone for day rollover, wake/sleep window, rolling 7-day checks |
| Automated tests | `flutter test` (files: `test/hydrio_test.dart`, `export_test.dart`, `settings_test.dart`, `reminder_progress_test.dart`, `reminder_times_test.dart`, `reminder_refresh_test.dart`, `widget_test.dart`, `history_average_test.dart`, `adjustments_test.dart`, `adjust_today_ui_test.dart`) |

---

## 2. App flow overview

`Splash (~2.6 s)` → if onboarding incomplete: `Welcome` → `Setup 1/3 → 2/3 → 3/3` → `Home`; otherwise straight to `Home`.

`Home` = bottom tab bar with **Today · History · Settings** (state preserved between tabs via IndexedStack). Secondary screens: Add Water, Export Summary, Privacy & About.

---

## 3. Features and test cases

### 3.1 Splash screen
Animated branding for ~2.6 s, then a 600 ms transition to Welcome or Home.

| ID | Test | Expected |
|---|---|---|
| SPL-01 | Cold start, first install | Splash plays, then Welcome |
| SPL-02 | Cold start after onboarding | Splash plays, then Home (Today tab); Welcome never shown |
| SPL-03 | Dark and light system theme | Splash legible in both |

### 3.2 Welcome screen
Logo, "Hydrio", tagline "Stay hydrated, every day.", "Private · Offline · Simple", **Get Started** CTA, caption "Your data stays on your phone."

| ID | Test | Expected |
|---|---|---|
| WEL-01 | All copy present | Matches above |
| WEL-02 | Tap *Get Started* | Opens Setup step 1 of 3 |
| WEL-03 | CTA size | Full width, height ≥ 52 dp, radius 12–16 dp |
| WEL-04 | Android back on Welcome | App exits; no back-navigation to Splash |
| WEL-05 | Kill app mid-onboarding, relaunch | Welcome shown again (onboarding not complete) |

### 3.3 Onboarding / Setup (3 steps)
Header "Set up Hydrio", "Step N of 3", progress bar.

**Step 1 – Personal details:** Gender (Female / Male / Other), Age (13–100; typed or ± stepper).
**Step 2 – Schedule:** Wake-up time, Sleep time, Reminder interval (60 / 90 / 120 / 180 min; default 90).
**Step 3 – Cup size:** Preset chips plus *Custom* (1–2000 ml). Daily target is shown/confirmed here.
On the last step, **Start Tracking** shows a "Stay on track with reminders" explainer (*Not now* / *Continue*); *Continue* triggers the OS notification (and Android exact-alarm) permission request.

| ID | Test | Expected |
|---|---|---|
| ONB-01 | Continue on step 1 with no gender | Error "Please select your gender"; stays on step |
| ONB-02 | Continue with empty age | "Please enter your age" |
| ONB-03 | Age `12`, `101`, `abc`, `3.5` | Error: "Age must be between 13 and 100" / "Please enter a valid whole number" |
| ONB-04 | Age `13` and `100` | Accepted (boundaries) |
| ONB-05 | Age stepper at 13 / 100 | `−` disabled at 13; `+` disabled at 100 |
| ONB-06 | Back arrow on step 2/3 | Returns to previous step, values retained |
| ONB-07 | Reminder interval chips | Single selection; default 90 min |
| ONB-08 | Custom cup `0`, `2001`, empty | Errors: "Please enter a cup size" / "Size must be between 1 and 2000 ml" |
| ONB-09 | Custom cup `1` and `2000` | Accepted |
| ONB-10 | Target shown per gender | Female 2,200 mL · Male 3,000 mL · Other 2,500 mL; **age has no effect** |
| ONB-11 | *Start Tracking* → explainer → *Continue* | OS permission prompt; after grant, lands on Home with reminders scheduled |
| ONB-12 | *Start Tracking* → *Not now* | No permission prompt; onboarding still completes; Home shown |
| ONB-13 | Deny OS permission | App continues; no crash; no reminders delivered |
| ONB-14 | Relaunch after completing | Skips Welcome/Setup |
| ONB-15 | Entered values persisted | Settings screen shows the same gender, age, window, cup size, target |

### 3.4 Today screen
Greeting (Good Morning < 12:00, Afternoon < 17:00, else Evening), tagline, water-bowl/progress visual with percentage and `consumed / target`, headline + remaining amount, Quick-add chips, **+ Add Water** button, settings-gear shortcut.

Headline thresholds (`progressHeadline`): < 50 % "Let's get started"; 50–79 % "Good progress!"; 80–99 % "Almost there!"; ≥ 100 % "Goal reached! 🎉".

| ID | Test | Expected |
|---|---|---|
| HOME-01 | Fresh day, no logs | 0 %, `0 / target`, "Let's get started" |
| HOME-02 | Tap each Quick-add chip (100/200/250/500 + cup size) | Logs immediately; snackbar "Logged X of water! 💧"; ring/bowl, % and remaining update |
| HOME-03 | Headline at 49 %, 50 %, 79 %, 80 %, 99 %, 100 % | Switches exactly at thresholds |
| HOME-04 | Exceed target (e.g. 130 %) | Shows goal reached; % handling of >100 % does not break layout |
| HOME-05 | Rapid repeated chip taps | Each tap logged once; no crash/duplicates beyond taps made |
| HOME-06 | Quick-add chip labels in each unit | ml, L or fl oz formatted correctly |
| HOME-07 | Chip for user's cup size | Present; no duplicate when equal to a preset |
| HOME-08 | + Add Water | Opens Add Water screen |
| HOME-09 | Gear icon | Switches to/opens Settings |
| HOME-10 | Day rollover (past midnight, app kept open / resumed) | Counter resets for the new day; yesterday kept in History |
| HOME-11 | Change target in Settings, return to Today | Target and % recomputed immediately |
| HOME-12 | Greeting boundaries 11:59/12:00, 16:59/17:00 | Correct greeting |

### 3.5 Add Water screen
Large live amount display, presets (100, 200, 250 mL cups; 500 mL; 750 mL "Bottle"), **Custom** chip with numeric field and **Add** button. Presets log immediately and close the screen; custom requires Add.

| ID | Test | Expected |
|---|---|---|
| ADD-01 | Tap a preset | Logs once, snackbar shown, screen pops |
| ADD-02 | Double-tap a preset quickly | Only one log (debounce lock) |
| ADD-03 | Select Custom | Input field appears; Add disabled until valid |
| ADD-04 | Empty custom | "Please enter an amount" |
| ADD-05 | `0`, `-5`, `abc` | "Please enter a positive number" / input filtered |
| ADD-06 | `1` and `2000` ml | Accepted |
| ADD-07 | `2001` ml | "Amount must be between 1 and 2000 ml" |
| ADD-08 | Decimal `0.5` with comma and dot (comma locale) | Both parsed; no crash |
| ADD-09 | Unit = litres/oz | Label "Custom amount (L/fl oz)"; value converted to whole mL when saved; limits shown in the active unit |
| ADD-10 | Live amount display | Reflects selected preset/typed value in current unit |
| ADD-11 | Back arrow without Add | Nothing logged |
| ADD-12 | Keyboard open on small screen | No overflow; field and Add visible |
| ADD-13 | Logged entry time | Uses device local time; appears in today's total and History |

### 3.6 History screen
Segmented **Daily / Weekly / Monthly**, bar chart with dashed target line, stat cards (Goal met · Below goal · Average daily intake), and **Export/Email summary** button. Empty state: "No intake logged yet. Start tracking today! 💧"

- Daily: 2-hour slots for today. Weekly: Monday–Sunday (future days empty). Monthly: day 1 to last day of month.
- Bar is green when ≥ target, blue otherwise.

| ID | Test | Expected |
|---|---|---|
| HIS-01 | Switch Daily/Weekly/Monthly | Chart, axis labels, target label and cards all update |
| HIS-02 | Daily slot grouping | Log at 01:59 vs 02:00 lands in the correct 2-hour slot |
| HIS-03 | Weekly week start | Monday first; future days show no bar and aren't counted as missed |
| HIS-04 | Monthly with 28/30/31-day months | Correct number of bars/labels |
| HIS-05 | Bar colour at 99 % vs 100 % | Blue vs green |
| HIS-06 | Goal met / Below goal counts | Match daily summaries; today counted by live total |
| HIS-07 | Average daily intake | Total ÷ days from the first day of use (or period start, if later) to today. Skipped days count as 0; days before first use are excluded. Formatted in current unit with suffix |
| HIS-08 | Target label | Daily view: today's target (including any adjustment). Weekly/Monthly: base target |
| HIS-09 | No data | Empty-state message; no chart crash |
| HIS-10 | Add water then open History | New amount reflected without restart |
| HIS-11 | Target changed mid-week | Past days use the target stored that day |
| HIS-12 | Export button | Opens Export Summary with the active period preselected |
| HIS-13 | Small screen / large font | Scrollable; no overflow |

#### Editing and deleting drinks
Today lists today's drinks, and History → **View and edit drinks** lists every day. Tap a drink to edit its amount (1–2000 mL). Swipe it left, or tap the bin, to delete it; a confirmation is shown, then **Undo**. A past day is recalculated against the target it had on that day.

| ID | Test | Expected |
|---|---|---|
| LOG-E1 | Edit a drink | Total, ring and remaining update |
| LOG-E2 | Edit to blank, `0` or `2001` | Error shown; original kept |
| LOG-E3 | Delete, then **Keep** | Drink kept |
| LOG-E4 | Delete, confirm, then **Undo** | Drink removed, then restored |
| LOG-E5 | Delete from a past day that met its goal | Day becomes Missed in History and exports |

### 3.7 Export Summary screen
Fields: email ("Send summary to", optional, prefilled from Settings), Period (Daily/Weekly/Monthly), Format (Email text / CSV file), live Preview, **OPEN SHARE SHEET**.

Behaviour: Email-text + valid email → mailto intent (snackbar "Opening mail application… ✉️"); if no mail app → falls back to share sheet with message. CSV → share sheet with `hydrio_export_YYYYMMDD.csv`. Invalid email → "Please enter a valid email address."

| ID | Test | Expected |
|---|---|---|
| EXP-01 | Prefill | Email prefilled from Settings export email |
| EXP-02 | Default period | Matches History's active period; default format *Email text* |
| EXP-03 | Invalid email (`abc`, `a@b`) | Error shown on leaving the field, not while typing; share blocked |
| EXP-04 | Empty email | Allowed (optional) → share sheet |
| EXP-05 | Preview – Daily/Weekly/Monthly (email) | Subject + body per period: summary block, daily breakdown (W/M), individual logs, footer "Sent from Hydrio…" |
| EXP-06 | Preview – CSV | `=== DAILY SUMMARIES ===` and `=== INDIVIDUAL INTAKE LOGS ===` sections; summaries end with `Exercise (min)`, `Hot Day`, `Extra (unit)` |
| EXP-07 | Units in export | ml → integers; L → up to 3 decimals, trailing zeros trimmed; fl oz → 1 decimal. Header shows unit |
| EXP-08 | Decimal separator | Always `.` regardless of device locale |
| EXP-09 | No records for period | "No hydration records found for this period." |
| EXP-10 | Email text + valid email, mail app present | Mail composer opens with subject and body |
| EXP-11 | Email text + valid email, no mail app | Message "No mail app is set up…" and share sheet opens |
| EXP-12 | CSV share | Share sheet shows CSV attachment; file opens correctly in a spreadsheet |
| EXP-13 | Share failure | "Could not open the share options. Please try again." |
| EXP-14 | Cancel share sheet | Returns to screen, no crash |
| EXP-15 | Privacy footer | "Your data privacy is our priority. Nothing is stored on our servers." |
| EXP-16 | Weekly/Monthly stats | Daily average, total and "Days met" are correct and match History for the same period, including a skipped day (listed as Missed with 0 in email and CSV) |

### 3.8 Settings screen
Sections: **Schedule** (Gender, Age) · **Hydration Goals** (Daily Target, Reminder window, Cup/Bottle size) · **Preferences** (Use litres, Notifications, Silent reminders, Dark mode, Export email, Privacy & About) · **Clear local history** (destructive) · privacy note.

| ID | Test | Expected |
|---|---|---|
| SET-01 | Render | All rows, correct current values |
| SET-02 | Change gender (no manual override) | Target auto-resets to recommended (F 2200 / M 3000 / O 2500) |
| SET-03 | Change gender/age **with** manual override | Dialog "Reset Daily Target?": *Reset to Auto* resets target + clears override; *Keep Custom* keeps custom target |
| SET-04 | Age picker | Persists; does not change the target |
| SET-05 | Edit Daily Target `499`, `500`, `6000`, `6001`, `0`, empty, text | Valid only 500–6000 mL (shown in active unit); error "Target must be between …" / "Please enter a valid amount" |
| SET-06 | Valid custom target saved | Sets manual override; Today % uses new target |
| SET-07 | Reminder window: awake < 4 h | Error "Awake window must be at least 4 hours" |
| SET-08 | Reminder window: awake > 20 h | Error "Awake window cannot exceed 20 hours" |
| SET-09 | Window crossing midnight (e.g. 22:00 → 06:00 is 8 h) | Handled; valid awake duration computed correctly |
| SET-10 | Cup size edit | Positive values only; converted to whole mL; reflected in Quick-add and default log |
| SET-11 | Use litres toggle | All volumes switch ml ↔ L app-wide; stored values unchanged |
| SET-12 | Notifications off | All reminders cancelled; on → rescheduled |
| SET-13 | Silent reminders | Switching uses the silent channel (no sound, low importance) |
| SET-14 | Dark mode toggle | Theme switches with ~600 ms transition; persists after restart |
| SET-15 | Export email: invalid / valid / blank | "Please enter a valid email address." for invalid, shown on Done or Save, not while typing; saved value shown, "Not set" when blank |
| SET-16 | Privacy & About | Opens Privacy & About (see 3.10) |
| SET-17 | Clear local history | Confirmation "Clear Local History?" (*Clear All* / *Keep Logs*); on confirm: logs and summaries deleted, **settings preserved**, success snackbar |
| SET-18 | Persistence | Kill and relaunch; all settings retained |
| SET-19 | Reminder interval | Settings row offers 60 / 90 / 120 / 180 min; saving reschedules reminders |
| SET-20 | **⚠ Verify** Unit options | Code supports `ml`, `l`, `oz`; Settings exposes only a litres toggle (oz not reachable from UI) |

### 3.9 Reminders & notifications
Reminders are local notifications scheduled between wake and sleep time at the chosen interval. Message text is dynamic: suggested amount (cup size, capped to remaining) and amount left today; goal reached → congratulating message. Reminders reschedule when settings change or a drink is logged. Android uses channel `hydrio_reminders_custom_sound` (sound `water_droplet`) or `hydrio_reminders_silent`; iOS uses `water_droplet.wav`.

| ID | Test | Expected |
|---|---|---|
| REM-01 | Permission flow first run | Prompt only after onboarding explainer; returning users re-checked quietly |
| REM-02 | Reminders fire at interval inside wake→sleep window only | None before wake, none after sleep |
| REM-03 | No reminders scheduled in the past | After wake time passes, first reminder is the next interval slot |
| REM-04 | Text contains suggested amount and remaining | e.g. "Time for ~250 ml – you're 1,500 ml from today's goal…" in the user's unit |
| REM-05 | Suggestion never exceeds remaining | Remaining 120, cup 250 → "~120" |
| REM-06 | Goal reached | One congratulatory notification per day, when a drink first reaches the target; no more reminders that day |
| REM-07 | Log a drink | Pending reminders updated with new remaining amount |
| REM-08 | Notifications off | Nothing delivered; pending list empty |
| REM-09 | Custom sound plays | Water droplet chime (~0.25 s) when Silent off |
| REM-10 | Silent reminders on | Notification shown without sound/vibration per config |
| REM-11 | Device in DND/silent | OS setting wins; notification shown silently |
| REM-12 | Missing sound resource | Falls back to default system sound; still delivered |
| REM-13 | Android 12+ exact alarms denied | App doesn't crash; behaviour degrades gracefully |
| REM-14 | Reboot device / force-stop app | **⚠ Verify** reminders persist/return as expected |
| REM-15 | Change timezone | **⚠ Verify** schedule follows local time |
| REM-16 | Tap notification | App opens (Today) |

### 3.10 Privacy & About
Header "Privacy & About", "Your Privacy Comes First", five points (no sign-up, no data shared, no personal tracking, data safe on device, leave anytime and clear data), "ABOUT HYDRIO" blurb.

| ID | Test | Expected |
|---|---|---|
| PRV-01 | Open from Settings | Content renders; back returns to Settings |
| PRV-02 | Light/dark themes, small screens | No overflow, legible |

### 3.11 Weekly hydration background colour
Rolling 7-day window (today + previous 6): score = Σ intake ÷ Σ target. `< 50 %` LOW (earthy brown), `50–79 %` MID (neutral slate), `≥ 80 %` HIGH (sky blue). Background, app bar and panels animate over 600 ms (easeInOut). Not applied before onboarding is complete.

| ID | Test | Expected |
|---|---|---|
| BG-01 | Score 49 / 50 / 79 / 80 % | LOW / MID / MID / HIGH |
| BG-02 | Transition between levels | Smooth 600 ms animation, no flash |
| BG-03 | Window rolls over (no Monday reset) | Level uses last 7 days continuously |
| BG-04 | Applied on Today, History, Settings | Consistent on all three |
| BG-05 | Light and dark mode × 3 levels | Text contrast remains readable (6 combos) |
| BG-06 | New user, no data | Defaults to MID when total target is 0; verify sensible first-day appearance |
| BG-07 | Clear history | Level recomputes |

### 3.12 Exercise and hot-day adjustments
**Adjust today** card on the Today screen opens a sheet: exercise chips (None, 15, 30, 45, 60, Custom 0–240), **Hot day** switch, live preview, **Save**. Exercise adds 350 mL per 30 minutes (rounded to 50 mL), a hot day adds 500 mL, and adjustments never raise the target above 6,000 mL. The saved daily target does not change. See `_specs/exercise-hot-day-adjustments.md`.

| ID | Test | Expected |
|---|---|---|
| ADJ-01 | Fresh day | Card reads "Exercised or hot day? Adjust today's goal" |
| ADJ-02 | Base 2,200: 30 min / 45 min | Today 2,550 / 2,750 mL |
| ADJ-03 | Base 3,000: 60 min + Hot day | +1,200 → 4,200 mL |
| ADJ-04 | Base 5,500: 60 min + Hot day | +500 → 6,000 mL; cap note in sheet |
| ADJ-05 | Base 6,000: any adjustment | Card says "Already at the daily maximum"; target unchanged; no email note; CSV records minutes/hot day |
| ADJ-06 | Custom empty, `-5`, `2.5`, `241`, `abc` | "Enter minutes between 0 and 240"; Save disabled |
| ADJ-07 | Close sheet without Save | Nothing changes |
| ADJ-08 | Save, then remove all | Message "Today's goal is now X. Sip at your own pace! 💧", then "Back to your usual goal." |
| ADJ-09 | Meet goal, then raise it | Back to in progress with new remaining; removing it shows goal reached |
| ADJ-10 | Log, delete, change gender/target after saving | Adjustment stays; applied on the new base |
| ADJ-11 | Kill and relaunch; restart device | Adjustment retained |
| ADJ-12 | Next day (app closed, open, or resumed) | Target back to base; yesterday keeps its own target in History and exports |
| ADJ-13 | Cross midnight with sheet open, then Save | Nothing saved to either day; sheet resets with "It's a new day!" message |
| ADJ-14 | Reminders after saving | Today's use today's target; later days use the base target |
| ADJ-15 | Clear local history | Adjustment removed; reminders use the base target |
| ADJ-16 | Upgrade over the previous build | All logs and history retained; no past day shows as adjusted |
| ADJ-17 | Each unit (mL, L, fl oz) | Card, sheet, tooltip, email and CSV in that unit |
| ADJ-18 | Light/dark × 3 weekly backgrounds; small phone, large text, keyboard; screen reader; reduced motion | Legible, scrollable, announced |

### 3.13 Data, units, and persistence (cross-cutting)

| ID | Test | Expected |
|---|---|---|
| DAT-01 | Unit conversions | 1 fl oz = 29.57 mL (factor 0.033814 fl oz/mL); round-trip stays within rounding of 1 mL |
| DAT-02 | Comma/dot decimal input in every numeric field | Both accepted |
| DAT-03 | Daily summary status | `success` at ≥ target, else `missed` |
| DAT-04 | Logging across midnight | Entry belongs to the day it was logged on |
| DAT-05 | Offline | Every feature works in airplane mode (except opening mail/share targets) |
| DAT-06 | Large dataset (e.g. 1+ year of logs) | History/Export remain responsive |
| DAT-07 | App update/restart | Data and settings retained |

### 3.14 Visual / accessibility / non-functional

| ID | Test | Expected |
|---|---|---|
| UI-01 | Touch targets | Buttons ≥ 48 dp (primary CTAs ≥ 52 dp) |
| UI-02 | Body font | ≥ 16 pt; layouts survive OS large-text setting |
| UI-03 | Colour use | Green only for goal-met; red only for destructive actions |
| UI-04 | Light/dark/system theme | All screens correct; system mode follows OS live |
| UI-05 | Orientation | **⚠ Verify** portrait only vs rotation behaviour |
| UI-06 | Screen reader | Labels on icons, chips, chart summary |
| UI-07 | Tab switching | Preserves scroll/state; no rebuild flicker |
| UI-08 | Performance | Cold start under a few seconds; no jank on bowl/ring animation |

---

## 4. Known gaps / things to confirm with the team

1. The `oz` unit exists in logic but isn't selectable in Settings (SET-20).
2. Two target definitions exist: `spec` text for weekly threshold describes age adjustments (±100 mL), but the implemented target is gender-only (Female 2,200 / Male 3,000 / Other 2,500). QA should test against the **implemented** behaviour (ONB-10, SET-04).
3. Setup spec text mentions 5 steps; the implementation has 3.
4. `Daily summary` target fallback in email export uses 2,000 mL when no data exists.

---

## 5. Regression checklist (smoke, ~10 min)

- [ ] Fresh install → Welcome → complete 3 steps → Home
- [ ] Quick-add 250 mL, custom 300 mL → Today total = 550 mL
- [ ] History Daily/Weekly/Monthly show the entries
- [ ] Export Email text and CSV previews correct; share sheet opens
- [ ] Settings: change gender, target, window, litres, dark mode; relaunch and confirm persistence
- [ ] Notification arrives with correct text and sound; silent mode quiet
- [ ] Clear local history keeps settings and empties History
- [ ] Background colour changes after crossing 50 % / 80 % weekly threshold
