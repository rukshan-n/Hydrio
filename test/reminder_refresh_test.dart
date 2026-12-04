import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/notifications/notification_service.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/ui/screens/today_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CountingProvider extends HydrioProvider {
  int refreshes = 0;

  @override
  Future<void> refreshReminders() async => refreshes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <String>[];

  setUp(() {
    databaseFactory = databaseFactoryFfi;
    calls.clear();
  });

  group('Refreshing reminders', () {
    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'initialize' ? true : null;
      });
      await NotificationService.instance.init();
      calls.clear();
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    Future<HydrioProvider> providerWith(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      final provider = HydrioProvider();
      await provider.initialize();
      return provider;
    }

    test('replaces the pending reminders', () async {
      final provider = await providerWith({'onboarding_complete': true});

      await provider.refreshReminders();

      expect(calls.first, 'cancelAll');
      expect(calls.skip(1), isNotEmpty);
      expect(calls.skip(1), everyElement('zonedSchedule'));
    });

    test('does nothing before onboarding is complete', () async {
      final provider = await providerWith({});

      await provider.refreshReminders();

      expect(calls, isEmpty);
    });

    test('only cancels when reminders are switched off', () async {
      final provider = await providerWith(
          {'onboarding_complete': true, 'notifications_on': false});

      await provider.refreshReminders();

      expect(calls, ['cancelAll']);
    });

    test('congratulates only once when the goal is reached (REM-013)', () async {
      SharedPreferences.setMockInitialValues({'onboarding_complete': true});
      // A day no other test writes to.
      final provider = HydrioProvider(clock: () => DateTime(2031, 3, 5, 12));
      await provider.initialize();
      for (final log in List.of(provider.todayLogs)) {
        await provider.deleteDrink(log.id!);
      }
      calls.clear();

      await provider.logDrink(provider.todayTargetMl - 100);
      expect(calls, isNot(contains('show')));

      await provider.logDrink(100);
      expect(calls.where((c) => c == 'show'), hasLength(1));
      expect(calls.last, 'show');

      await provider.logDrink(250);
      // Dropping below the target and reaching it again stays quiet.
      await provider.deleteDrink(provider.todayLogs.first.id!);
      await provider.deleteDrink(provider.todayLogs.first.id!);
      await provider.logDrink(provider.todayTargetMl);
      expect(calls.where((c) => c == 'show'), hasLength(1));
    });

    test('does not mix overlapping requests', () async {
      final provider = await providerWith({'onboarding_complete': true});
      await provider.refreshReminders();
      final singleRun = List.of(calls);
      calls.clear();

      await Future.wait(
          [provider.refreshReminders(), provider.refreshReminders()]);

      expect(calls, [...singleRun, ...singleRun]);
    });
  });

  testWidgets('Resuming the app refreshes reminders', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});
    final provider = _CountingProvider();
    await tester.runAsync(provider.initialize);

    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(body: TodayScreen(onSettingsTap: () {})),
        ),
      ),
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(provider.refreshes, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(provider.refreshes, 1);

    // Dispose the screen so its periodic timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
