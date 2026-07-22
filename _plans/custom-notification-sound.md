# Implementation Plan - Custom Notification Sound for Reminders

Implement a unique, recognizable custom sound for reminder notifications so that users can instantly identify them. This plan covers generating a high-quality synthesized water droplet audio file, placing it in the correct Android and iOS native resource folders, configuring the local notifications library to use this file, and updating the Android channel ID to force the OS to register the new configuration.

## User Review Required

> [!NOTE]
> - Custom notification sounds must be stored in native platform resource directories:
>   - **Android**: `android/app/src/main/res/raw/water_droplet.wav`
>   - **iOS**: `ios/Runner/water_droplet.wav`
> - To play a custom sound on Android, we must register a **new** notification channel. If we reuse the existing `hydrio_reminders_loud` channel, Android will ignore the new sound settings because notification channel configurations are cached and immutable once created on a device.
> - Toggling "Silent Reminders" will correctly bypass the custom sound by scheduling notifications on the silent channel instead.

---

## Proposed Changes

### Platform Resources Layer

We will write a python script `scratch/generate_droplet.py` that uses Python's built-in `wave` and `struct` libraries to synthesize a clean, short water droplet sound (frequency sweep from 600 Hz to 1600 Hz over 0.25 seconds with exponential decay) and save it directly to the native resource paths:
- Create the target folder `android/app/src/main/res/raw/` if it does not exist.
- Generate and write `android/app/src/main/res/raw/water_droplet.wav`.
- Generate and write `ios/Runner/water_droplet.wav`.

---

### Notification Engine Integration Layer

#### [MODIFY] [notification_service.dart](file:///Users/rukshanmac/Project/SCIT/Hydrio/lib/core/notifications/notification_service.dart)
- Update `AndroidNotificationDetails`:
  - Change the channel ID from `hydrio_reminders_loud` to `hydrio_reminders_custom_sound`.
  - Change the channel name from `Hydrio Reminders` to `Hydrio Reminders (Custom Sound)`.
  - Change the channel description to `Reminders with a custom water droplet sound`.
  - Set the `sound` parameter to `const RawResourceAndroidNotificationSound('water_droplet')` when `settings.silentReminders` is false.
- Update `DarwinNotificationDetails`:
  - Set the `sound` parameter to `'water_droplet.wav'` when `settings.silentReminders` is false.

---

## Verification Plan

### Automated Tests
- Run all unit and widget tests using `flutter test` to ensure no regressions occur.

### Manual Verification
- Verify that the `water_droplet.wav` file is present in:
  - `android/app/src/main/res/raw/water_droplet.wav`
  - `ios/Runner/water_droplet.wav`
- Verify that the app compiles successfully for Android (`flutter build apk --debug` or similar) and iOS.
- Verify using logs or manual runs that scheduling calls register the new channel ID `hydrio_reminders_custom_sound`.
