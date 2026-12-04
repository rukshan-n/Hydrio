import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/notifications/notification_service.dart';
import 'package:hydrio/core/utils/progress_message.dart';

void main() {
  group('progressHeadline (HOME-013)', () {
    test('changes with progress and stays encouraging', () {
      expect(progressHeadline(0, 3000), contains('get started'));
      expect(progressHeadline(1800, 3000), contains('Good progress')); // 60%
      expect(progressHeadline(2700, 3000), contains('Almost there')); // 90%
      expect(progressHeadline(3000, 3000), contains('Goal reached'));
    });
  });

  group('pendingReminders (REM-012)', () {
    final now = DateTime(2026, 6, 1, 12);

    List<({DateTime time, int remainingMl})> pending(
            {required int consumed, int target = 2000}) =>
        NotificationService.pendingReminders(
          now: now,
          wakeTime: '07:00',
          sleepTime: '23:00',
          intervalMin: 90,
          todayTargetMl: target,
          laterTargetMl: 2000,
          consumedTodayMl: consumed,
        );

    test('nothing more today once the goal is met', () {
      final reminders = pending(consumed: 2000);
      expect(reminders, isNotEmpty);
      expect(reminders.where((r) => r.time.day == now.day), isEmpty);
      expect(reminders.map((r) => r.remainingMl), everyElement(2000));
    });

    test("today's reminders return if the target is raised", () {
      final today = pending(consumed: 2000, target: 2500)
          .where((r) => r.time.day == now.day);
      expect(today, isNotEmpty);
      expect(today.map((r) => r.remainingMl), everyElement(500));
    });
  });

  group('buildReminderMessage (REM-005)', () {
    String fmt(int ml) => '$ml mL';

    test('states suggested amount and remaining intake', () {
      for (var v = 0; v < 3; v++) {
        final msg = NotificationService.buildReminderMessage(
          variant: v,
          remainingMl: 740,
          cupSizeMl: 250,
          format: fmt,
        );
        expect(msg, contains('250 mL'));
        expect(msg, contains('740 mL'));
      }
    });

    test('suggestion never exceeds what is left', () {
      final msg = NotificationService.buildReminderMessage(
        variant: 0,
        remainingMl: 100,
        cupSizeMl: 250,
        format: fmt,
      );
      expect(msg, contains('~100 mL'));
      expect(msg, isNot(contains('250 mL')));
    });

    test('goal reached gives a congratulating message', () {
      final msg = NotificationService.buildReminderMessage(
        variant: 0,
        remainingMl: 0,
        cupSizeMl: 250,
        format: fmt,
      );
      expect(msg, contains('hit today'));
    });
  });
}
