import 'dart:io';
import 'dart:ui' show Rect;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/daily_summary_model.dart';
import '../models/drink_log_model.dart';
import 'volume_utils.dart';

class ExportHelper {
  /// Generates a CSV file summarizing daily history and drink logs, then triggers share sheet.
  static Future<void> shareCsvExport({
    required List<DailySummary> summaries,
    required List<DrinkLog> logs,
    required String unit,
    String? subjectEmail,
    Rect? sharePositionOrigin,
  }) async {
    final csvContent = generateCsvContent(
      summaries: summaries,
      logs: logs,
      unit: unit,
    );

    // Write to temporary file
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/hydrio_export_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv');
    await file.writeAsString(csvContent);

    // Trigger share sheet
    final xFile = XFile(file.path);
    await Share.shareXFiles(
      [xFile],
      text: 'Here is my Hydrio water log export.',
      subject: 'Hydrio Water Intake Export',
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// Generates the raw CSV content string.
  static String generateCsvContent({
    required List<DailySummary> summaries,
    required List<DrinkLog> logs,
    required String unit,
  }) {
    final buffer = StringBuffer();

    // 1. Daily Summaries Section
    buffer.writeln('=== DAILY SUMMARIES ===');
    buffer.writeln('Date,Target ($unit),Total Intake ($unit),Completion,Status,'
        'Exercise (min),Hot Day,Extra ($unit)');

    for (final summary in summaries) {
      final target = formatExportAmount(summary.targetMl, unit);
      final total = formatExportAmount(summary.totalMl, unit);
      final percentage = '${(summary.completionPct * 100).toStringAsFixed(1)}%';
      final hotDay = summary.hotDay ? 'yes' : 'no';
      final extra = formatExportAmount(summary.extraMl, unit);
      buffer.writeln('${summary.dayKey},$target,$total,$percentage,${summary.status},'
          '${summary.exerciseMinutes},$hotDay,$extra');
    }

    buffer.writeln(); // Blank line separator

    // 2. Individual Logs Section
    buffer.writeln('=== INDIVIDUAL INTAKE LOGS ===');
    buffer.writeln('Date,Time,Amount ($unit)');

    for (final log in logs) {
      final dateTime = DateTime.fromMillisecondsSinceEpoch(log.timestamp);
      final dateStr = DateFormat('yyyy-MM-dd').format(dateTime);
      final timeStr = DateFormat('HH:mm:ss').format(dateTime);
      final amount = formatExportAmount(log.amountMl, unit);
      buffer.writeln('$dateStr,$timeStr,$amount');
    }

    return buffer.toString();
  }

  /// Generates the email body.
  ///
  /// Mail links and the share sheet carry plain text only, so the styling
  /// uses emoji and symbols. Avoid column alignment, which breaks in the
  /// proportional fonts used by mail apps.
  static String generateEmailContent({
    required List<DailySummary> summaries,
    required List<DrinkLog> logs,
    required String unit,
    required String period,
  }) {
    final buffer = StringBuffer();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String amount(int ml) => '${formatExportAmount(ml, unit)} $unit';

    if (period.toLowerCase() == 'daily') {
      final summary = summaries.isNotEmpty
          ? summaries.first
          : DailySummary(dayKey: todayStr, targetMl: 2000, totalMl: 0, completionPct: 0.0, status: 'missed');
      final remainingMl = summary.targetMl - summary.totalMl;

      buffer.writeln('💧 HYDRIO · DAILY SUMMARY');
      buffer.writeln('📅 ${_prettyDate(summary.dayKey)}');
      buffer.writeln();
      buffer.writeln(_progressLine(summary.completionPct));
      buffer.writeln();
      buffer.writeln(_heading('OVERVIEW'));
      buffer.writeln('🎯 Daily target: ${amount(summary.targetMl)}');
      final note = _adjustmentNote(summary, amount);
      if (note != null) {
        buffer.writeln('➕ $note');
      }
      buffer.writeln('🥤 Total consumed: ${amount(summary.totalMl)}');
      if (remainingMl > 0) {
        buffer.writeln('💦 Remaining: ${amount(remainingMl)}');
      }
      buffer.writeln(
          '${_statusIcon(summary, todayStr)} Status: ${_statusLabel(summary, todayStr)}');
      buffer.writeln();
      buffer.writeln(_heading('DRINK LOG'));
      if (logs.isEmpty) {
        buffer.writeln('No drinks logged yet.');
      }
      for (final log in logs) {
        buffer.writeln(_logLine(log, amount));
      }
    } else {
      final periodType = period.toLowerCase() == 'weekly' ? 'WEEKLY' : 'MONTHLY';
      final dateRange = summaries.isNotEmpty
          ? '${_prettyDate(summaries.first.dayKey)} – ${_prettyDate(summaries.last.dayKey)}'
          : _prettyDate(todayStr);

      int totalTargetMl = 0;
      int totalConsumedMl = 0;
      int successCount = 0;
      for (final s in summaries) {
        totalTargetMl += s.targetMl;
        totalConsumedMl += s.totalMl;
        if (s.status == 'success') {
          successCount++;
        }
      }

      final avgTargetMl = summaries.isNotEmpty ? (totalTargetMl / summaries.length).round() : 2000;
      final avgConsumedMl = summaries.isNotEmpty ? (totalConsumedMl / summaries.length).round() : 0;

      buffer.writeln('💧 HYDRIO · $periodType SUMMARY');
      buffer.writeln('📅 $dateRange');
      buffer.writeln();
      buffer.writeln(_progressLine(
          totalTargetMl > 0 ? totalConsumedMl / totalTargetMl : 0));
      buffer.writeln();
      buffer.writeln(_heading('OVERVIEW'));
      buffer.writeln('🎯 Daily target: ${amount(avgTargetMl)}');
      buffer.writeln('🥤 Total consumed: ${amount(totalConsumedMl)}');
      buffer.writeln('📊 Daily average: ${amount(avgConsumedMl)}');
      buffer.writeln('🏆 Days met: $successCount of ${summaries.length}');
      buffer.writeln();
      buffer.writeln(_heading('DAY BY DAY'));
      for (final s in summaries) {
        buffer.writeln(
            '${_statusIcon(s, todayStr)} ${_prettyDate(s.dayKey)} · ${_statusLabel(s, todayStr)}');
        buffer.writeln(
            '      ${formatExportAmount(s.totalMl, unit)} of ${amount(s.targetMl)} (${_percent(s.completionPct)})');
        final note = _adjustmentNote(s, amount);
        if (note != null) {
          buffer.writeln('      $note');
        }
      }
      buffer.writeln();
      buffer.writeln(_heading('DRINK LOG'));
      if (logs.isEmpty) {
        buffer.writeln('No drinks logged yet.');
      }
      String? currentDay;
      for (final log in logs) {
        final day = DateFormat('yyyy-MM-dd')
            .format(DateTime.fromMillisecondsSinceEpoch(log.timestamp));
        if (day != currentDay) {
          if (currentDay != null) buffer.writeln();
          buffer.writeln('📅 ${_prettyDate(day)}');
          currentDay = day;
        }
        buffer.writeln(_logLine(log, amount));
      }
    }

    buffer.writeln();
    buffer.writeln('💙 Sent from Hydrio - Stay hydrated, every day.');
    return buffer.toString();
  }

  /// "Includes +1050 ml: 45 min exercise, hot day", or null when nothing was
  /// added to the day's target.
  static String? _adjustmentNote(
      DailySummary summary, String Function(int ml) amount) {
    if (summary.extraMl <= 0) return null;
    final reasons = [
      if (summary.exerciseMinutes > 0)
        '${summary.exerciseMinutes} min exercise',
      if (summary.hotDay) 'hot day',
    ];
    return 'Includes +${amount(summary.extraMl)}: ${reasons.join(', ')}';
  }

  /// "Wed, 8 Jul 2026" for a "yyyy-MM-dd" key.
  static String _prettyDate(String dayKey) {
    final date = DateTime.tryParse(dayKey);
    return date == null ? dayKey : DateFormat('EEE, d MMM yyyy').format(date);
  }

  static String _heading(String title) => '━━━ $title ━━━';

  static String _percent(double ratio) =>
      '${(ratio * 100).toStringAsFixed(1)}%';

  /// A ten-block bar. Blocks fill only when fully reached, so the bar is
  /// full only once the goal is met.
  static String _progressLine(double ratio) {
    final filled = (ratio * 10).floor().clamp(0, 10);
    return '${'🟦' * filled}${'⬜' * (10 - filled)} ${_percent(ratio)}';
  }

  /// Today can still reach its goal, so it is not reported as missed.
  static String _statusIcon(DailySummary summary, String todayKey) {
    if (summary.status == 'success') return '✅';
    return summary.dayKey == todayKey ? '⏳' : '❌';
  }

  static String _statusLabel(DailySummary summary, String todayKey) {
    if (summary.status == 'success') return 'Goal met';
    return summary.dayKey == todayKey ? 'In progress' : 'Missed';
  }

  static String _logLine(DrinkLog log, String Function(int ml) amount) {
    final time = DateFormat('HH:mm')
        .format(DateTime.fromMillisecondsSinceEpoch(log.timestamp));
    return '• $time  —  ${amount(log.amountMl)}';
  }

  /// Generates the subject line based on period and summaries.
  static String getEmailSubject({
    required List<DailySummary> summaries,
    required String period,
  }) {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    if (period.toLowerCase() == 'daily') {
      return 'Hydrio Daily Summary - $todayStr';
    } else {
      final periodType = period.toLowerCase() == 'weekly' ? 'Weekly' : 'Monthly';
      String dateRange = '';
      if (summaries.isNotEmpty) {
        dateRange = '${summaries.first.dayKey} to ${summaries.last.dayKey}';
      } else {
        dateRange = todayStr;
      }
      return 'Hydrio $periodType Summary - $dateRange';
    }
  }

  /// Shares plain text using share_plus.
  ///
  /// [sharePositionOrigin] anchors the share sheet. iPad and newer iOS
  /// versions reject the request without it.
  static Future<void> shareContent({
    required String text,
    required String subject,
    Rect? sharePositionOrigin,
  }) async {
    await Share.share(
      text,
      subject: subject,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// Launches a mailto intent. Returns true if successful.
  static Future<bool> launchMailto({
    required String email,
    required String subject,
    required String body,
  }) async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: email,
      query: encodeQueryParameters(<String, String>{
        'subject': subject,
        'body': body,
      }),
    );

    try {
      if (await canLaunchUrl(emailLaunchUri)) {
        return await launchUrl(emailLaunchUri);
      }
    } catch (_) {
      // Fallback
    }
    return false;
  }

  static String? encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map((MapEntry<String, String> e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }
}
