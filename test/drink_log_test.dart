import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/database/db_helper.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/ui/screens/drink_log_screen.dart';
import 'package:hydrio/ui/screens/today_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DateTime now;

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(
        {'onboarding_complete': true, 'gender': 'Male'});
    now = DateTime(2026, 7, 14, 10);
    await DbHelper.instance.clearAllData();
  });

  /// A provider on 15 July with 3,000 mL of 3,000 logged the day before.
  Future<HydrioProvider> providerAfterAFullDay() async {
    final provider = HydrioProvider(clock: () => now);
    await provider.initialize();
    await provider.logDrink(2750);
    await provider.logDrink(250);
    now = DateTime(2026, 7, 15, 10);
    await provider.loadTodayData();
    await provider.loadHistoryData();
    return provider;
  }

  test('editing and deleting recalculates a past day (LOG-007, LOG-008)',
      () async {
    final provider = await providerAfterAFullDay();
    var yesterday = await DbHelper.instance.getDailySummary('2026-07-14');
    expect(yesterday!.status, 'success');

    // A later target change must not rewrite yesterday's.
    await provider.updateSettings(provider.settings
        .copyWith(manualOverride: true, dailyTargetMl: 2000));

    final small = provider.allHistoryLogs.firstWhere((l) => l.amountMl == 250);
    await provider.deleteDrink(small.id!);

    yesterday = await DbHelper.instance.getDailySummary('2026-07-14');
    expect(yesterday!.totalMl, 2750);
    expect(yesterday.targetMl, 3000);
    expect(yesterday.status, 'missed');
    expect(provider.getHistoryData('weekly').successCount, 0);
    expect(provider.todaySummary!.totalMl, 0);

    await provider.undoDelete();
    yesterday = await DbHelper.instance.getDailySummary('2026-07-14');
    expect(yesterday!.status, 'success');

    final large = provider.allHistoryLogs.firstWhere((l) => l.amountMl == 2750);
    await provider.updateDrink(large, 1000);
    yesterday = await DbHelper.instance.getDailySummary('2026-07-14');
    expect(yesterday!.totalMl, 1250);
    expect(yesterday.completionPct, closeTo(1250 / 3000, 0.001));
  });

  /// Lets database work started by a tap finish.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      // Each database step needs its own turn to continue.
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  Future<HydrioProvider> show(WidgetTester tester, Widget screen) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
    final provider = HydrioProvider(clock: () => now);
    await tester.runAsync(() async {
      await provider.initialize();
      await provider.logDrink(250);
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pump();
    return provider;
  }

  testWidgets('Today edits a drink and rejects bad amounts (LOG-003, LOG-004)',
      (tester) async {
    final provider =
        await show(tester, Scaffold(body: TodayScreen(onSettingsTap: () {})));
    expect(find.text("Today's drinks"), findsOneWidget);

    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    for (final bad in ['0', '', '2001']) {
      await tester.enterText(find.byType(TextField), bad);
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Edit drink'), findsOneWidget, reason: bad);
    }
    expect(provider.todaySummary!.totalMl, 250);

    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(provider.todaySummary!.totalMl, 300);
    expect(find.text('Edit drink'), findsNothing);

    await tester.pumpWidget(const SizedBox()); // Stops the rollover timer.
  });

  testWidgets('deleting asks first and can be undone (LOG-005, LOG-006)',
      (tester) async {
    final provider = await show(tester, const DrinkLogScreen());

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await settle(tester);
    expect(provider.todayLogs, hasLength(1));

    await tester.drag(find.byType(ListTile), const Offset(-380, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(provider.todayLogs, isEmpty);
    expect(find.text('No drinks logged yet.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(provider.todaySummary!.totalMl, 250);
    expect(tester.takeException(), isNull);
  });
}
