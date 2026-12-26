import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/models/settings_model.dart';
import '../../core/utils/target_calculator.dart';
import '../../core/utils/email_utils.dart';
import '../../core/utils/volume_utils.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/hydrio_ui.dart';
import 'privacy_about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Common theme color references
  Color _getPanelColor(ThemeData theme) {
    return theme.cardTheme.color ?? (theme.brightness == Brightness.light
        ? const Color(0xffF2F5F8)
        : const Color(0xff1B2430));
  }

  Color _getInkColor(ThemeData theme) {
    return theme.textTheme.bodyMedium?.color ?? (theme.brightness == Brightness.light
        ? const Color(0xff1F2933)
        : const Color(0xffE8EDF2));
  }

  Color _getMutedColor(ThemeData theme) {
    return theme.textTheme.bodySmall?.color ?? (theme.brightness == Brightness.light
        ? const Color(0xff7B8794)
        : const Color(0xff9AA5B1));
  }

  Color _getDangerColor(ThemeData theme) {
    return theme.colorScheme.error;
  }

  // Turning reminders on asks for permission. If the phone refuses, the
  // switch stays off and the user is told where to allow them.
  Future<void> _setNotifications(HydrioProvider provider, bool on) async {
    if (on && !await NotificationService.instance.requestPermissions()) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Notifications are blocked'),
          content: const Text(
            "To get reminders, allow notifications for Hydrio in your phone's "
            'settings, then turn this on again. On Android, also allow '
            '"Alarms & reminders".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    await provider
        .updateSettings(provider.settings.copyWith(notificationsOn: on));
  }

  // A new gender changes the recommended target, so the user always decides
  // whether to apply it.
  Future<void> _handleGenderChange(
    HydrioProvider provider,
    String gender,
  ) async {
    if (gender == provider.settings.gender) return;

    final currentTarget = provider.calculatedDailyTarget;
    final recommendedTarget = recommendedDailyTargetMl(gender);
    var useRecommended = true;

    // Nothing to ask if the target already matches the recommendation.
    if (currentTarget != recommendedTarget) {
      final answer = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _buildConfirmDialog(
          context,
          title: 'Update Daily Target?',
          message:
              'The recommended daily target for your new gender setting ($gender) is ${provider.formatVolume(recommendedTarget)}. Your current target is ${provider.formatVolume(currentTarget)}. Do you want to update it?',
          confirmLabel: 'Update',
          cancelLabel: 'Keep Current',
          isDestructive: false,
        ),
      );
      useRecommended = answer == true;
    }

    // A kept target is stored as a manual one so it is not recalculated.
    await provider.updateSettings(provider.settings.copyWith(
      gender: gender,
      dailyTargetMl: useRecommended ? recommendedTarget : currentTarget,
      manualOverride: !useRecommended,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<HydrioProvider>();
    final settings = provider.settings;
    final palette = AppPalette.of(context);
    final isDarkMode = settings.theme == 'dark' ||
        (settings.theme == 'system' &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            // With extendBody, this inset is the height of the tab bar.
            MediaQuery.paddingOf(context).bottom + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6, bottom: 8),
                child: Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
              _buildSectionTitle('Schedule', palette),
              _buildGroup([
                _buildSettingRow(
                  icon: Icons.wc,
                  label: 'Gender',
                  value: settings.gender,
                  onTap: () => _showGenderPicker(context, provider, settings),
                ),
                _buildSettingRow(
                  icon: Icons.family_restroom,
                  label: 'Age',
                  value: '${settings.age}',
                  onTap: () => _showAgePicker(context, provider, settings),
                ),
              ]),
              _buildSectionTitle('Hydration Goals', palette),
              _buildGroup([
                _buildSettingRow(
                  icon: Icons.local_drink,
                  label: 'Daily Target',
                  value: provider.formatVolume(settings.dailyTargetMl),
                  onTap: () => _showDailyTargetPicker(context, provider, settings),
                ),
                _buildSettingRow(
                  icon: Icons.alarm,
                  label: 'Reminder window',
                  value: '${settings.wakeTime}-${settings.sleepTime}',
                  onTap: () => _showReminderWindowPicker(context, provider, settings),
                ),
                _buildSettingRow(
                  icon: Icons.timer_outlined,
                  label: 'Reminder interval',
                  value: '${settings.reminderIntervalMin} min',
                  onTap: () => _showReminderIntervalPicker(context, provider, settings),
                ),
                _buildSettingRow(
                  icon: Icons.sports_bar,
                  label: 'Cup/Bottle size',
                  value: provider.formatVolume(settings.cupSizeMl),
                  onTap: () => _showCupSizePicker(context, provider, settings),
                ),
              ]),
              _buildSectionTitle('Preferences', palette),
              _buildGroup([
                _buildToggleRow(
                  icon: Icons.straighten,
                  label: 'Use litres',
                  subtitle: 'Show values in litres instead of ml',
                  value: settings.unit == 'l',
                  onChanged: (v) =>
                      provider.updateSettings(settings.copyWith(unit: v ? 'l' : 'ml')),
                ),
                _buildToggleRow(
                  icon: Icons.notifications,
                  label: 'Notifications',
                  subtitle: 'Get reminders and updates',
                  value: settings.notificationsOn,
                  onChanged: (v) => _setNotifications(provider, v),
                ),
                _buildToggleRow(
                  icon: Icons.notifications_off,
                  label: 'Silent reminders',
                  subtitle: 'Vibrate instead of sound',
                  value: settings.silentReminders,
                  onChanged: (v) =>
                      provider.updateSettings(settings.copyWith(silentReminders: v)),
                ),
                _buildToggleRow(
                  icon: Icons.nightlight_round,
                  label: 'Dark mode',
                  subtitle: 'Use dark theme',
                  value: isDarkMode,
                  onChanged: (v) =>
                      provider.updateSettings(settings.copyWith(theme: v ? 'dark' : 'light')),
                ),
              ]),
              _buildSectionTitle('More', palette),
              _buildGroup([
                _buildSettingRow(
                  icon: Icons.mail_outline,
                  label: 'Export email',
                  value: settings.exportEmail.isNotEmpty ? settings.exportEmail : 'Not set',
                  onTap: () => _showExportEmailPicker(context, provider, settings),
                ),
                _buildSettingRow(
                  icon: Icons.verified_user_outlined,
                  label: 'Privacy & About',
                  value: '',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacyAboutScreen()),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              InkWell(
                onTap: () => _showClearHistoryConfirmation(context, provider),
                borderRadius: BorderRadius.circular(26),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: _getDangerColor(theme).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: _getDangerColor(theme).withValues(alpha: 0.3),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Clear local history',
                    style: TextStyle(
                      color: _getDangerColor(theme),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Your data stays on your phone.',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String text, AppPalette palette) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.muted,
          ),
        ),
      );

  Widget _buildGroup(List<Widget> rows) {
    final theme = Theme.of(context);
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) children.add(_buildDivider(theme));
      children.add(rows[i]);
    }
    return SoftCard(
      radius: 20,
      padding: EdgeInsets.zero,
      child: Column(children: children),
    );
  }

  // --- Setting Row Builder ---
  Widget _buildSettingRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              IconBadge(icon: icon, size: 38),
              const SizedBox(width: 14),
              // The label takes the spare width, which keeps the value and
              // arrow against the right edge.
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 12),
                // Capped so that a long value, such as an email address,
                // cannot squeeze out the label.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.45,
                  ),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: palette.muted,
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 20, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToggleRow({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            IconBadge(icon: icon, size: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(color: palette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF3F93F7),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: palette.divider,
              trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(ThemeData theme) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 66,
      color: theme.brightness == Brightness.light
          ? Colors.black.withValues(alpha: 0.05)
          : Colors.white.withValues(alpha: 0.06),
    );
  }

  // --- Reusable Styled Dialog Wrapper ---
  Widget _buildDialogWrapper({
    required String title,
    required Widget content,
    required VoidCallback onSave,
    String saveLabel = 'Save',
  }) {
    final theme = Theme.of(context);
    return Dialog(
      shape: theme.dialogTheme.shape ??
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      backgroundColor: theme.scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: _getInkColor(theme),
              ),
            ),
            const SizedBox(height: 20),
            content,
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: _getMutedColor(theme),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(80, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.brightness == Brightness.light
                        ? Colors.white
                        : Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  onPressed: onSave,
                  child: Text(
                    saveLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Confirmation Dialog ---
  Widget _buildConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    required bool isDestructive,
  }) {
    final theme = Theme.of(context);
    final confirmColor = isDestructive ? _getDangerColor(theme) : theme.colorScheme.primary;

    return Dialog(
      shape: theme.dialogTheme.shape ??
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      backgroundColor: theme.scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: _getInkColor(theme),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                fontSize: 16,
                color: _getMutedColor(theme),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    cancelLabel,
                    style: TextStyle(
                      color: _getMutedColor(theme),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(80, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    backgroundColor: confirmColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    confirmLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Gender Picker Modal ---
  void _showGenderPicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    String localGender = settings.gender;
    final List<String> genders = ['Female', 'Male', 'Other'];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return _buildDialogWrapper(
              title: 'Select Gender',
              content: Row(
                children: genders.map((g) {
                  final isSelected = localGender == g;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: InkWell(
                        onTap: () => setModalState(() => localGender = g),
                        borderRadius: BorderRadius.circular(12.0),
                        child: Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primary
                                : _getPanelColor(Theme.of(context)),
                            borderRadius: BorderRadius.circular(12.0),
                            border: isSelected
                                ? null
                                : Border.all(
                                    color: _getMutedColor(Theme.of(context)).withOpacity(0.2),
                                  ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            g,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : _getInkColor(Theme.of(context)),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              onSave: () {
                Navigator.of(context).pop();
                _handleGenderChange(provider, localGender);
              },
            );
          },
        );
      },
    );
  }

  // --- Age Picker Modal ---
  void _showAgePicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    int localAge = settings.age;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return _buildDialogWrapper(
              title: 'Select Age',
              content: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: localAge > 13
                        ? () => setModalState(() => localAge--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline, size: 36),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 24),
                  Text(
                    '$localAge',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 24),
                  IconButton(
                    onPressed: localAge < 100
                        ? () => setModalState(() => localAge++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline, size: 36),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
              onSave: () {
                Navigator.of(context).pop();
                // Age does not affect the daily target, so just save it.
                provider.updateSettings(settings.copyWith(age: localAge));
              },
            );
          },
        );
      },
    );
  }

  // --- Daily Target Picker Modal ---
  void _showDailyTargetPicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    final TextEditingController targetController = TextEditingController();
    String? localError;

    // Convert existing target for controller presentation
    final isOz = settings.unit == 'oz';
    final isL = settings.unit == 'l';
    targetController.text = mlToInputText(settings.dailyTargetMl, settings.unit);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return _buildDialogWrapper(
              title: 'Edit Daily Target',
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: targetController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: decimalInputFormatters,
                    decoration: InputDecoration(
                      hintText: 'Enter target',
                      suffixText: provider.unitSuffix,
                      errorText: localError,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                    ),
                    onChanged: (val) {
                      final double? parsed = parseDecimalInput(val);
                      if (parsed == null || parsed <= 0) {
                        setModalState(() => localError = 'Please enter a valid amount');
                        return;
                      }

                      final ml = unitToMl(parsed, settings.unit);

                      if (ml < 500 || ml > 6000) {
                        // Dynamic bounds formatting based on user unit preference
                        String limitStr = '500 mL – 6,000 mL';
                        if (isL) {
                          limitStr = '0.5 L – 6.0 L';
                        } else if (isOz) {
                          limitStr = '${provider.toOz(500).toStringAsFixed(1)} fl oz – ${provider.toOz(6000).toStringAsFixed(1)} fl oz';
                        }
                        setModalState(() {
                          localError = 'Target must be between $limitStr';
                        });
                      } else {
                        setModalState(() => localError = null);
                      }
                    },
                  ),
                ],
              ),
              onSave: () {
                final double? parsed = parseDecimalInput(targetController.text);
                if (parsed == null || parsed <= 0) return;

                final ml = unitToMl(parsed, settings.unit);

                if (ml < 500 || ml > 6000) return;

                provider.updateSettings(settings.copyWith(
                  dailyTargetMl: ml,
                  manualOverride: true,
                ));
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  // --- Reminder Window Picker Modal ---
  void _showReminderWindowPicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    String localWake = settings.wakeTime;
    String localSleep = settings.sleepTime;
    String? localError;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // Sane bounds validation check
            void validateTimes() {
              try {
                final wakeParts = localWake.split(':');
                final sleepParts = localSleep.split(':');

                final wakeMin = int.parse(wakeParts[0]) * 60 + int.parse(wakeParts[1]);
                final sleepMin = int.parse(sleepParts[0]) * 60 + int.parse(sleepParts[1]);

                var awakeDurationMin = sleepMin - wakeMin;
                if (sleepMin < wakeMin) {
                  awakeDurationMin = (24 * 60 - wakeMin) + sleepMin;
                }

                if (awakeDurationMin < 4 * 60) {
                  setModalState(() => localError = 'Awake window must be at least 4 hours');
                } else if (awakeDurationMin > 20 * 60) {
                  setModalState(() => localError = 'Awake window cannot exceed 20 hours');
                } else {
                  setModalState(() => localError = null);
                }
              } catch (_) {
                setModalState(() => localError = 'Invalid time bounds');
              }
            }

            Future<void> pickTime(bool isWake) async {
              final activeTime = isWake ? localWake : localSleep;
              final parts = activeTime.split(':');
              final tod = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));

              final picked = await showTimePicker(
                context: context,
                initialTime: tod,
              );

              if (picked != null) {
                final hourStr = picked.hour.toString().padLeft(2, '0');
                final minStr = picked.minute.toString().padLeft(2, '0');
                setModalState(() {
                  if (isWake) {
                    localWake = '$hourStr:$minStr';
                  } else {
                    localSleep = '$hourStr:$minStr';
                  }
                });
                validateTimes();
              }
            }

            return _buildDialogWrapper(
              title: 'Reminder Schedule',
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => pickTime(true),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Text('WAKE UP'),
                              const SizedBox(height: 8),
                              Text(
                                localWake,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => pickTime(false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Text('SLEEP'),
                              const SizedBox(height: 8),
                              Text(
                                localSleep,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (localError != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      localError!,
                      style: TextStyle(
                        color: _getDangerColor(Theme.of(context)),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
              onSave: () {
                if (localError != null) return;
                provider.updateSettings(settings.copyWith(
                  wakeTime: localWake,
                  sleepTime: localSleep,
                ));
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  // --- Reminder Interval Picker Modal ---
  void _showReminderIntervalPicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    int localInterval = settings.reminderIntervalMin;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return _buildDialogWrapper(
              title: 'Reminder Interval',
              content: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  // The same choices as onboarding.
                  for (final minutes in const [60, 90, 120, 180])
                    ChoiceChip(
                      label: Text('$minutes min'),
                      selected: localInterval == minutes,
                      onSelected: (_) =>
                          setModalState(() => localInterval = minutes),
                    ),
                ],
              ),
              onSave: () {
                Navigator.of(context).pop();
                provider.updateSettings(
                    settings.copyWith(reminderIntervalMin: localInterval));
              },
            );
          },
        );
      },
    );
  }

  // --- Cup / Bottle Size Picker Modal ---
  void _showCupSizePicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    final TextEditingController controller = TextEditingController();
    String? localError;

    controller.text = mlToInputText(settings.cupSizeMl, settings.unit);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return _buildDialogWrapper(
              title: 'Edit Custom Cup Size',
              content: TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: decimalInputFormatters,
                decoration: InputDecoration(
                  hintText: 'Enter cup size',
                  suffixText: provider.unitSuffix,
                  errorText: localError,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
                onChanged: (val) {
                  final double? parsed = parseDecimalInput(val);
                  if (parsed == null || parsed <= 0) {
                    setModalState(() => localError = 'Must be a positive amount');
                    return;
                  }

                  final ml = unitToMl(parsed, settings.unit);

                  if (ml <= 0) {
                    setModalState(() => localError = 'Cup size must be greater than 0');
                  } else {
                    setModalState(() => localError = null);
                  }
                },
              ),
              onSave: () {
                final double? parsed = parseDecimalInput(controller.text);
                if (parsed == null || parsed <= 0) return;

                final ml = unitToMl(parsed, settings.unit);

                if (ml <= 0) return;

                provider.updateSettings(settings.copyWith(cupSizeMl: ml));
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  // --- Export Email Picker Modal ---
  void _showExportEmailPicker(
    BuildContext context,
    HydrioProvider provider,
    HydrioSettings settings,
  ) {
    final TextEditingController controller = TextEditingController(text: settings.exportEmail);
    String? localError;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // Reported once typing is finished, not on every keystroke.
            bool checkEmail() {
              final val = controller.text.trim();
              final valid = val.isEmpty || isValidEmail(val); // may be cleared
              setModalState(
                  () => localError = valid ? null : emailErrorMessage);
              return valid;
            }

            return _buildDialogWrapper(
              title: 'Export Email',
              content: TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: 'Enter email address',
                  errorText: localError,
                  errorMaxLines: 2,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
                onChanged: (_) {
                  // Clear an earlier error as soon as the address is right.
                  if (localError != null &&
                      (controller.text.trim().isEmpty ||
                          isValidEmail(controller.text))) {
                    setModalState(() => localError = null);
                  }
                },
                onSubmitted: (_) => checkEmail(),
              ),
              onSave: () {
                if (!checkEmail()) return;
                final val = controller.text.trim();
                provider.updateSettings(settings.copyWith(exportEmail: val));
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  // --- Clear History Confirmation Dialogue ---
  Future<void> _showClearHistoryConfirmation(
    BuildContext context,
    HydrioProvider provider,
  ) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => _buildConfirmDialog(
        context,
        title: 'Clear Local History?',
        message:
            'Are you sure you want to delete all hydration logs and daily summaries? This action is permanent and cannot be undone.',
        confirmLabel: 'Clear All',
        cancelLabel: 'Keep Logs',
        isDestructive: true,
      ),
    );

    if (confirm == true) {
      await provider.clearHistoryOnly();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Local hydration history cleared successfully! 👍'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}
