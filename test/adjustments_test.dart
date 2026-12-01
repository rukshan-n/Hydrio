import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/database/db_helper.dart';
import 'package:hydrio/core/models/daily_summary_model.dart';
import 'package:hydrio/core/notifications/notification_service.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/core/utils/export_helper.dart';
import 'package:hydrio/core/utils/target_calculator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  // The gender "Other" gives a base target of 2500 mL.
  const base = 2500;

  // A Wednesday, so the weekly view also holds the day before and after.
  final wednesday = DateTime(2026, 7, 8, 10);
  late DateTime now;

  Future<HydrioProvider> newProvider() async {
    final provider = HydrioProvider(clock: () => now);
    await provider.initialize();
    return provider;
  }

  Future<bool> adjust(
    HydrioProvider provider, {
    int minutes = 0,
    bool hot = false,
  }) {
    return provider.saveTodayAdjustment(
      dayKey: provider.todayKey,
      exerciseMinutes: minutes,
      hotDay: hot,
    );
  }

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    now = wednesday;
    await DbHelper.instance.clearAllData();
  });

  group('Target calculation', () {
    TargetBreakdown calc(int baseMl, int minutes, bool hot) =>
        calculateTargetBreakdown(
            baseMl: baseMl, exerciseMinutes: minutes, hotDay: hot);

    test('matches the examples in the spec', () {
      expect(calc(2200, 30, false).targetMl, 2550);
      expect(calc(2200, 45, false).targetMl, 2750);
      expect(calc(3000, 60, true).extraMl, 1200);
      expect(calc(3000, 60, true).targetMl, 4200);
      expect(calc(5500, 60, true).extraMl, 500);
      expect(calc(5500, 60, true).targetMl, 6000);
      expect(calc(5500, 60, true).isCapped, isTrue);
    });

    test('rounds exercise to 50 mL', () {
      expect(exerciseExtraMl(0), 0);
      expect(exerciseExtraMl(15), 200);
      expect(exerciseExtraMl(240), 2800);
      for (var minutes = 0; minutes <= maxExerciseMinutes; minutes++) {
        expect(exerciseExtraMl(minutes) % exerciseRoundingMl, 0);
      }
    });

    test('adds nothing without adjustments', () {
      final result = calc(2200, 0, false);
      expect(result.targetMl, 2200);
      expect(result.isCapped, isFalse);
    });

    test('respects the ceiling and never lowers the base', () {
      expect(calc(5999, 0, true).extraMl, 1);
      expect(calc(6000, 60, true).targetMl, 6000);
      expect(calc(6000, 60, true).extraMl, 0);
      expect(calc(6500, 60, true).targetMl, 6500);
      expect(calc(5500, 0, true).isCapped, isFalse);
    });
  });

  group('Database upgrade', () {
    late Directory dir;
    late String path;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hydrio_db');
      path = '${dir.path}/hydrio.db';
    });

    tearDown(() => dir.delete(recursive: true));

    Future<Database> openCurrent() => databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: DbHelper.schemaVersion,
            onCreate: DbHelper.createSchema,
            onUpgrade: DbHelper.upgradeSchema,
          ),
        );

    // The schema as released in version 1.
    Future<Database> openVersion1() => databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) async {
              await db.execute('CREATE TABLE drink_log ('
                  'id INTEGER PRIMARY KEY AUTOINCREMENT, '
                  'amount_ml INTEGER NOT NULL, timestamp INTEGER NOT NULL, '
                  'day_key TEXT NOT NULL)');
              await db.execute('CREATE TABLE daily_summary ('
                  'day_key TEXT PRIMARY KEY, target_ml INTEGER NOT NULL, '
                  'total_ml INTEGER NOT NULL, completion_pct REAL NOT NULL, '
                  'status TEXT NOT NULL)');
            },
          ),
        );

    test('keeps version 1 data and defaults the new columns', () async {
      var db = await openVersion1();
      await db.insert(
          'drink_log', {'amount_ml': 250, 'timestamp': 1, 'day_key': 'd1'});
      await db.insert('daily_summary', {
        'day_key': 'd1',
        'target_ml': 2200,
        'total_ml': 250,
        'completion_pct': 0.11,
        'status': 'missed',
      });
      await db.close();

      db = await openCurrent();
      expect(await db.query('drink_log'), hasLength(1));
      final summary =
          DailySummary.fromMap((await db.query('daily_summary')).single);
      expect(summary.targetMl, 2200);
      expect(summary.totalMl, 250);
      expect(summary.exerciseMinutes, 0);
      expect(summary.hotDay, isFalse);
      expect(summary.extraMl, 0);
      await db.close();
    });

    test('survives a downgrade followed by a second upgrade', () async {
      var db = await openCurrent();
      await db.close();
      db = await openVersion1();
      await db.close();

      db = await openCurrent();
      expect(await db.getVersion(), DbHelper.schemaVersion);
      await db.close();
    });
  });

  group('Provider', () {
    test('raises today only and leaves the saved target alone', () async {
      final provider = await newProvider();
      final savedTarget = provider.settings.dailyTargetMl;

      expect(await adjust(provider, minutes: 45, hot: true), isTrue);

      expect(provider.todayTargetMl, base + 1050);
      expect(provider.todaySummary!.targetMl, base + 1050);
      expect(provider.todaySummary!.extraMl, 1050);
      expect(provider.calculatedDailyTarget, base);
      expect(provider.settings.dailyTargetMl, savedTarget);
    });

    test('keeps the adjustment through logging, deleting and undo', () async {
      final provider = await newProvider();
      await adjust(provider, minutes: 30);

      await provider.logDrink(300);
      expect(provider.todaySummary!.exerciseMinutes, 30);
      await provider.deleteDrink(provider.todayLogs.single.id!);
      expect(provider.todaySummary!.exerciseMinutes, 30);
      await provider.undoDelete();

      expect(provider.todaySummary!.totalMl, 300);
      expect(provider.todaySummary!.targetMl, base + 350);
    });

    test('keeps both when a drink is logged during a save', () async {
      final provider = await newProvider();

      await Future.wait([adjust(provider, hot: true), provider.logDrink(500)]);
      await Future.wait(
          [provider.logDrink(100), adjust(provider, minutes: 60, hot: true)]);

      final stored =
          await DbHelper.instance.getDailySummary(provider.todayKey);
      expect(stored!.totalMl, 600);
      expect(stored.exerciseMinutes, 60);
      expect(stored.hotDay, isTrue);
      expect(stored.targetMl, base + 1200);
    });

    test('uses the last of several rapid saves', () async {
      final provider = await newProvider();

      await Future.wait([
        adjust(provider, minutes: 15),
        adjust(provider, hot: true),
        adjust(provider, minutes: 30),
      ]);

      expect(provider.todayExerciseMinutes, 30);
      expect(provider.todayHotDay, isFalse);
    });

    test('applies a new base target under the adjustment', () async {
      final provider = await newProvider();
      await adjust(provider, hot: true);

      await provider
          .updateSettings(provider.settings.copyWith(gender: 'Female'));
      expect(provider.todayTargetMl, 2200 + 500);
      expect(provider.todaySummary!.targetMl, 2200 + 500);

      await provider.updateSettings(provider.settings
          .copyWith(manualOverride: true, dailyTargetMl: 5800));
      expect(provider.todayTargetMl, 6000);
      expect(provider.todaySummary!.extraMl, 200);
    });

    test('survives a restart', () async {
      await adjust(await newProvider(), minutes: 45, hot: true);

      final restarted = await newProvider();

      expect(restarted.todayExerciseMinutes, 45);
      expect(restarted.todayHotDay, isTrue);
      expect(restarted.todayTargetMl, base + 1050);
    });

    test('starts a new day clean and keeps the old day as it was', () async {
      final provider = await newProvider();
      final firstDay = provider.todayKey;
      await adjust(provider, minutes: 60, hot: true);

      now = wednesday.add(const Duration(days: 1));
      // Before the new day is even loaded, nothing carries over.
      expect(provider.todayTargetMl, base);
      expect(provider.todayExerciseMinutes, 0);

      await provider.loadTodayData();
      await provider
          .updateSettings(provider.settings.copyWith(gender: 'Female'));

      expect(provider.todaySummary!.targetMl, 2200);
      expect(provider.todaySummary!.isAdjusted, isFalse);
      final old = await DbHelper.instance.getDailySummary(firstDay);
      expect(old!.targetMl, base + 1200);
      expect(old.exerciseMinutes, 60);
      expect(old.hotDay, isTrue);
    });

    test('rejects a save meant for an earlier day', () async {
      final provider = await newProvider();
      final openedOn = provider.todayKey;
      now = wednesday.add(const Duration(days: 1));

      final saved = await provider.saveTodayAdjustment(
          dayKey: openedOn, exerciseMinutes: 30, hotDay: true);

      expect(saved, isFalse);
      expect(provider.todayTargetMl, base);
      expect(await DbHelper.instance.getDailySummary(provider.todayKey), isNull);
      final old = await DbHelper.instance.getDailySummary(openedOn);
      expect(old!.isAdjusted, isFalse);
    });

    test('rejects minutes outside 0 to 240', () async {
      final provider = await newProvider();

      await expectLater(adjust(provider, minutes: -1), throwsRangeError);
      await expectLater(adjust(provider, minutes: 241), throwsRangeError);
      expect(provider.todayExerciseMinutes, 0);
    });

    test('judges goal status against the raised target', () async {
      final provider = await newProvider();
      await provider.logDrink(base);
      expect(provider.todaySummary!.status, 'success');

      await adjust(provider, hot: true);
      expect(provider.todaySummary!.status, 'missed');
      expect(provider.todaySummary!.completionPct, closeTo(2500 / 3000, 0.001));

      await adjust(provider);
      expect(provider.todaySummary!.status, 'success');
      expect(provider.todayTargetMl, base);
    });

    test('counts the raised target in the weekly score', () async {
      final provider = await newProvider();
      await provider.logDrink(2000);
      expect(provider.weeklyHydrationLevel, WeeklyHydrationLevel.high);

      await adjust(provider, hot: true);

      expect(provider.weeklyHydrationLevel, WeeklyHydrationLevel.mid);
    });

    test('clearing history removes the adjustment', () async {
      final provider = await newProvider();
      await adjust(provider, minutes: 60);

      await provider.clearHistoryOnly();

      expect(provider.todayExerciseMinutes, 0);
      expect(provider.todayTargetMl, base);
    });
  });

  group('History', () {
    test('daily view uses today\'s target, longer views the base', () async {
      final provider = await newProvider();
      await provider.logDrink(base);
      await adjust(provider, hot: true);

      final daily = provider.getHistoryData('daily');
      expect(daily.targetVolume, base + 500);
      expect(daily.chartBars.last.isSuccess, isFalse);
      expect(daily.missedCount, 1);

      for (final period in ['weekly', 'monthly']) {
        final data = provider.getHistoryData(period);
        expect(data.targetVolume, base, reason: period);
        final today = data.chartBars.firstWhere((b) => b.date!.day == now.day);
        expect(today.tooltipText, contains('Includes +500 ml'));
        final earlier =
            data.chartBars.firstWhere((b) => b.date!.day == now.day - 1);
        expect(earlier.tooltipText, isNot(contains('Includes')));
      }
    });

    test('a past day keeps its own target and note', () async {
      final provider = await newProvider();
      await provider.logDrink(base);
      await adjust(provider, hot: true);

      now = wednesday.add(const Duration(days: 1));
      await provider.loadTodayData();
      await provider.loadHistoryData();

      final weekly = provider.getHistoryData('weekly');
      final yesterday =
          weekly.chartBars.firstWhere((b) => b.date!.day == wednesday.day);
      expect(yesterday.isSuccess, isFalse);
      expect(yesterday.tooltipText, contains('Includes +500 ml'));
      expect(provider.getHistoryData('daily').targetVolume, base);

      final exported = await provider.getPeriodData('weekly');
      expect(exported.summaries.map((s) => s.targetMl), [base + 500, base]);
    });
  });

  group('Export', () {
    const adjusted = DailySummary(
      dayKey: '2026-07-08',
      targetMl: 3550,
      totalMl: 1000,
      completionPct: 0.28,
      status: 'missed',
      exerciseMinutes: 45,
      hotDay: true,
      extraMl: 1050,
    );
    const plain = DailySummary(
      dayKey: '2026-07-09',
      targetMl: 2500,
      totalMl: 1000,
      completionPct: 0.4,
      status: 'missed',
    );
    // At the ceiling: the inputs are recorded but nothing was added.
    const atCeiling = DailySummary(
      dayKey: '2026-07-10',
      targetMl: 6000,
      totalMl: 1000,
      completionPct: 0.17,
      status: 'missed',
      exerciseMinutes: 30,
      extraMl: 0,
    );

    String csv(String unit) => ExportHelper.generateCsvContent(
        summaries: const [adjusted, plain, atCeiling],
        logs: const [],
        unit: unit);

    String email(List<DailySummary> summaries, String period) =>
        ExportHelper.generateEmailContent(
            summaries: summaries, logs: const [], unit: 'ml', period: period);

    test('CSV appends the adjustment columns in every unit', () {
      expect(csv('ml'),
          contains('Completion,Status,Exercise (min),Hot Day,Extra (ml)'));
      expect(csv('ml'), contains('2026-07-08,3550,1000,28.0%,missed,45,yes,1050'));
      expect(csv('ml'), contains('2026-07-09,2500,1000,40.0%,missed,0,no,0'));
      expect(csv('ml'), contains('2026-07-10,6000,1000,17.0%,missed,30,no,0'));
      expect(csv('l'), contains('missed,45,yes,1.05'));
      expect(csv('oz'), contains('missed,45,yes,35.5'));
    });

    test('daily email notes an adjusted day', () {
      expect(email(const [adjusted], 'daily'),
          contains('➕ Includes +1050 ml: 45 min exercise, hot day'));
      expect(email(const [plain], 'daily'), isNot(contains('Includes')));
      expect(email(const [atCeiling], 'daily'), isNot(contains('Includes')));
    });

    test('period email notes only the adjusted days', () {
      final text = email(const [adjusted, plain, atCeiling], 'weekly');

      expect('Includes'.allMatches(text), hasLength(1));
      expect(
        text,
        contains('(28.0%)\n      Includes +1050 ml: 45 min exercise, hot day'),
      );
    });
  });

  group('Reminders', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      await NotificationService.instance.init();
      calls.clear();
      // Reminders are scheduled against the real clock.
      now = DateTime.now();
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    List<String> bodies() => [
          for (final call in calls)
            if (call.method == 'zonedSchedule')
              (call.arguments as Map)['body'] as String,
        ];

    test('today uses today\'s target and later days the base', () {
      final at = DateTime(2026, 7, 8, 10);
      int remaining(DateTime time, {int consumed = 400}) =>
          NotificationService.reminderRemainingMl(
            time: time,
            now: at,
            todayTargetMl: 3000,
            laterTargetMl: 2500,
            consumedTodayMl: consumed,
          );

      expect(remaining(DateTime(2026, 7, 8, 20)), 2600);
      expect(remaining(DateTime(2026, 7, 8, 20), consumed: 3500), 0);
      expect(remaining(DateTime(2026, 7, 9, 8)), 2500);
    });

    test('saving replaces the reminders', () async {
      final provider = await newProvider();

      await adjust(provider, hot: true);

      expect(calls.first.method, 'cancelAll');
      expect(bodies(), isNotEmpty);
      // The last reminder is two days out, so it uses the base target.
      expect(bodies().last, contains('2500 ml'));
      expect(bodies().last, isNot(contains('3000 ml')));
      final todayCount = NotificationService.upcomingReminderTimes(
        now: DateTime.now(),
        wakeTime: provider.settings.wakeTime,
        sleepTime: provider.settings.sleepTime,
        intervalMin: provider.settings.reminderIntervalMin,
      ).where((t) => t.day == DateTime.now().day).length;
      if (todayCount > 0) expect(bodies().first, contains('3000 ml'));
    });

    test('clearing history replaces the raised reminders', () async {
      final provider = await newProvider();
      await adjust(provider, hot: true);
      calls.clear();

      await provider.clearHistoryOnly();

      expect(calls.first.method, 'cancelAll');
      expect(bodies(), isNotEmpty);
      expect(bodies(), everyElement(isNot(contains('3000 ml'))));
    });

    test('schedules nothing when notifications are off', () async {
      SharedPreferences.setMockInitialValues(
          {'onboarding_complete': true, 'notifications_on': false});
      final provider = await newProvider();

      expect(await adjust(provider, hot: true), isTrue);

      expect(bodies(), isEmpty);
      expect(provider.todayTargetMl, base + 500);
    });
  });
}
