import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/models/settings_model.dart';
import 'core/notifications/notification_service.dart';
import 'core/providers/hydrio_provider.dart';
import 'core/theme/app_theme.dart';
import 'ui/screens/welcome_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait only
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize notification service
  final notificationService = NotificationService.instance;
  await notificationService.init();

  // Create provider state and initialize it
  final provider = HydrioProvider();
  await provider.initialize();

  unawaited(requestLaunchPermission(provider.settings));

  // Not awaited, so scheduling does not delay the first frame.
  unawaited(provider.refreshReminders());

  runApp(
    ChangeNotifierProvider<HydrioProvider>.value(
      value: provider,
      child: const HydrioApp(),
    ),
  );
}

/// Returning users who want reminders re-check permission at launch.
/// First-time users are asked at the end of onboarding, after they have
/// confirmed their target and seen why reminders are useful.
Future<void> requestLaunchPermission(HydrioSettings settings) async {
  if (settings.onboardingComplete && settings.notificationsOn) {
    await NotificationService.instance.requestPermissions();
  }
}

class HydrioApp extends StatelessWidget {
  const HydrioApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Choose theme dynamically based on setting
    final themeSetting = context.select<HydrioProvider, String>((p) => p.settings.theme);
    final onboardingComplete = context.select<HydrioProvider, bool>((p) => p.settings.onboardingComplete);
    final hydrationLevel = onboardingComplete
        ? context.select<HydrioProvider, WeeklyHydrationLevel>((p) => p.weeklyHydrationLevel)
        : WeeklyHydrationLevel.mid;
    
    ThemeMode themeMode;
    switch (themeSetting.toLowerCase()) {
      case 'light':
        themeMode = ThemeMode.light;
        break;
      case 'dark':
        themeMode = ThemeMode.dark;
        break;
      default:
        themeMode = ThemeMode.system;
    }

    return MaterialApp(
      title: 'Hydrio',
      theme: AppTheme.build(Brightness.light, hydrationLevel),
      darkTheme: AppTheme.build(Brightness.dark, hydrationLevel),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 600),
      themeAnimationCurve: Curves.easeInOut,
      home: const SplashScreen(),
    );
  }
}

/// A gateway widget that dynamically displays either the WelcomeScreen or the
/// home dashboard depending on whether onboarding has been completed.
class HydrioGateway extends StatelessWidget {
  const HydrioGateway({super.key});

  @override
  Widget build(BuildContext context) {
    final onboardingComplete = context.select<HydrioProvider, bool>(
      (p) => p.settings.onboardingComplete,
    );

    if (onboardingComplete) {
      return const HomeScreen();
    } else {
      return const WelcomeScreen();
    }
  }
}
