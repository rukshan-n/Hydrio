import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/database/db_helper.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/ui/screens/history_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  // With one drink on the first day of use, the average equals that drink.
  const cases = [
    (ml: 333, unit: 'ml', value: '333', suffix: 'mL'),
    (ml: 333, unit: 'l', value: '0.33', suffix: 'L'),
    (ml: 1000, unit: 'ml', value: '1.0', suffix: 'L'),
    (ml: 1000, unit: 'l', value: '1', suffix: 'L'),
    (ml: 1800, unit: 'l', value: '1.8', suffix: 'L'),
  ];

  for (final c in cases) {
    testWidgets('average of ${c.ml} mL with unit ${c.unit} (AVG-015)',
        (tester) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues(
          {'onboarding_complete': true, 'unit': c.unit});
      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await DbHelper.instance.clearAllData();
        await provider.initialize();
        await provider.logDrink(c.ml);
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pump();

      // The day counts and axis can show the same digits, so look only in the
      // row that holds the average's unit.
      final suffix = find.text(' ${c.suffix}');
      expect(suffix, findsOneWidget);
      final row = find.ancestor(of: suffix, matching: find.byType(Row)).first;
      expect(find.descendant(of: row, matching: find.text(c.value)),
          findsOneWidget);
    });
  }
}
