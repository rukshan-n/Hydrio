import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/settings_model.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  static const _goalNotificationId = 1000; // Clear of the reminder IDs.

  bool _initialized = false;
  Future<void> _lastSchedule = Future.value();

  NotificationService._init();

  Future<void> init() async {
    if (_initialized) return;

    // Configure Android & iOS initialization settings
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    _initialized = true;
  }

  void _onNotificationTapped(NotificationResponse response) {
    if (kDebugMode) {
      print('Notification tapped: ${response.payload}');
    }
  }

  /// Stands in for the system permission prompt, which tests cannot show.
  @visibleForTesting
  Future<bool> Function()? permissionRequestOverride;

  /// Request permissions dynamically
  Future<bool> requestPermissions() async {
    final override = permissionRequestOverride;
    if (override != null) return override();
    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final bool? grantedNotification =
          await androidImplementation?.requestNotificationsPermission();
      final bool? grantedExactAlarm =
          await androidImplementation?.requestExactAlarmsPermission();
      return (grantedNotification ?? false) && (grantedExactAlarm ?? false);
    } else if (Platform.isIOS) {
      final bool? granted = await _localNotifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
      return granted ?? false;
    }
    return false;
  }

  /// Cancel all scheduled reminders
  Future<void> cancelAllReminders() async {
    if (!_initialized) return;
    await _localNotifications.cancelAll();
  }

  /// Builds an encouraging reminder that names the suggested amount and the
  /// amount still left to reach today's goal. [format] renders millilitres in
  /// the user's unit (e.g. "250 ml", "8.5 fl oz", "0.75 L").
  static String buildReminderMessage({
    required int variant,
    required int remainingMl,
    required int cupSizeMl,
    required String Function(int ml) format,
  }) {
    if (remainingMl <= 0) {
      return "You've hit today's goal \u2013 great job! A sip now and then keeps you topped up. 💧";
    }
    final suggested = cupSizeMl < remainingMl ? cupSizeMl : remainingMl;
    final templates = [
      'Time for ~${format(suggested)} \u2013 you\'re ${format(remainingMl)} from today\'s goal. Keep it up! 💧',
      'A fresh glass of water is waiting: ~${format(suggested)} will get you closer, just ${format(remainingMl)} to go. 🥤',
      'Great progress! Sip ~${format(suggested)} now \u2013 only ${format(remainingMl)} left today. ✨',
    ];
    return templates[variant % templates.length];
  }

  /// The amount a reminder at [time] reports as left. Progress and today's
  /// target apply to today only; a later day starts from [laterTargetMl].
  static int reminderRemainingMl({
    required DateTime time,
    required DateTime now,
    required int todayTargetMl,
    required int laterTargetMl,
    required int consumedTodayMl,
  }) {
    final isToday = time.year == now.year &&
        time.month == now.month &&
        time.day == now.day;
    if (!isToday) return laterTargetMl;
    return (todayTargetMl - consumedTodayMl).clamp(0, todayTargetMl);
  }

  /// Returns the upcoming reminder times for today and the next two days,
  /// from wake time to sleep time in steps of [intervalMin].
  ///
  /// Times are in the device's local time zone, as is [now]. [wakeTime] and
  /// [sleepTime] use the "HH:mm" format.
  static List<DateTime> upcomingReminderTimes({
    required DateTime now,
    required String wakeTime,
    required String sleepTime,
    required int intervalMin,
  }) {
    final wakeParts = wakeTime.split(':');
    final sleepParts = sleepTime.split(':');
    if (wakeParts.length != 2 || sleepParts.length != 2 || intervalMin <= 0) {
      return const [];
    }

    final wakeHour = int.parse(wakeParts[0]);
    final wakeMin = int.parse(wakeParts[1]);
    final sleepHour = int.parse(sleepParts[0]);
    final sleepMin = int.parse(sleepParts[1]);
    final interval = Duration(minutes: intervalMin);

    final times = <DateTime>[];
    for (int dayOffset = 0; dayOffset < 3; dayOffset++) {
      // Build from calendar fields so wake time stays correct across DST.
      final day = now.day + dayOffset;
      final wake = DateTime(now.year, now.month, day, wakeHour, wakeMin);
      var sleep = DateTime(now.year, now.month, day, sleepHour, sleepMin);

      // A sleep time before the wake time belongs to the next day
      // (e.g. overnight shifts).
      if (sleep.isBefore(wake)) {
        sleep = DateTime(now.year, now.month, day + 1, sleepHour, sleepMin);
      }

      for (var time = wake; !time.isAfter(sleep); time = time.add(interval)) {
        if (time.isAfter(now)) times.add(time);
      }
    }
    return times;
  }

  /// The reminders still worth sending, each with the amount it reports as
  /// left. Once today's target is met, the rest of today is left out.
  static List<({DateTime time, int remainingMl})> pendingReminders({
    required DateTime now,
    required String wakeTime,
    required String sleepTime,
    required int intervalMin,
    required int todayTargetMl,
    required int laterTargetMl,
    required int consumedTodayMl,
  }) {
    final times = upcomingReminderTimes(
      now: now,
      wakeTime: wakeTime,
      sleepTime: sleepTime,
      intervalMin: intervalMin,
    );
    return [
      for (final time in times)
        (
          time: time,
          remainingMl: reminderRemainingMl(
            time: time,
            now: now,
            todayTargetMl: todayTargetMl,
            laterTargetMl: laterTargetMl,
            consumedTodayMl: consumedTodayMl,
          ),
        ),
    ].where((reminder) => reminder.remainingMl > 0).toList();
  }

  /// Shows the one-off "goal reached" notification. It runs after any pending
  /// scheduling, which would otherwise clear it straight away.
  Future<void> showGoalReached(HydrioSettings settings) {
    if (!_initialized || !settings.notificationsOn) return Future.value();
    final run = _lastSchedule.then(
      (_) => _localNotifications.show(
        _goalNotificationId,
        'Goal reached! 🎉',
        buildReminderMessage(
          variant: 0,
          remainingMl: 0,
          cupSizeMl: settings.cupSizeMl,
          format: (ml) => '$ml mL',
        ),
        _detailsFor(settings),
      ),
    );
    _lastSchedule = run.catchError((_) {});
    return run;
  }

  /// Schedule window-aware reminders for the next 3 days.
  ///
  /// [consumedTodayMl] and [targetMl] let each reminder state how much is
  /// left. Reminders later today use the amount left when scheduling (they are
  /// rescheduled whenever a drink is logged); reminders on later days start
  /// from [laterTargetMl], which defaults to [targetMl].
  ///
  /// Calls run one at a time, in order, so that overlapping requests cannot
  /// mix their reminders.
  Future<void> scheduleWindowReminders(
    HydrioSettings settings, {
    int consumedTodayMl = 0,
    int? targetMl,
    int? laterTargetMl,
    String Function(int ml)? format,
  }) {
    if (!_initialized) return Future.value();
    final run = _lastSchedule.then(
      (_) => _replaceReminders(
        settings,
        consumedTodayMl: consumedTodayMl,
        targetMl: targetMl,
        laterTargetMl: laterTargetMl,
        format: format,
      ),
    );
    // A failed run must not block the ones after it.
    _lastSchedule = run.catchError((_) {});
    return run;
  }

  Future<void> _replaceReminders(
    HydrioSettings settings, {
    required int consumedTodayMl,
    int? targetMl,
    int? laterTargetMl,
    String Function(int ml)? format,
  }) async {
    // Always clear existing reminders first to avoid overlap/duplication
    await cancelAllReminders();

    if (!settings.notificationsOn) {
      return;
    }

    final notificationDetails = _detailsFor(settings);

    int notificationId = 1; // Auto-incrementing IDs for unique notifications

    final goalMl = targetMl ?? settings.dailyTargetMl;
    final formatAmount = format ?? (int ml) => '$ml mL';

    final now = DateTime.now();
    final reminders = pendingReminders(
      now: now,
      wakeTime: settings.wakeTime,
      sleepTime: settings.sleepTime,
      intervalMin: settings.reminderIntervalMin,
      todayTargetMl: goalMl,
      laterTargetMl: laterTargetMl ?? goalMl,
      consumedTodayMl: consumedTodayMl,
    );

    for (final (:time, :remainingMl) in reminders) {
      final message = buildReminderMessage(
        variant: notificationId,
        remainingMl: remainingMl,
        cupSizeMl: settings.cupSizeMl,
        format: formatAmount,
      );
      try {
        await _localNotifications.zonedSchedule(
          notificationId,
          'Hydrio Reminder',
          message,
          // An exact instant, so no time zone name lookup is needed.
          tz.TZDateTime.from(time, tz.UTC),
          notificationDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        notificationId++;
        // Protect against exceeding the 64-notification limit
        if (notificationId >= 60) {
          return;
        }
      } catch (e) {
        if (kDebugMode) {
          print('Failed to schedule notification $notificationId at $time: $e');
        }
      }
    }
  }

  NotificationDetails _detailsFor(HydrioSettings settings) {
    final androidDetails = AndroidNotificationDetails(
      settings.silentReminders
          ? 'hydrio_reminders_silent'
          : 'hydrio_reminders_custom_sound',
      settings.silentReminders
          ? 'Hydrio Silent Reminders'
          : 'Hydrio Reminders (Custom Sound)',
      channelDescription: settings.silentReminders
          ? 'Silent notification reminders to drink water'
          : 'Reminders with a custom water droplet sound',
      importance: settings.silentReminders ? Importance.low : Importance.high,
      priority: settings.silentReminders ? Priority.low : Priority.high,
      playSound: !settings.silentReminders,
      sound: settings.silentReminders
          ? null
          : const RawResourceAndroidNotificationSound('water_droplet'),
      enableVibration: !settings.silentReminders,
    );

    final iosDetails = DarwinNotificationDetails(
      presentSound: !settings.silentReminders,
      sound: settings.silentReminders ? null : 'water_droplet.wav',
      presentAlert: true,
      presentBadge: true,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }
}
