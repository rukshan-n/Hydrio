import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:hydrio/core/models/daily_summary_model.dart';
import 'package:hydrio/core/models/drink_log_model.dart';
import 'package:hydrio/core/utils/export_helper.dart';
import 'package:hydrio/core/utils/volume_utils.dart';

void main() {
  group('ExportHelper Content Generation Tests', () {
    final testSummaries = [
      DailySummary(
        dayKey: '2026-07-08',
        targetMl: 2000,
        totalMl: 2500,
        completionPct: 1.25,
        status: 'success',
      ),
      DailySummary(
        dayKey: '2026-07-09',
        targetMl: 2000,
        totalMl: 1500,
        completionPct: 0.75,
        status: 'missed',
      ),
    ];

    final testLogs = [
      DrinkLog(
        id: 1,
        amountMl: 500,
        timestamp: DateTime(2026, 7, 8, 8, 30).millisecondsSinceEpoch,
        dayKey: '2026-07-08',
      ),
      DrinkLog(
        id: 2,
        amountMl: 2000,
        timestamp: DateTime(2026, 7, 8, 14, 0).millisecondsSinceEpoch,
        dayKey: '2026-07-08',
      ),
      DrinkLog(
        id: 3,
        amountMl: 1500,
        timestamp: DateTime(2026, 7, 9, 10, 15).millisecondsSinceEpoch,
        dayKey: '2026-07-09',
      ),
    ];

    test('generateCsvContent format is correct (mL unit)', () {
      final csv = ExportHelper.generateCsvContent(
        summaries: testSummaries,
        logs: testLogs,
        unit: 'ml',
      );

      expect(csv, contains('=== DAILY SUMMARIES ==='));
      expect(csv, contains('Date,Target (ml),Total Intake (ml),Completion,Status'));
      expect(csv, contains('2026-07-08,2000,2500,125.0%,success'));
      expect(csv, contains('2026-07-09,2000,1500,75.0%,missed'));
      expect(csv, contains('=== INDIVIDUAL INTAKE LOGS ==='));
      expect(csv, contains('Date,Time,Amount (ml)'));
      expect(csv, contains('2026-07-08,08:30:00,500'));
      expect(csv, contains('2026-07-08,14:00:00,2000'));
      expect(csv, contains('2026-07-09,10:15:00,1500'));
    });

    test('generateCsvContent format converts properly (oz unit)', () {
      final csv = ExportHelper.generateCsvContent(
        summaries: testSummaries,
        logs: testLogs,
        unit: 'oz',
      );

      expect(csv, contains('Target (oz),Total Intake (oz)'));
      // 2000 mL * 0.033814 = 67.6 oz
      expect(csv, contains('2026-07-08,67.6,84.5,125.0%,success'));
      expect(csv, contains('Amount (oz)'));
      // 500 mL * 0.033814 = 16.9 oz
      expect(csv, contains('2026-07-08,08:30:00,16.9'));
    });

    test('generateCsvContent keeps decimals in litres (EXP-015)', () {
      final csv = ExportHelper.generateCsvContent(
        summaries: testSummaries,
        logs: testLogs,
        unit: 'l',
      );

      expect(csv, contains('Target (l),Total Intake (l)'));
      expect(csv, contains('2026-07-08,2,2.5,125.0%,success'));
      expect(csv, contains('2026-07-09,2,1.5,75.0%,missed'));
      expect(csv, contains('2026-07-08,08:30:00,0.5'));
      expect(formatExportAmount(330, 'l'), '0.33');
      expect(formatExportAmount(2250, 'l'), '2.25');
    });

    test('unit helpers parse comma decimals and convert (LOG-016)', () {
      expect(parseDecimalInput('2,5'), 2.5);
      expect(parseDecimalInput('2.5'), 2.5);
      expect(parseDecimalInput('abc'), isNull);
      expect(unitToMl(2.5, 'l'), 2500);
      expect(unitToMl(0.5, 'l'), 500);
      expect(unitToMl(330, 'ml'), 330);
      expect(unitToMl(16.9, 'oz'), 500);
      expect(mlToInputText(2250, 'l'), '2.25');
      expect(mlToInputText(3000, 'l'), '3');
    });

    test('generateEmailContent formats Daily period correctly', () {
      final emailText = ExportHelper.generateEmailContent(
        summaries: [testSummaries.first],
        logs: [testLogs[0], testLogs[1]],
        unit: 'ml',
        period: 'daily',
      );

      expect(emailText, contains('💧 HYDRIO · DAILY SUMMARY'));
      expect(emailText, contains('📅 Wed, 8 Jul 2026'));
      expect(emailText, contains('🟦🟦🟦🟦🟦🟦🟦🟦🟦🟦 125.0%'));
      expect(emailText, contains('🎯 Daily target: 2000 ml'));
      expect(emailText, contains('🥤 Total consumed: 2500 ml'));
      expect(emailText, isNot(contains('Remaining')));
      expect(emailText, contains('✅ Status: Goal met'));
      expect(emailText, contains('• 08:30  —  500 ml'));
      expect(emailText, contains('• 14:00  —  2000 ml'));
    });

    test('generateEmailContent shows today as in progress with the amount left', () {
      final now = DateTime.now();
      final todayKey = DateFormat('yyyy-MM-dd').format(now);

      final emailText = ExportHelper.generateEmailContent(
        summaries: [
          DailySummary(
            dayKey: todayKey,
            targetMl: 2000,
            totalMl: 1990,
            completionPct: 0.995,
            status: 'missed',
          ),
        ],
        logs: const [],
        unit: 'ml',
        period: 'daily',
      );

      // Not quite at the goal, so the last block stays empty.
      expect(emailText, contains('🟦🟦🟦🟦🟦🟦🟦🟦🟦⬜ 99.5%'));
      expect(emailText, contains('💦 Remaining: 10 ml'));
      expect(emailText, contains('⏳ Status: In progress'));
      expect(emailText, contains('No drinks logged yet.'));
    });

    test('generateEmailContent formats Weekly period correctly', () {
      final emailText = ExportHelper.generateEmailContent(
        summaries: testSummaries,
        logs: testLogs,
        unit: 'ml',
        period: 'weekly',
      );

      expect(emailText, contains('💧 HYDRIO · WEEKLY SUMMARY'));
      expect(emailText, contains('📅 Wed, 8 Jul 2026 – Thu, 9 Jul 2026'));
      expect(emailText, contains('🟦🟦🟦🟦🟦🟦🟦🟦🟦🟦 100.0%'));
      expect(emailText, contains('📊 Daily average: 2000 ml')); // average of 2500 and 1500 is 2000
      expect(emailText, contains('🏆 Days met: 1 of 2'));
      expect(emailText, contains('✅ Wed, 8 Jul 2026 · Goal met\n      2500 of 2000 ml (125.0%)'));
      expect(emailText, contains('❌ Thu, 9 Jul 2026 · Missed\n      1500 of 2000 ml (75.0%)'));
      // Drinks are grouped under their day.
      expect(emailText, contains('📅 Wed, 8 Jul 2026\n• 08:30  —  500 ml\n• 14:00  —  2000 ml'));
      expect(emailText, contains('📅 Thu, 9 Jul 2026\n• 10:15  —  1500 ml'));
    });

    test('getEmailSubject produces appropriate subject lines', () {
      final subjectDaily = ExportHelper.getEmailSubject(
        summaries: testSummaries,
        period: 'daily',
      );
      final subjectWeekly = ExportHelper.getEmailSubject(
        summaries: testSummaries,
        period: 'weekly',
      );

      expect(subjectDaily, startsWith('Hydrio Daily Summary -'));
      expect(subjectWeekly, equals('Hydrio Weekly Summary - 2026-07-08 to 2026-07-09'));
    });
  });
}
