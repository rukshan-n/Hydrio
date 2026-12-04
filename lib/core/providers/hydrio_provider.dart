import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../models/settings_model.dart';
import '../models/drink_log_model.dart';
import '../models/daily_summary_model.dart';
import '../models/history_data_model.dart';
import '../database/db_helper.dart';
import '../notifications/notification_service.dart';
import '../utils/export_helper.dart';
import '../utils/target_calculator.dart';

class HydrioProvider with ChangeNotifier {
  final DbHelper _db = DbHelper.instance;
  late SharedPreferences _prefs;

  /// [clock] supplies the current time; tests use it to move between days.
  HydrioProvider({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;

  /// The latest pending write to today's record, or null when idle.
  Future<void>? _pendingTodayWrite;

  // State Variables
  HydrioSettings _settings = HydrioSettings.defaultSettings();
  List<DrinkLog> _todayLogs = [];
  List<DailySummary> _historySummaries = [];
  List<DrinkLog> _allHistoryLogs = [];
  DailySummary? _todaySummary;

  // Undo Delete State
  DrinkLog? _lastDeletedLog;

  // Getters
  HydrioSettings get settings => _settings;
  List<DrinkLog> get todayLogs => _todayLogs;
  List<DailySummary> get historySummaries => _historySummaries;
  List<DrinkLog> get allHistoryLogs => _allHistoryLogs;
  DailySummary? get todaySummary => _todaySummary;
  bool get hasUndoItem => _lastDeletedLog != null;

  /// Today's record, or null if the loaded one belongs to an earlier day.
  DailySummary? get _todayRecord =>
      _todaySummary?.dayKey == todayKey ? _todaySummary : null;

  // --- Today's Adjustments ---

  int get todayExerciseMinutes => _todayRecord?.exerciseMinutes ?? 0;

  bool get todayHotDay => _todayRecord?.hotDay ?? false;

  /// Today's base target and the water added by today's adjustments.
  TargetBreakdown get todayBreakdown => calculateTargetBreakdown(
        baseMl: calculatedDailyTarget,
        exerciseMinutes: todayExerciseMinutes,
        hotDay: todayHotDay,
      );

  /// The target today's progress is measured against.
  int get todayTargetMl => todayBreakdown.targetMl;

  /// Returns the user's weekly hydration level computed over a rolling 7-day window.
  WeeklyHydrationLevel get weeklyHydrationLevel {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    double totalIntake = 0.0;
    double totalTarget = 0.0;

    for (int i = 6; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      final dayKey = DateFormat('yyyy-MM-dd').format(date);

      if (dayKey == todayKey) {
        final record = _todayRecord;
        if (record != null) {
          totalIntake += record.totalMl;
          totalTarget += record.targetMl;
        } else {
          totalTarget += calculatedDailyTarget;
        }
      } else {
        final matches = _historySummaries.where((s) => s.dayKey == dayKey);
        if (matches.isNotEmpty) {
          totalIntake += matches.first.totalMl;
          totalTarget += matches.first.targetMl;
        }
      }
    }

    if (totalTarget <= 0) {
      return WeeklyHydrationLevel.mid;
    }

    final percentage = totalIntake / totalTarget;
    if (percentage < 0.50) {
      return WeeklyHydrationLevel.low;
    } else if (percentage < 0.80) {
      return WeeklyHydrationLevel.mid;
    } else {
      return WeeklyHydrationLevel.high;
    }
  }

  // Helper to get today's key format "YYYY-MM-DD"
  String get todayKey => DateFormat('yyyy-MM-dd').format(_now());

  /// Initialize state from local databases and SharedPreferences
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadSettingsFromPrefs();
    await loadTodayData();
    await loadHistoryData();
  }

  // --- Settings Persistence ---

  Future<void> _loadSettingsFromPrefs() async {
    try {
      final gender = _prefs.getString('gender') ?? 'Other';
      final age = _prefs.getInt('age') ?? 30;
      final wakeTime = _prefs.getString('wake_time') ?? '07:00';
      final sleepTime = _prefs.getString('sleep_time') ?? '22:00';
      final reminderInterval = _prefs.getInt('reminder_interval_min') ?? 120;
      final cupSize = _prefs.getInt('cup_size_ml') ?? 250;
      final dailyTarget = _prefs.getInt('daily_target_ml') ?? 2000;
      final manualOverride = _prefs.getBool('manual_override') ?? false;
      final unit = _prefs.getString('unit') ?? 'ml';
      final notificationsOn = _prefs.getBool('notifications_on') ?? true;
      final silentReminders = _prefs.getBool('silent_reminders') ?? false;
      final exportEmail = _prefs.getString('export_email') ?? '';
      final theme = _prefs.getString('theme') ?? 'system';
      final onboardingComplete = _prefs.getBool('onboarding_complete') ?? false;

      _settings = HydrioSettings(
        gender: gender,
        age: age,
        wakeTime: wakeTime,
        sleepTime: sleepTime,
        reminderIntervalMin: reminderInterval,
        cupSizeMl: cupSize,
        dailyTargetMl: dailyTarget,
        manualOverride: manualOverride,
        unit: unit,
        notificationsOn: notificationsOn,
        silentReminders: silentReminders,
        exportEmail: exportEmail,
        theme: theme,
        onboardingComplete: onboardingComplete,
      );
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        print('Error loading settings from SharedPreferences: $e');
      }
    }
  }

  Future<void> updateSettings(HydrioSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();

    // Persist to SharedPreferences
    await _prefs.setString('gender', _settings.gender);
    await _prefs.setInt('age', _settings.age);
    await _prefs.setString('wake_time', _settings.wakeTime);
    await _prefs.setString('sleep_time', _settings.sleepTime);
    await _prefs.setInt('reminder_interval_min', _settings.reminderIntervalMin);
    await _prefs.setInt('cup_size_ml', _settings.cupSizeMl);
    await _prefs.setInt('daily_target_ml', _settings.dailyTargetMl);
    await _prefs.setBool('manual_override', _settings.manualOverride);
    await _prefs.setString('unit', _settings.unit);
    await _prefs.setBool('notifications_on', _settings.notificationsOn);
    await _prefs.setBool('silent_reminders', _settings.silentReminders);
    await _prefs.setString('export_email', _settings.exportEmail);
    await _prefs.setString('theme', _settings.theme);
    await _prefs.setBool('onboarding_complete', _settings.onboardingComplete);

    // Update today's target in the database first, so reminders see it
    await _syncTodaySummary();

    // Whenever settings are updated, recalculate/re-schedule notifications
    await _rescheduleReminders();
  }

  /// Sets onboarding completion status to true and persists it.
  Future<void> completeOnboarding() async {
    _settings = _settings.copyWith(onboardingComplete: true);
    notifyListeners();
    await _prefs.setBool('onboarding_complete', true);
  }

  /// The base daily target: the custom one if set, otherwise the recommended
  /// one. Today's adjustments are not included; see [todayTargetMl].
  int get calculatedDailyTarget {
    if (_settings.manualOverride) {
      return _settings.dailyTargetMl;
    }

    // Gender-based recommendation only; age does not affect the target.
    return recommendedDailyTargetMl(_settings.gender);
  }

  // --- Data Loading ---

  Future<void> loadTodayData() => _queueTodayWrite(() async {
        final key = todayKey;
        _todayLogs = await _db.getDrinkLogsForDay(key);

        final summary = await _db.getDailySummary(key);
        if (summary != null) {
          _todaySummary = summary;
        } else {
          // Initialize today's summary in SQLite if missing. A new day starts
          // with no adjustments.
          final target = calculatedDailyTarget;
          _todaySummary = DailySummary(
            dayKey: key,
            targetMl: target,
            totalMl: 0,
            completionPct: 0.0,
            status: 'missed', // default status
          );
          await _db.upsertDailySummary(_todaySummary!);
        }
        notifyListeners();
      });

  Future<void> loadHistoryData() async {
    _historySummaries = await _db.getAllDailySummaries();
    _allHistoryLogs = await _db.getAllDrinkLogs();
    notifyListeners();
  }

  // --- Drink Log Actions ---

  /// Reschedules reminders using today's progress so the text can state the
  /// suggested amount and what is left to reach the goal.
  Future<void> _rescheduleReminders() {
    return NotificationService.instance.scheduleWindowReminders(
      _settings,
      consumedTodayMl: _todayRecord?.totalMl ?? 0,
      targetMl: todayTargetMl,
      laterTargetMl: calculatedDailyTarget,
      format: formatVolume,
    );
  }

  /// Reloads today's progress and replaces all pending reminders.
  ///
  /// Called on app launch and resume. Reminders are only scheduled a few days
  /// ahead, so this tops them up and follows the current time zone.
  Future<void> refreshReminders() async {
    if (!_settings.onboardingComplete) return;
    try {
      await loadTodayData();
      await _rescheduleReminders();
    } catch (e) {
      // Reminders must never stop the app from starting or resuming.
      debugPrint('Could not refresh reminders: $e');
    }
  }

  /// Reschedules reminders after a change that has already been saved, where a
  /// scheduling failure must not look like a failed save.
  Future<void> _rescheduleRemindersSafely() async {
    try {
      await _rescheduleReminders();
    } catch (e) {
      debugPrint('Could not reschedule reminders: $e');
    }
  }

  /// Saves today's exercise minutes and hot-day choice.
  ///
  /// [dayKey] is the day the user was adjusting. If that is no longer today,
  /// nothing is saved and the result is false.
  Future<bool> saveTodayAdjustment({
    required String dayKey,
    required int exerciseMinutes,
    required bool hotDay,
  }) async {
    RangeError.checkValueInInterval(
        exerciseMinutes, 0, maxExerciseMinutes, 'exerciseMinutes');

    final saved = await _queueTodayWrite(() async {
      if (dayKey != todayKey) return false;
      await _writeTodaySummary(
        dayKey,
        exerciseMinutes: exerciseMinutes,
        hotDay: hotDay,
      );
      return true;
    });
    if (!saved) return false;

    await loadHistoryData();
    await _rescheduleRemindersSafely();
    return true;
  }

  /// Logs a drink with a given volume. If null, logs default cup size.
  Future<void> logDrink([int? amountMl]) async {
    final logAmount = amountMl ?? _settings.cupSizeMl;
    final log = DrinkLog(
      amountMl: logAmount,
      timestamp: _now().millisecondsSinceEpoch,
      dayKey: todayKey,
    );

    final wasBelowTarget = (_todayRecord?.totalMl ?? 0) < todayTargetMl;

    await _db.insertDrinkLog(log);
    await _syncTodaySummary();
    await loadHistoryData();

    // After logging a drink, we can reschedule alarms to shift reminders out.
    await _rescheduleReminders();

    if (wasBelowTarget && (_todayRecord?.totalMl ?? 0) >= todayTargetMl) {
      await _congratulateOncePerDay();
    }
  }

  Future<void> _congratulateOncePerDay() async {
    const key = 'goal_congratulated_day';
    final day = todayKey;
    if (!_settings.notificationsOn || _prefs.getString(key) == day) return;
    // Saved first, so that two quick taps cannot both notify.
    await _prefs.setString(key, day);
    try {
      await NotificationService.instance.showGoalReached(_settings);
    } catch (e) {
      debugPrint('Could not show the goal notification: $e');
    }
  }

  /// Changes the amount of a logged drink, on any day.
  Future<void> updateDrink(DrinkLog log, int amountMl) async {
    final wasBelowTarget = (_todayRecord?.totalMl ?? 0) < todayTargetMl;

    await _db.updateDrinkLog(log.copyWith(amountMl: amountMl));
    await _refreshDay(log.dayKey);

    if (log.dayKey == todayKey &&
        wasBelowTarget &&
        (_todayRecord?.totalMl ?? 0) >= todayTargetMl) {
      await _congratulateOncePerDay();
    }
  }

  /// Deletes a logged drink and updates the summary (supporting undo state).
  Future<void> deleteDrink(int id) async {
    // Today's cache is checked too, as it can be newer than the history one.
    final matches =
        [..._todayLogs, ..._allHistoryLogs].where((log) => log.id == id);
    if (matches.isEmpty) return;
    final log = matches.first;
    _lastDeletedLog = log;

    await _db.deleteDrinkLog(id);
    await _refreshDay(log.dayKey);
  }

  /// Restores the last deleted drink log.
  Future<void> undoDelete() async {
    final deleted = _lastDeletedLog;
    if (deleted == null) return;
    _lastDeletedLog = null; // Clear undo cache

    await _db.insertDrinkLog(deleted);
    await _refreshDay(deleted.dayKey);
  }

  /// Brings the summary for [dayKey], History and reminders up to date after
  /// its drinks have changed.
  Future<void> _refreshDay(String dayKey) async {
    if (dayKey == todayKey) {
      await _syncTodaySummary();
    } else {
      await _queueTodayWrite(() => _writePastSummary(dayKey));
    }
    await loadHistoryData();
    await _rescheduleRemindersSafely();
  }

  /// Rebuilds a finished day from its drink logs. It keeps the target that
  /// applied on that day, whatever the settings say now.
  Future<void> _writePastSummary(String dayKey) async {
    final existing = await _db.getDailySummary(dayKey);
    final logs = await _db.getDrinkLogsForDay(dayKey);
    final total = logs.fold<int>(0, (sum, log) => sum + log.amountMl);
    final target = existing?.targetMl ?? calculatedDailyTarget;
    final pct = target > 0 ? total / target : 0.0;

    await _db.upsertDailySummary(
      (existing ??
              DailySummary(
                dayKey: dayKey,
                targetMl: target,
                totalMl: 0,
                completionPct: 0.0,
                status: 'missed',
              ))
          .copyWith(
        totalMl: total,
        completionPct: pct > 1.0 ? 1.0 : pct,
        status: total >= target ? 'success' : 'missed',
      ),
    );
  }

  /// Clears the undo delete cache state
  void clearUndoCache() {
    _lastDeletedLog = null;
    notifyListeners();
  }

  // --- Internal Sync Logic ---

  /// Runs [write] after any earlier write to today's record has finished, so
  /// that one cannot overwrite another. [write] must not queue another write.
  Future<T> _queueTodayWrite<T>(Future<T> Function() write) {
    final previous = _pendingTodayWrite;
    final result =
        previous == null ? write() : previous.then((_) => write());
    // A failed write must not block the ones after it.
    final done = result.then<void>((_) {}, onError: (_) {});
    _pendingTodayWrite = done;
    done.whenComplete(() {
      if (identical(_pendingTodayWrite, done)) _pendingTodayWrite = null;
    });
    return result;
  }

  Future<void> _syncTodaySummary() =>
      _queueTodayWrite(() => _writeTodaySummary(todayKey));

  /// Rebuilds the record for [key] from its drink logs. Adjustments that are
  /// not passed in are kept as they are.
  Future<void> _writeTodaySummary(
    String key, {
    int? exerciseMinutes,
    bool? hotDay,
  }) async {
    final logs = await _db.getDrinkLogsForDay(key);
    final existing = await _db.getDailySummary(key);
    _todayLogs = logs;

    final total = logs.fold<int>(0, (sum, log) => sum + log.amountMl);
    final minutes = exerciseMinutes ?? existing?.exerciseMinutes ?? 0;
    final isHot = hotDay ?? existing?.hotDay ?? false;
    final breakdown = calculateTargetBreakdown(
      baseMl: calculatedDailyTarget,
      exerciseMinutes: minutes,
      hotDay: isHot,
    );
    final target = breakdown.targetMl;
    final pct = target > 0 ? (total / target) : 0.0;
    // Status is 'success' if completed, 'missed' if incomplete
    final status = total >= target ? 'success' : 'missed';

    _todaySummary = DailySummary(
      dayKey: key,
      targetMl: target,
      totalMl: total,
      completionPct: pct > 1.0 ? 1.0 : pct,
      status: status,
      exerciseMinutes: minutes,
      hotDay: isHot,
      extraMl: breakdown.extraMl,
    );

    await _db.upsertDailySummary(_todaySummary!);
    notifyListeners();
  }

  // --- Encouraging Tone Copy Generator ---

  String get encouragingMessage {
    if (_todaySummary == null) return "Let's start tracking your hydration today!";
    final pct = _todaySummary!.completionPct;
    final total = _todaySummary!.totalMl;
    final target = _todaySummary!.targetMl;

    if (total == 0) {
      return "Let's start strong with your first glass of water today! 💧";
    } else if (pct < 0.25) {
      return "Good start! Every sip gets you closer to your goal. 🥤";
    } else if (pct < 0.50) {
      return "Great progress! You are moving steadily toward your target. 👍";
    } else if (pct < 0.75) {
      return "Over halfway there! You're doing a fantastic job today. ✨";
    } else if (pct < 1.0) {
      return "So close! Just a little more to meet your daily goal. You've got this! 🚀";
    } else {
      return "Goal achieved! Outstanding job keeping yourself hydrated today! 🎉";
    }
  }

  // --- Unit Formatting Helpers ---

  /// Convert ml to oz
  double toOz(num ml) {
    return ml * 0.033814;
  }

  /// Convert oz to ml
  int toMl(num oz) {
    return (oz / 0.033814).round();
  }

  /// Get formatted amount based on settings
  String formatVolume(int amountMl) {
    if (_settings.unit == 'oz') {
      return '${toOz(amountMl).toStringAsFixed(1)} fl oz';
    }
    if (_settings.unit == 'l') {
      final double l = amountMl / 1000.0;
      if (l == l.toInt()) {
        return '${l.toStringAsFixed(0)} L';
      } else if ((l * 10) == (l * 10).toInt()) {
        return '${l.toStringAsFixed(1)} L';
      } else {
        return '${l.toStringAsFixed(2)} L';
      }
    }
    return '$amountMl ml';
  }

  /// Get unit suffix
  String get unitSuffix {
    if (_settings.unit == 'oz') return 'fl oz';
    if (_settings.unit == 'l') return 'L';
    return 'ml';
  }

  /// The days from [start] to today that count towards History statistics and
  /// exports, oldest first. Counting begins with the earliest saved day, so
  /// days before the app was used are left out. A later day with no record
  /// counts as missed.
  List<DailySummary> _trackedDays(DateTime start) {
    final records = {for (final s in _historySummaries) s.dayKey: s};
    final todayRecord = _todayRecord;
    if (todayRecord != null) records[todayRecord.dayKey] = todayRecord;

    // Day keys sort in date order.
    final firstKey = records.keys.fold(
        todayKey, (first, key) => key.compareTo(first) < 0 ? key : first);

    final now = _now();
    final days = <DailySummary>[];
    // Stepping by calendar day stays correct across daylight saving changes.
    for (var date = start;
        !date.isAfter(now);
        date = DateTime(date.year, date.month, date.day + 1)) {
      final dayKey = DateFormat('yyyy-MM-dd').format(date);
      if (dayKey.compareTo(firstKey) < 0) continue;
      days.add(records[dayKey] ??
          DailySummary(
            dayKey: dayKey,
            targetMl: calculatedDailyTarget,
            totalMl: 0,
            completionPct: 0.0,
            status: 'missed',
          ));
    }
    return days;
  }

  DateTime _startOfWeek(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));

  /// Retrieves aggregated data for the history screen based on the selected period.
  HistoryPeriodData getHistoryData(String period) {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    // The daily view follows today's target; longer views use the base target.
    final target = (period.toLowerCase() == 'daily'
            ? todayTargetMl
            : calculatedDailyTarget)
        .toDouble();

    if (period.toLowerCase() == 'daily') {
      // 1. Daily View (Today)
      final List<ChartBarItem> bars = [];

      // Group into 2-hour slots: 02:00, 04:00, ..., 24:00 (12 slots)
      for (int h = 2; h <= 24; h += 2) {
        double slotSum = 0.0;
        for (final log in _todayLogs) {
          final time = DateTime.fromMillisecondsSinceEpoch(log.timestamp);
          if (time.hour < h) {
            slotSum += log.amountMl;
          }
        }
        final label = h.toString().padLeft(2, '0');
        final isSuccess = slotSum >= target;
        final formattedVal = formatVolume(slotSum.toInt());
        final tooltip = 'Up to $label:00: $formattedVal';

        bars.add(ChartBarItem(
          label: label,
          value: slotSum,
          isSuccess: isSuccess,
          tooltipText: tooltip,
          date: today,
        ));
      }

      final successCount = _todayRecord?.status == 'success' ? 1 : 0;
      final missedCount = _todayRecord?.status == 'missed' ? 1 : 0;
      final averageIntake = _todayRecord?.totalMl.toDouble() ?? 0.0;

      return HistoryPeriodData(
        chartBars: bars,
        successCount: successCount,
        missedCount: missedCount,
        averageIntake: averageIntake,
        targetVolume: target,
      );
    } else if (period.toLowerCase() == 'weekly') {
      // 2. Weekly View (Monday to Sunday)
      final List<ChartBarItem> bars = [];
      int successCount = 0;
      int missedCount = 0;
      double totalSum = 0.0;
      int validDays = 0;

      final monday = _startOfWeek(today);
      final tracked = {for (final s in _trackedDays(monday)) s.dayKey: s};
      final weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

      for (int i = 0; i < 7; i++) {
        final date = DateTime(monday.year, monday.month, monday.day + i);
        // Null for future days and for days before the app was first used.
        final summary = tracked[DateFormat('yyyy-MM-dd').format(date)];

        double value = 0.0;
        bool isSuccess = false;
        String tooltip = '${DateFormat('MMM d').format(date)}: -';

        if (summary != null) {
          value = summary.totalMl.toDouble();
          isSuccess = summary.status == 'success';
          if (isSuccess) {
            successCount++;
          } else {
            missedCount++;
          }
          totalSum += value;
          validDays++;
          final formattedVal = formatVolume(summary.totalMl);
          final formattedPct = (summary.completionPct * 100).toStringAsFixed(0);
          tooltip = '${DateFormat('MMM d').format(date)}: $formattedVal ($formattedPct%)';
          if (summary.extraMl > 0) {
            tooltip += '\nIncludes +${formatVolume(summary.extraMl)}';
          }
        }

        bars.add(ChartBarItem(
          label: weekdayLabels[i],
          value: value,
          isSuccess: isSuccess,
          tooltipText: tooltip,
          date: date,
        ));
      }

      final averageIntake = validDays > 0 ? totalSum / validDays : 0.0;

      return HistoryPeriodData(
        chartBars: bars,
        successCount: successCount,
        missedCount: missedCount,
        averageIntake: averageIntake,
        targetVolume: target,
      );
    } else {
      // 3. Monthly View (1st to last day of month)
      final List<ChartBarItem> bars = [];
      int successCount = 0;
      int missedCount = 0;
      double totalSum = 0.0;
      int validDays = 0;

      final startOfMonth = DateTime(now.year, now.month, 1);
      final lastOfMonth = DateTime(now.year, now.month + 1, 0);
      final daysInMonth = lastOfMonth.day;
      final tracked = {for (final s in _trackedDays(startOfMonth)) s.dayKey: s};

      for (int i = 1; i <= daysInMonth; i++) {
        final date = DateTime(now.year, now.month, i);
        // Null for future days and for days before the app was first used.
        final summary = tracked[DateFormat('yyyy-MM-dd').format(date)];

        double value = 0.0;
        bool isSuccess = false;
        String tooltip = '${DateFormat('MMM d').format(date)}: -';

        if (summary != null) {
          value = summary.totalMl.toDouble();
          isSuccess = summary.status == 'success';
          if (isSuccess) {
            successCount++;
          } else {
            missedCount++;
          }
          totalSum += value;
          validDays++;
          final formattedVal = formatVolume(summary.totalMl);
          final formattedPct = (summary.completionPct * 100).toStringAsFixed(0);
          tooltip = '${DateFormat('MMM d').format(date)}: $formattedVal ($formattedPct%)';
          if (summary.extraMl > 0) {
            tooltip += '\nIncludes +${formatVolume(summary.extraMl)}';
          }
        }

        bars.add(ChartBarItem(
          label: i.toString(),
          value: value,
          isSuccess: isSuccess,
          tooltipText: tooltip,
          date: date,
        ));
      }

      final averageIntake = validDays > 0 ? totalSum / validDays : 0.0;

      return HistoryPeriodData(
        chartBars: bars,
        successCount: successCount,
        missedCount: missedCount,
        averageIntake: averageIntake,
        targetVolume: target,
      );
    }
  }

  // --- Export Actions ---

  Future<void> triggerCsvExport() async {
    await loadHistoryData();
    await ExportHelper.shareCsvExport(
      summaries: _historySummaries,
      logs: _allHistoryLogs,
      unit: _settings.unit,
      subjectEmail: _settings.exportEmail,
    );
  }

  Future<void> exportPeriodData(String period) async {
    final data = await getPeriodData(period);
    await ExportHelper.shareCsvExport(
      summaries: data.summaries,
      logs: data.logs,
      unit: _settings.unit,
      subjectEmail: _settings.exportEmail,
    );
  }

  Future<ExportPeriodDataResult> getPeriodData(String period) async {
    await loadHistoryData();
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime startDate;

    if (period.toLowerCase() == 'daily') {
      startDate = today;
    } else if (period.toLowerCase() == 'weekly') {
      startDate = _startOfWeek(today);
    } else {
      startDate = DateTime(now.year, now.month, 1);
    }

    final filteredLogs = _allHistoryLogs.where((l) {
      final time = DateTime.fromMillisecondsSinceEpoch(l.timestamp);
      final date = DateTime(time.year, time.month, time.day);
      return !date.isBefore(startDate) && !date.isAfter(today);
    }).toList();
    filteredLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    return ExportPeriodDataResult(
      summaries: _trackedDays(startDate),
      logs: filteredLogs,
    );
  }

  Future<void> updateExportEmail(String email) async {
    final updated = _settings.copyWith(exportEmail: email);
    await updateSettings(updated);
  }

  // --- System Maintenance ---

  Future<void> resetAllData() async {
    await _db.clearAllData();
    _settings = HydrioSettings.defaultSettings();
    await _prefs.clear();
    await initialize();
  }

  Future<void> clearHistoryOnly() async {
    await _queueTodayWrite(_db.clearAllData);
    await loadTodayData();
    await loadHistoryData();
    // Pending reminders may still name a raised target or old progress.
    await _rescheduleRemindersSafely();
  }
}

class ExportPeriodDataResult {
  final List<DailySummary> summaries;
  final List<DrinkLog> logs;

  ExportPeriodDataResult({
    required this.summaries,
    required this.logs,
  });
}

enum WeeklyHydrationLevel { low, mid, high }

