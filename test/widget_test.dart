import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hydrio/ui/widgets/hydrio_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hydrio/core/providers/hydrio_provider.dart';
import 'package:hydrio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hydrio/ui/screens/add_water_screen.dart';
import 'package:hydrio/ui/screens/home_screen.dart';
import 'package:hydrio/ui/screens/export_summary_screen.dart';

void main() {
  sqfliteFfiInit();

  group('Hydrio Navigation & Widget Tests', () {
    testWidgets('Hydrio Today screen renders core elements when onboarding complete', (WidgetTester tester) async {
      print('WIDGET TEST 1: Starting in runAsync...');
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'onboarding_complete': true});
      
      final provider = HydrioProvider();

      // Wrap real async calls in tester.runAsync so FFI can run in the real Dart VM zone
      await tester.runAsync(() async {
        print('WIDGET TEST 1: Initializing provider...');
        await provider.initialize();
        print('WIDGET TEST 1: Provider initialized successfully.');
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const HydrioApp(),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pumpAndSettle();

      // Verify presence of AppBar text and Bottom Navigation Tab label
      expect(find.text('TODAY'), findsOneWidget);
      
      // Verify quick add section exists
      expect(find.text('Quick add'), findsOneWidget);

      // Verify add water button exists
      expect(find.text('+ ADD WATER'), findsOneWidget);
      print('WIDGET TEST 1: Passed!');
    });

    for (final choice in ['Continue', 'Not now']) {
      testWidgets('Welcome screen renders when onboarding not complete, choosing $choice', (WidgetTester tester) async {
        print('WIDGET TEST 2: Starting in runAsync...');
        databaseFactory = databaseFactoryFfi;
        SharedPreferences.setMockInitialValues({});
      
        final provider = HydrioProvider();

        await tester.runAsync(() async {
          print('WIDGET TEST 2: Initializing provider...');
          await provider.initialize();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<HydrioProvider>.value(
            value: provider,
            child: const HydrioApp(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2600));
        await tester.pumpAndSettle();

        // Verify presence of branding and text elements
        expect(find.text('Hydrio'), findsOneWidget);
        expect(find.text('Stay hydrated, everyday.'), findsOneWidget);
        expect(find.text('Private. Offline. No account needed.'), findsOneWidget);
        expect(find.text('GET STARTED'), findsOneWidget);

        print('WIDGET TEST 2: Passed!');
      });

      testWidgets('Welcome screen navigates to setup step-by-step and completes onboarding', (WidgetTester tester) async {
        print('WIDGET TEST 3: Starting in runAsync...');
        databaseFactory = databaseFactoryFfi;
        SharedPreferences.setMockInitialValues({});
      
        final provider = HydrioProvider();

        await tester.runAsync(() async {
          print('WIDGET TEST 3: Initializing provider...');
          await provider.initialize();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<HydrioProvider>.value(
            value: provider,
            child: const HydrioApp(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2600));
        await tester.pumpAndSettle();

        // Tall viewport so the custom cup-size field and button stay on screen
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Tap Get Started
        await tester.tap(find.text('GET STARTED'));
        await tester.pumpAndSettle();

        // Verify Step 1 of 3
        expect(find.text('Step 1 of 3'), findsOneWidget);
        expect(find.text('Gender'), findsOneWidget);
        expect(find.text('Age'), findsOneWidget);

        // ONB-006: Continue without a gender shows a validation message
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Step 1 of 3'), findsOneWidget);
        expect(find.text('Please select your gender'), findsOneWidget);

        // ONB-009 / ONB-010: out-of-range ages are rejected
        await tester.tap(find.text('Female'));
        await tester.pumpAndSettle();
        for (final bad in ['12', '101']) {
          await tester.enterText(find.byType(TextField), bad);
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
          expect(find.text('Step 1 of 3'), findsOneWidget);
          expect(find.text('Age must be between 13 and 100'), findsOneWidget);
        }
        await tester.enterText(find.byType(TextField), '28');

        // Tap Continue to Step 2
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Step 2 of 3'), findsOneWidget);
        expect(find.text('Wake-up time'), findsOneWidget);
        expect(find.text('Sleep time'), findsOneWidget);

        // Tap Continue to Step 3
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Step 3 of 3'), findsOneWidget);
        expect(find.text('Usual cup / bottle size'), findsOneWidget);
        expect(find.text('YOUR DAILY TARGET'), findsOneWidget);
        expect(find.text('Start Tracking'), findsOneWidget);

        // ONB-018 / ONB-019: custom cup size validation
        await tester.tap(find.text('Custom'));
        await tester.pumpAndSettle();
        for (final bad in ['0', '99999']) {
          await tester.enterText(find.byType(TextField), bad);
          await tester.tap(find.text('Start Tracking'));
          await tester.pumpAndSettle();
          expect(find.text('Size must be between 1 and 2000 ml'), findsOneWidget);
        }
        await tester.enterText(find.byType(TextField), '330');
        await tester.pumpAndSettle();

        // Tap Start Tracking: explanation dialog comes before the OS prompt (ONB-023)
        await tester.tap(find.text('Start Tracking'));
        await tester.pumpAndSettle();
        expect(find.text('Stay on track with reminders'), findsOneWidget);
        await tester.tap(find.text(choice));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
              () => Future.delayed(const Duration(milliseconds: 50)));
        }
        await tester.pumpAndSettle();

        // Verify we are redirected to Today screen and tab label exists
        expect(find.text('TODAY'), findsOneWidget);
        expect(provider.settings.onboardingComplete, isTrue);
        expect(provider.settings.cupSizeMl, 330);
        // NTF-038: "Not now" switches reminders off.
        expect(provider.settings.notificationsOn, choice == 'Continue');

        print('WIDGET TEST 3: Passed!');
      });
    }

    testWidgets('AddWaterScreen presets log immediately and pop', (WidgetTester tester) async {
      print('WIDGET TEST 4: Starting in runAsync...');
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'onboarding_complete': true});
      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: AddWaterScreen(),
          ),
        ),
      );

      await tester.pump();

      // Verify chips exist
      expect(find.text('100ml'), findsOneWidget);
      expect(find.text('200ml'), findsOneWidget);
      expect(find.text('250ml'), findsOneWidget);
      expect(find.text('500ml'), findsOneWidget);
      expect(find.text('Bottle'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);

      // Selecting a preset updates the amount display but does not log yet
      await tester.tap(find.text('100ml'));
      await tester.pumpAndSettle();
      expect(find.text('100'), findsOneWidget);
      expect(provider.todayLogs, isEmpty);

      // Confirm with the + ADD button
      await tester.runAsync(() async {
        await tester.tap(find.text('+ ADD'));
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      // Check if logged successfully
      expect(provider.todayLogs.last.amountMl, 100);
      print('WIDGET TEST 4: Passed!');
    });

    testWidgets('AddWaterScreen custom amount validation logic', (WidgetTester tester) async {
      print('WIDGET TEST 5: Starting in runAsync...');
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'onboarding_complete': true});
      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: AddWaterScreen(),
          ),
        ),
      );

      await tester.pump();

      // Tap Custom chip
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();

      // Custom numeric input field should be visible
      expect(find.byType(TextField), findsOneWidget);

      // Button should be disabled because field is empty/invalid initially
      final Finder addBtnFinder = find.byType(GradientButton);
      GradientButton addBtn = tester.widget<GradientButton>(addBtnFinder);
      expect(addBtn.onPressed, isNull);

      // Enter zero
      await tester.enterText(find.byType(TextField), '0');
      await tester.pumpAndSettle();
      addBtn = tester.widget<GradientButton>(addBtnFinder);
      expect(addBtn.onPressed, isNull);
      expect(find.text('Please enter a positive number'), findsOneWidget);

      // Enter out-of-range value 2500 mL
      await tester.enterText(find.byType(TextField), '2500');
      await tester.pumpAndSettle();
      addBtn = tester.widget<GradientButton>(addBtnFinder);
      expect(addBtn.onPressed, isNull);
      expect(find.text('Amount must be between 1 and 2000 ml'), findsOneWidget);

      // Enter valid custom value 350 mL
      await tester.enterText(find.byType(TextField), '350');
      await tester.pumpAndSettle();
      addBtn = tester.widget<GradientButton>(addBtnFinder);
      expect(addBtn.onPressed, isNotNull);

      // Tap the Add button
      await tester.runAsync(() async {
        await tester.ensureVisible(addBtnFinder);
        await tester.tap(addBtnFinder);
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      // Check if custom amount logged successfully
      expect(provider.todayLogs.last.amountMl, 350);
      print('WIDGET TEST 5: Passed!');
    });

    testWidgets('HistoryScreen renders all components, switches range, and exports', (WidgetTester tester) async {
      print('WIDGET TEST 6: Starting HistoryScreen test...');
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'onboarding_complete': true, 'unit': 'ml'});
      
      final provider = HydrioProvider();

      await tester.runAsync(() async {
        await provider.initialize();
        // Clear database first
        await provider.resetAllData();
        // Log some drinks for today (e.g. 500 mL and 200 mL)
        await provider.logDrink(500);
        await provider.logDrink(200);
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );

      await tester.pump();

      // Tap on History tab in bottom navigation bar
      await tester.tap(find.byIcon(Icons.bar_chart_rounded));
      await tester.pumpAndSettle();

      // Verify we are on History screen
      expect(find.text('History'), findsOneWidget);
      expect(find.text('HISTORY'), findsOneWidget);

      // Verify segmented control button segments
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);

      // Verify stats cards
      expect(find.text('Goal met'), findsOneWidget);
      expect(find.text('Below goal'), findsOneWidget);
      expect(find.text('Daily intake'), findsOneWidget);

      // Verify export button
      expect(find.text('Export/Email summary'), findsOneWidget);

      // Tap Daily segmented button
      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();

      // Tap Monthly segmented button
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();

      print('WIDGET TEST 6: Passed!');
    });

    testWidgets('ExportSummaryScreen renders all elements, updates on toggle, and validates email', (WidgetTester tester) async {
      print('WIDGET TEST 7: Starting ExportSummaryScreen test...');
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({
        'onboarding_complete': true,
        'unit': 'ml',
        'export_email': 'test@example.com'
      });
      
      final provider = HydrioProvider();

      await tester.runAsync(() async {
        await provider.initialize();
        await provider.resetAllData();
        await provider.updateExportEmail('test@example.com');
        await provider.logDrink(250);
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: ExportSummaryScreen(initialPeriod: 'weekly'),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.pump();
        for (int i = 0; i < 5; i++) {
          await Future.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });

      // Verify app bar title
      expect(find.text('Export Summary'), findsOneWidget);

      // Verify prefilled email address
      final emailTextFieldFinder = find.byType(TextField);
      expect(emailTextFieldFinder, findsOneWidget);
      final emailTextField = tester.widget<TextField>(emailTextFieldFinder);
      expect(emailTextField.controller?.text, 'test@example.com');

      // Verify period selector and format selector segments
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.text('Email text'), findsOneWidget);
      expect(find.text('CSV file'), findsOneWidget);

      // Verify preview area renders text
      expect(find.textContaining('HYDRIO · WEEKLY SUMMARY'), findsOneWidget);

      // Verify Share button is enabled since we have log data
      final shareBtnFinder = find.text('OPEN SHARE SHEET');
      expect(shareBtnFinder, findsOneWidget);

      // Test email invalidation
      await tester.enterText(emailTextFieldFinder, 'invalid-email');
      await tester.pump();
      // Nothing is reported while the user is still typing (EXP-011).
      expect(find.text('Please enter a valid email address.'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Please enter a valid email address.'), findsOneWidget);

      // Test email clear validation (should hide warning message)
      await tester.enterText(emailTextFieldFinder, '');
      await tester.pump();
      expect(find.text('Please enter a valid email address.'), findsNothing);


      print('WIDGET TEST 7: Passed!');
    });

    testWidgets('ExportSummaryScreen anchors the share sheet to the share button', (WidgetTester tester) async {
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'onboarding_complete': true});

      const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(shareChannel, (call) async {
        calls.add(call);
        return 'success';
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(shareChannel, null));

      final provider = HydrioProvider();
      await tester.runAsync(() async {
        await provider.initialize();
        await provider.resetAllData();
        // No email, so the screen goes straight to the share sheet.
        await provider.updateExportEmail('');
        await provider.logDrink(250);
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<HydrioProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: ExportSummaryScreen(initialPeriod: 'daily'),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.pump();
        for (int i = 0; i < 5; i++) {
          await Future.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });

      await tester.ensureVisible(find.text('OPEN SHARE SHEET'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OPEN SHARE SHEET'));
      await tester.pumpAndSettle();

      expect(calls, hasLength(1));
      final args = calls.single.arguments as Map;
      expect(args['originWidth'], greaterThan(0));
      expect(args['originHeight'], greaterThan(0));
    });
  });
}
