import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/database/db_helper.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/ui/screens/today_screen.dart';
import 'package:hydrio/ui/widgets/adjust_today_card.dart';
import 'package:hydrio/ui/widgets/adjust_today_sheet.dart';
import 'package:hydrio/ui/widgets/hydrio_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const emptyCard = "Exercised or hot day? Adjust today's goal";
  const capNote =
      "We've capped today's goal to keep it comfortable and safe.";

  late DateTime now;

  /// Lets database work started by the UI finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<HydrioProvider> pumpToday(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    Size size = const Size(400, 1100),
  }) async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(
        {'onboarding_complete': true, ...prefs});
    now = DateTime(2026, 7, 8, 10);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = HydrioProvider(clock: () => now);
    await tester.runAsync(() async {
      await DbHelper.instance.clearAllData();
      await provider.initialize();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(body: TodayScreen(onSettingsTap: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  /// Disposes the screen so its periodic timer is cancelled.
  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  Future<void> openSheet(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(AdjustTodayCard));
    await tester.tap(find.byType(AdjustTodayCard));
    await tester.pumpAndSettle();
  }

  Future<void> tapInSheet(WidgetTester tester, String text) async {
    final finder = find.descendant(
        of: find.byType(AdjustTodaySheet), matching: find.text(text));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder inSheet(String text) => find.descendant(
      of: find.byType(AdjustTodaySheet), matching: find.text(text));

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<GradientButton>(find.widgetWithText(GradientButton, 'Save'))
          .onPressed !=
      null;

  testWidgets('Saving updates the card, target and message', (tester) async {
    final provider = await pumpToday(tester);
    expect(find.text('Adjust today'), findsOneWidget);
    expect(find.text(emptyCard), findsOneWidget);

    await openSheet(tester);
    expect(inSheet("Adjust today's goal"), findsOneWidget);
    expect(inSheet('Enter your total exercise for today'), findsOneWidget);
    expect(inSheet('2500 ml'), findsNWidgets(2)); // base and today

    await tapInSheet(tester, '45 min');
    expect(inSheet('Adds extra water for today only'), findsOneWidget);
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(inSheet('+550 ml'), findsOneWidget);
    expect(inSheet('+500 ml'), findsOneWidget);
    expect(inSheet('3550 ml'), findsOneWidget);
    expect(inSheet(capNote), findsNothing);
    // Nothing changes until Save.
    expect(provider.todayTargetMl, 2500);

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(find.byType(AdjustTodaySheet), findsNothing);
    expect(provider.todayTargetMl, 3550);
    expect(find.text('45 min exercise · Hot day'), findsOneWidget);
    expect(find.text('+1050 ml today'), findsOneWidget);
    expect(
      find.text("Today's goal is now 3550 ml. Sip at your own pace! 💧"),
      findsOneWidget,
    );
    await close(tester);
  });

  testWidgets('Removing every adjustment returns to the usual goal',
      (tester) async {
    final provider = await pumpToday(tester);
    await tester.runAsync(() => provider.saveTodayAdjustment(
        dayKey: provider.todayKey, exerciseMinutes: 30, hotDay: false));
    await tester.pumpAndSettle();
    expect(find.text('30 min exercise'), findsOneWidget);

    await openSheet(tester);
    await tapInSheet(tester, 'None');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(provider.todayTargetMl, 2500);
    expect(find.text(emptyCard), findsOneWidget);
    expect(find.text('Back to your usual goal.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Closing the sheet discards the draft', (tester) async {
    final provider = await pumpToday(tester);

    await openSheet(tester);
    await tapInSheet(tester, '60 min');
    await tester.tapAt(const Offset(10, 10)); // the barrier above the sheet
    await tester.pumpAndSettle();

    expect(find.byType(AdjustTodaySheet), findsNothing);
    expect(provider.todayExerciseMinutes, 0);
    expect(find.text(emptyCard), findsOneWidget);
    await close(tester);
  });

  testWidgets('Custom minutes are validated and reopen as Custom',
      (tester) async {
    final provider = await pumpToday(tester);
    await openSheet(tester);
    await tapInSheet(tester, 'Custom');

    const error = 'Enter minutes between 0 and 240';
    expect(find.text(error), findsOneWidget); // empty
    expect(saveEnabled(tester), isFalse);

    for (final bad in ['-5', '2.5', '241', 'abc', '99999999999999999999']) {
      await tester.enterText(find.byType(TextField), bad);
      await tester.pump();
      expect(find.text(error), findsOneWidget, reason: bad);
      expect(saveEnabled(tester), isFalse, reason: bad);
    }
    for (final good in ['0', '240', '75']) {
      await tester.enterText(find.byType(TextField), good);
      await tester.pump();
      expect(find.text(error), findsNothing, reason: good);
      expect(saveEnabled(tester), isTrue, reason: good);
    }

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(provider.todayExerciseMinutes, 75);

    await openSheet(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '75',
    );
    await close(tester);
  });

  testWidgets('At the maximum target the card and sheet say so', (tester) async {
    final provider = await pumpToday(tester,
        prefs: {'manual_override': true, 'daily_target_ml': 6000});

    await openSheet(tester);
    await tapInSheet(tester, '30 min');
    expect(inSheet(capNote), findsOneWidget);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(provider.todayTargetMl, 6000);
    expect(find.text('30 min exercise'), findsOneWidget);
    expect(find.text('Already at the daily maximum'), findsOneWidget);
    await close(tester);
  });

  testWidgets('A save after midnight starts the new day afresh',
      (tester) async {
    final provider = await pumpToday(tester);
    await openSheet(tester);
    await tapInSheet(tester, '60 min');

    now = DateTime(2026, 7, 9, 0, 1);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(find.byType(AdjustTodaySheet), findsOneWidget);
    expect(inSheet("It's a new day! Here's a fresh start for today."),
        findsOneWidget);
    expect(provider.todayExerciseMinutes, 0);
    expect(inSheet('2500 ml'), findsNWidgets(2));

    // The refreshed sheet saves to the new day.
    await tapInSheet(tester, '15 min');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(provider.todaySummary!.dayKey, '2026-07-09');
    expect(provider.todayExerciseMinutes, 15);
    await close(tester);
  });

  testWidgets('The card and chips are announced to screen readers',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final provider = await pumpToday(tester);
    await tester.runAsync(() => provider.saveTodayAdjustment(
        dayKey: provider.todayKey, exerciseMinutes: 45, hotDay: true));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(
          'Adjust today. 45 min exercise · Hot day. +1050 ml today'),
      findsOneWidget,
    );

    await openSheet(tester);
    expect(
      tester.getSemantics(inSheet('45 min')),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(inSheet('30 min')),
      isSemantics(isButton: true, isSelected: false),
    );
    semantics.dispose();
    await close(tester);
  });

  testWidgets('The sheet scrolls on a small screen with large text',
      (tester) async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final provider = HydrioProvider();
    await tester.runAsync(provider.initialize);

    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              // An open keyboard.
              viewInsets: const EdgeInsets.only(bottom: 250),
            ),
            child: child!,
          ),
          home: const Scaffold(
            resizeToAvoidBottomInset: false,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: AdjustTodaySheet(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapInSheet(tester, 'Custom');

    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();

    // Any overflow would already have failed the test.
    expect(tester.getRect(find.text('Save')).bottom, lessThanOrEqualTo(318));
  });
}
