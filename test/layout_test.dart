import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/ui/screens/export_summary_screen.dart';
import 'package:hydrio/ui/screens/history_screen.dart';
import 'package:hydrio/ui/screens/home_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _email = 'averylongfirstnameandlastname@example.com';

void main() {
  sqfliteFfiInit();

  /// Shows [screen] on a phone with a home indicator.
  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    double textScale = 1,
    DateTime? today,
  }) async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(
        {'onboarding_complete': true, 'export_email': _email});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);

    final provider =
        HydrioProvider(clock: () => today ?? DateTime(2032, 12, 15, 12));
    await tester.runAsync(() async {
      await provider.initialize();
      if (provider.todayLogs.isEmpty) await provider.logDrink(250);
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the last row scrolls clear of the tab bar (UI-006)',
      (tester) async {
    await show(tester, const HomeScreen());
    await tester.tap(find.text('SETTINGS'));
    await tester.pump();

    final footer = find.text('Your data stays on your phone.');
    await tester.drag(find.text('Gender'), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(footer).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byIcon(Icons.settings).last).dy - 10));

    await tester.pumpWidget(const SizedBox());
  });

  for (final (month, days, shown, hidden) in [
    (12, 31, ['1', '25', '30'], ['31']),
    (2, 29, ['1', '25', '29'], ['28']),
  ]) {
    testWidgets('monthly labels for a $days-day month do not collide (HIS-003)',
        (tester) async {
      await show(tester, const HistoryScreen(),
          today: DateTime(2032, month, 15, 12));
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();

      // Only the chart's labels: stat cards also show bare numbers.
      Finder label(String day) => find.descendant(
          of: find.byType(BarChart), matching: find.text(day));
      for (final day in shown) {
        expect(label(day), findsOneWidget);
      }
      for (final day in hidden) {
        expect(label(day), findsNothing);
      }
    });
  }

  testWidgets('the unit sits above the top axis value at large text (UI-008)',
      (tester) async {
    await show(tester, const HistoryScreen(), textScale: 2);
    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();

    final unit = tester.getRect(find.text('ml'));
    final axisValues = find.textContaining(RegExp(r'^\d,\d{3}$'));
    expect(axisValues, findsWidgets);
    for (final element in axisValues.evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(rect.overlaps(unit), isFalse);
      // One line: no wrapped digits.
      expect(rect.height, lessThan(30));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('export shows the whole email and period names (UI-008)',
      (tester) async {
    await show(tester, const ExportSummaryScreen(initialPeriod: 'monthly'),
        textScale: 1.6);
    // The screen reads the database before it shows the form.
    await tester.runAsync(() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });

    final field = tester.getSize(find.byType(TextField));
    expect(field.height, greaterThan(80)); // Wrapped onto a second line.
    for (final label in ['Daily', 'Weekly', 'Monthly']) {
      final text = tester.widget<Text>(find.text(label));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
    }
    expect(tester.takeException(), isNull);
  });
}
