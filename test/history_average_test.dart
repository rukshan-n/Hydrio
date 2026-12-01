import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/database/db_helper.dart';
import 'package:hydrio/core/models/daily_summary_model.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/core/utils/export_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  // Wednesday 15 July 2026: the week starts on Monday 13 July.
  final wednesday = DateTime(2026, 7, 15, 10);
  late DateTime now;

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    now = wednesday;
    await DbHelper.instance.clearAllData();
  });

  /// Saves a finished day, as if the app had been used on it.
  Future<void> seed(String dayKey, int totalMl) {
    return DbHelper.instance.upsertDailySummary(DailySummary(
      dayKey: dayKey,
      targetMl: 2500,
      totalMl: totalMl,
      completionPct: totalMl / 2500 > 1 ? 1 : totalMl / 2500,
      status: totalMl >= 2500 ? 'success' : 'missed',
    ));
  }

  /// A provider with 1,000 mL logged today.
  Future<HydrioProvider> newProvider() async {
    final provider = HydrioProvider(clock: () => now);
    await provider.initialize();
    await provider.logDrink(1000);
    return provider;
  }

  String email(ExportPeriodDataResult data, String period) =>
      ExportHelper.generateEmailContent(
        summaries: data.summaries,
        logs: data.logs,
        unit: 'ml',
        period: period,
      );

  test('a skipped day counts as zero on screen and in the email', () async {
    await seed('2026-07-13', 2000); // Tuesday has no record.
    final provider = await newProvider();

    final screen = provider.getHistoryData('weekly');
    expect(screen.averageIntake, 1000);
    expect(screen.successCount, 0);
    expect(screen.missedCount, 3);

    final exported = await provider.getPeriodData('weekly');
    expect(exported.summaries.map((s) => s.dayKey),
        ['2026-07-13', '2026-07-14', '2026-07-15']);
    expect(exported.summaries[1].totalMl, 0);
    expect(exported.summaries[1].targetMl, 2500);
    expect(exported.summaries[1].status, 'missed');
    expect(email(exported, 'weekly'), contains('📊 Daily average: 1000 ml'));
    expect(email(exported, 'weekly'), contains('🏆 Days met: 0 of 3'));
  });

  test('days before the first use are not counted', () async {
    final provider = await newProvider();

    for (final period in ['weekly', 'monthly']) {
      final screen = provider.getHistoryData(period);
      expect(screen.averageIntake, 1000, reason: period);
      expect(screen.missedCount, 1, reason: period);
      final yesterday =
          screen.chartBars.firstWhere((b) => b.date!.day == 14);
      expect(yesterday.tooltipText, 'Jul 14: -', reason: period);

      final exported = await provider.getPeriodData(period);
      expect(exported.summaries.map((s) => s.dayKey), ['2026-07-15'],
          reason: period);
      expect(email(exported, period), contains('🏆 Days met: 0 of 1'));
    }
  });

  test('a first use before the period counts the whole period', () async {
    await seed('2026-06-20', 2500);
    final provider = await newProvider();

    expect(provider.getHistoryData('weekly').averageIntake, 1000 / 3);
    expect(provider.getHistoryData('monthly').averageIntake, 1000 / 15);

    final month = await provider.getPeriodData('monthly');
    expect(month.summaries.length, 15);
    expect(month.summaries.first.dayKey, '2026-07-01');
    expect(email(month, 'monthly'), contains('📊 Daily average: 67 ml'));
  });

  test('clearing history starts counting again from today', () async {
    await seed('2026-07-13', 2000);
    final provider = await newProvider();

    await provider.clearHistoryOnly();

    expect(provider.getHistoryData('weekly').missedCount, 1);
    final exported = await provider.getPeriodData('weekly');
    expect(exported.summaries.map((s) => s.dayKey), ['2026-07-15']);
  });

  test('the daily export holds only today', () async {
    await seed('2026-07-13', 2000);
    final provider = await newProvider();

    final exported = await provider.getPeriodData('daily');
    expect(exported.summaries.map((s) => s.dayKey), ['2026-07-15']);
    expect(exported.summaries.single.totalMl, 1000);
  });
}
