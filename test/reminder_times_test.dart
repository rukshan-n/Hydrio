import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/notifications/notification_service.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  List<DateTime> times(
    DateTime now, {
    String wake = '07:00',
    String sleep = '22:00',
    int interval = 90,
  }) =>
      NotificationService.upcomingReminderTimes(
        now: now,
        wakeTime: wake,
        sleepTime: sleep,
        intervalMin: interval,
      );

  group('Reminder times', () {
    test('start at the local wake time and stop by the sleep time', () {
      final result = times(DateTime(2026, 11, 30, 5));

      expect(result.first, DateTime(2026, 11, 30, 7));
      expect(result[1], DateTime(2026, 11, 30, 8, 30));
      expect(result.where((t) => t.day == 30).last, DateTime(2026, 11, 30, 22));
    });

    test('cover three days, across a month end', () {
      final result = times(DateTime(2026, 11, 30, 5));

      expect(result.map((t) => (t.month, t.day)).toSet(),
          {(11, 30), (12, 1), (12, 2)});
    });

    test('skip slots that have already passed', () {
      final result = times(DateTime(2026, 11, 30, 11, 19));

      expect(result.first, DateTime(2026, 11, 30, 11, 30));
    });

    test('run past midnight for an overnight window', () {
      final result = times(
        DateTime(2026, 11, 30, 17),
        wake: '18:00',
        sleep: '02:00',
        interval: 120,
      );

      expect(result.take(5), [
        DateTime(2026, 11, 30, 18),
        DateTime(2026, 11, 30, 20),
        DateTime(2026, 11, 30, 22),
        DateTime(2026, 12, 1, 0),
        DateTime(2026, 12, 1, 2),
      ]);
    });

    test('are empty for an unusable schedule', () {
      final now = DateTime(2026, 11, 30, 5);

      expect(times(now, wake: 'bad'), isEmpty);
      expect(times(now, interval: 0), isEmpty);
    });

    test('keep the same instant when converted for scheduling', () {
      final local = times(DateTime(2026, 11, 30, 5)).first;
      final scheduled = tz.TZDateTime.from(local, tz.UTC);

      expect(scheduled.millisecondsSinceEpoch, local.millisecondsSinceEpoch);
      expect(scheduled.location.name, 'UTC');
    });
  });
}
