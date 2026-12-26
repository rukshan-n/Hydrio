import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrio/core/models/settings_model.dart';
import 'package:hydrio/core/notifications/notification_service.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/main.dart';
import 'package:hydrio/ui/screens/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  var requests = 0;
  var granted = true;

  setUp(() {
    requests = 0;
    granted = true;
    NotificationService.instance.permissionRequestOverride = () async {
      requests++;
      return granted;
    };
  });

  tearDown(
      () => NotificationService.instance.permissionRequestOverride = null);

  test('launch asks only when onboarded with notifications on (NTF-038)',
      () async {
    final settings = HydrioSettings.defaultSettings();
    await requestLaunchPermission(settings);
    await requestLaunchPermission(
        settings.copyWith(onboardingComplete: true, notificationsOn: false));
    expect(requests, 0);

    await requestLaunchPermission(
        settings.copyWith(onboardingComplete: true, notificationsOn: true));
    expect(requests, 1);
  });

  Future<HydrioProvider> tapToggle(WidgetTester tester) async {
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(
        {'onboarding_complete': true, 'notifications_on': false});
    final provider = HydrioProvider();
    await tester.runAsync(() => provider.initialize());

    await tester.pumpWidget(
      ChangeNotifierProvider<HydrioProvider>.value(
        value: provider,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pump();

    final toggle = find.byType(Switch).at(1);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    }
    await tester.pumpAndSettle();
    return provider;
  }

  testWidgets('turning notifications on requests permission', (tester) async {
    final provider = await tapToggle(tester);

    expect(requests, 1);
    expect(provider.settings.notificationsOn, isTrue);
  });

  testWidgets('a refused permission leaves them off and explains why',
      (tester) async {
    granted = false;
    final provider = await tapToggle(tester);

    expect(requests, 1);
    expect(provider.settings.notificationsOn, isFalse);
    expect(find.text('Notifications are blocked'), findsOneWidget);
  });
}
