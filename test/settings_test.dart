import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/core/models/settings_model.dart';
import 'package:hydrio/ui/screens/settings_screen.dart';

void main() {
  sqfliteFfiInit();

  group('Hydrio Settings Screen Tests', () {
    testWidgets('Settings screen renders all rows and values', (WidgetTester tester) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'gender': 'Female',
        'age': 28,
        'daily_target_ml': 2200,
        'unit': 'ml',
        'wake_time': '07:00',
        'sleep_time': '23:00',
        'cup_size_ml': 250,
        'notifications_on': true,
        'export_email': 'me@mail.com',
      });

      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<HydrioProvider>.value(
            value: provider,
            child: const SettingsScreen(),
          ),
        ),
      );

      await tester.pump();

      // Verify page titles and elements
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Gender'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Age'), findsOneWidget);
      expect(find.text('28'), findsOneWidget);
      expect(find.text('Daily Target'), findsOneWidget);
      expect(find.text('2200 ml'), findsOneWidget); // volume formatted
      expect(find.text('Clear local history'), findsOneWidget);
      expect(find.text('Your data stays on your phone.'), findsOneWidget);
      expect(find.text('Reminder interval'), findsOneWidget); // REM-022
      expect(find.text('120 min'), findsOneWidget);
    });

    testWidgets('Settings clearHistoryOnly clears database but preserves settings', (WidgetTester tester) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'gender': 'Female',
        'age': 28,
        'daily_target_ml': 2200,
        'unit': 'ml',
      });

      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
        // Log a drink first
        await provider.logDrink(250);
        // Verify we have logs
        expect(provider.todayLogs.length, 1);
        expect(provider.todaySummary?.totalMl, 250);

        // Perform clearHistoryOnly
        await provider.clearHistoryOnly();

        // Verify history and today logs are reset
        expect(provider.todayLogs.isEmpty, true);
        expect(provider.todaySummary?.totalMl, 0);

        // Verify settings are intact
        expect(provider.settings.gender, 'Female');
        expect(provider.settings.age, 28);
        expect(provider.settings.dailyTargetMl, 2200);
      });
    });

    /// Opens the gender picker on a Female profile and saves "Male".
    Future<HydrioProvider> changeGenderToMale(
      WidgetTester tester, {
      int target = 2200,
      bool manualOverride = false,
    }) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'gender': 'Female',
        'daily_target_ml': target,
        'manual_override': manualOverride,
        'unit': 'ml',
      });

      final provider = HydrioProvider();
      await tester.runAsync(provider.initialize);

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );

      await tester.tap(find.text('Gender'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Male'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      return provider;
    }

    /// Taps a dialog button and waits for the settings to be saved.
    Future<void> answer(WidgetTester tester, String label) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    for (final manualOverride in [false, true]) {
      final kind = manualOverride ? 'custom' : 'automatic';

      testWidgets('Changing gender asks before updating an $kind target',
          (WidgetTester tester) async {
        final provider = await changeGenderToMale(tester,
            manualOverride: manualOverride);

        expect(find.text('Update Daily Target?'), findsOneWidget);
        // Nothing is saved until the user answers.
        expect(provider.settings.gender, 'Female');

        await answer(tester, 'Update');

        expect(provider.settings.gender, 'Male');
        expect(provider.calculatedDailyTarget, 3000);
        expect(provider.settings.manualOverride, false);
      });

      testWidgets('Changing gender can keep an $kind target',
          (WidgetTester tester) async {
        final provider = await changeGenderToMale(tester,
            manualOverride: manualOverride);

        await answer(tester, 'Keep Current');

        expect(provider.settings.gender, 'Male');
        expect(provider.calculatedDailyTarget, 2200);
        expect(provider.settings.manualOverride, true);
      });
    }

    testWidgets('Tapping outside the target question does not dismiss it',
        (WidgetTester tester) async {
      await changeGenderToMale(tester);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.text('Update Daily Target?'), findsOneWidget);
    });

    testWidgets('Liters unit setting formatting', (WidgetTester tester) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'unit': 'l',
      });

      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
        // 2000 ml formatted to Liters
        expect(provider.formatVolume(2000), '2 L');
        // 250 ml formatted to Liters
        expect(provider.formatVolume(250), '0.25 L');
        // 1200 ml formatted to Liters
        expect(provider.formatVolume(1200), '1.2 L');
      });
    });
  });
}
