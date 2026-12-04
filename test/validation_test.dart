import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/core/utils/email_utils.dart';
import 'package:hydrio/ui/screens/add_water_screen.dart';
import 'package:hydrio/ui/screens/export_summary_screen.dart';
import 'package:hydrio/ui/screens/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<HydrioProvider> show(
    WidgetTester tester,
    Widget screen, {
    String unit = 'ml',
  }) async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(
        {'onboarding_complete': true, 'unit': unit});
    final provider = HydrioProvider(clock: () => DateTime(2033, 4, 5, 12));
    await tester.runAsync(provider.initialize);
    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pump();
    return provider;
  }

  test('email addresses', () {
    for (final good in [
      'a@my-domain.com',
      'first.last+tag@mail.co.uk',
      "o'brien@example.org",
      ' me@mail.com ',
    ]) {
      expect(isValidEmail(good), isTrue, reason: good);
    }
    for (final bad in [
      'me',
      'me@mail',
      'me@mail.c',
      'me@mail..com',
      'me@@mail.com',
      'me @mail.com',
    ]) {
      expect(isValidEmail(bad), isFalse, reason: bad);
    }
  });

  for (final (unit, tooMuch, message) in [
    ('ml', '2001', 'Amount must be between 1 and 2000 ml'),
    ('l', '2.5', 'Amount must be between 0.001 and 2 L'),
  ]) {
    testWidgets('custom amount limits are stated in $unit (HOME-009)',
        (tester) async {
      await show(tester, const AddWaterScreen(), unit: unit);
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), tooMuch);
      await tester.pump();

      expect(find.text(message), findsOneWidget);
    });
  }

  testWidgets('a bad email blocks sharing from Export (EXP-03)', (tester) async {
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call.method);
      return 'ok';
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);

    final provider = await show(tester, const SizedBox());
    await tester.runAsync(() async {
      if (provider.todayLogs.isEmpty) await provider.logDrink(250);
    });
    await show(tester, const ExportSummaryScreen(initialPeriod: 'daily'));
    // The screen reads the database before it shows the form.
    await tester.runAsync(() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });

    await tester.enterText(find.byType(TextField), 'me@');
    await tester.tap(find.text('OPEN SHARE SHEET'));
    await tester.pump();

    expect(find.text(emailErrorMessage), findsOneWidget);
    expect(calls, isEmpty);

    // Cleared, the address is optional again.
    await tester.enterText(find.byType(TextField), '');
    await tester.runAsync(() async {
      await tester.tap(find.text('OPEN SHARE SHEET'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text(emailErrorMessage), findsNothing);
    expect(calls, isNotEmpty);
  });

  testWidgets('Settings reports a bad email only when finished (EXP-011)',
      (tester) async {
    final provider = await show(tester, const SettingsScreen());
    await tester.ensureVisible(find.text('Export email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export email'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'me@');
    await tester.pump();
    expect(find.text(emailErrorMessage), findsNothing);

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text(emailErrorMessage), findsOneWidget);
    expect(provider.settings.exportEmail, isEmpty);

    await tester.enterText(find.byType(TextField), 'me@my-domain.com');
    await tester.pump();
    expect(find.text(emailErrorMessage), findsNothing);
  });
}
