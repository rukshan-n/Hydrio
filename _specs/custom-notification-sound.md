# Custom Notification Sound Spec

The Custom Notification Sound feature enhances the user experience by playing a unique, recognizable water droplet sound when hydration reminders are fired. This allows the user to immediately identify the reminder as a Hydrio water notification without looking at their device screen, encouraging a positive and seamless hydration habit.

## Feature Overview

By default, local notifications utilize the device's default notification sound. To build a unique brand identity and minimize notification fatigue, Hydrio will play a custom synthesized water droplet chime when:
1. Notifications are turned on (`notificationsOn` is `true`).
2. Reminders are not configured to be silent (`silentReminders` is `false`).

When silent reminders are enabled, notifications will display silently without playing the custom audio.

---

## Audio Asset Specifications

To ensure high-fidelity playback across all mobile platforms, the custom sound must adhere to standard physical and digital audio properties:
- **Sound Profile**: A clean, pleasant, non-intrusive synthesized water droplet chime. The audio begins at a lower frequency (~600 Hz) and sweeps quickly upwards to a higher frequency (~1600 Hz) over a short duration, accompanied by an exponential decay of the amplitude.
- **Duration**: ~0.25 seconds (extremely brief to avoid disruption).
- **Format**: `.wav` (uncompressed, PCM 16-bit, mono, 44.1 kHz sample rate). This format is universally supported across Android and iOS and requires no external decoders.

---

## Platform Resource Requirements

The custom sound file `water_droplet.wav` must be bundled within the platform-specific native resource folders:

### Android Resource Configuration
- The WAV file must be saved in the native Android resources under the `raw` directory: `android/app/src/main/res/raw/water_droplet.wav`.
- The local notifications service must reference the resource by its identifier name: `water_droplet`.

### iOS Resource Configuration
- The WAV file must be saved in the native iOS app bundle under the Runner folder: `ios/Runner/water_droplet.wav`.
- Xcode must package the file as an application resource so that the iOS system can locate it at runtime.

---

## State & Behavior Logic

- **Channel Registration (Android)**:
  - Android requires notifications to belong to a specific channel. Since channel properties (such as sound) are immutable once created, a new channel ID (`hydrio_reminders_custom_sound`) must be registered.
  - Reminders scheduled under the loud profile will use the new custom sound channel, while silent reminders will continue to use the low importance silent channel.
- **Darwin Notification Settings (iOS)**:
  - When scheduling reminders, the sound property must point directly to `'water_droplet.wav'` under the iOS notification options when silent reminders are disabled.
- **User Settings Integration**:
  - The notification scheduling engine must respect the `silentReminders` user setting. If the user toggles "Silent Reminders" in settings, the schedule must be updated to either use the custom sound channel or use a silent channel with no sound.

---

## Edge Cases & Guidelines

- **Silent / Do Not Disturb Mode**:
  - When the device is in Silent or Do Not Disturb mode, the OS-level settings must override the custom notification sound. The notification should display silently as per standard device behaviors.
- **Missing Resource Fallback**:
  - In the event that the native platform fails to find the custom sound resource, the local notification engine must gracefully fall back to the system's default notification sound, rather than failing to deliver the notification.
