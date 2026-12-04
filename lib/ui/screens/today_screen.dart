import '../../core/utils/progress_message.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../core/providers/hydrio_provider.dart';
import 'add_water_screen.dart';
import '../widgets/adjust_today_card.dart';
import '../widgets/adjust_today_sheet.dart';
import '../widgets/drink_log_list.dart';
import '../widgets/water_bowl.dart';
import '../widgets/hydrio_ui.dart';
import '../../core/theme/app_colors.dart';

class TodayScreen extends StatefulWidget {
  final VoidCallback onSettingsTap;

  const TodayScreen({super.key, required this.onSettingsTap});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with WidgetsBindingObserver {
  late String _lastDateKey;
  Timer? _rolloverTimer;

  @override
  void initState() {
    super.initState();
    _lastDateKey = _getCurrentDateKey();
    WidgetsBinding.instance.addObserver(this);
    
    // Check rollover every minute in case the app is left open
    _rolloverTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkRollover();
    });
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkRollover();
      context.read<HydrioProvider>().refreshReminders();
    }
  }

  String _getCurrentDateKey() {
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  void _checkRollover() {
    final currentKey = _getCurrentDateKey();
    if (currentKey != _lastDateKey) {
      setState(() {
        _lastDateKey = currentKey;
      });
      final provider = Provider.of<HydrioProvider>(context, listen: false);
      provider.loadTodayData().then((_) {
        provider.loadHistoryData();
      });
    }
  }

  Future<void> _openAdjustSheet() async {
    final provider = context.read<HydrioProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await showAdjustTodaySheet(context);
    if (result == null || !mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.isAdjusted
              ? "Today's goal is now ${provider.formatVolume(result.targetMl)}. "
                  'Sip at your own pace! 💧'
              : 'Back to your usual goal.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HydrioProvider>();
    final palette = AppPalette.of(context);

    final summary = provider.todaySummary;
    final totalConsumed = summary?.totalMl ?? 0;
    final dailyTarget = provider.todayTargetMl;
    final percentage = dailyTarget > 0 ? (totalConsumed / dailyTarget) : 0.0;
    final remaining = (dailyTarget - totalConsumed).clamp(0, dailyTarget);

    // The cache still holds yesterday's drinks until the day rolls over.
    final todayLogs = provider.todayLogs
        .where((log) => log.dayKey == provider.todayKey)
        .toList();

    // Motivational messaging logic matching the spec thresholds
    final String headline;
    final String? trailingText;
    headline = progressHeadline(totalConsumed, dailyTarget);
    trailingText =
        totalConsumed >= dailyTarget ? null : provider.formatVolume(remaining);

    // Prep quick-add presets
    final cupSize = provider.settings.cupSizeMl;
    final List<int> presets = [100, 200, 250, 500];
    if (!presets.contains(cupSize)) {
      presets.add(cupSize);
    }
    presets.sort();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BubblesPainter(const [
                    (0.08, 0.02, 9),
                    (0.2, 0.06, 7),
                    (0.5, 0.02, 5),
                    (0.78, 0.04, 6),
                    (0.93, 0.1, 4),
                    (0.1, 0.17, 6),
                    (0.9, 0.25, 12),
                    (0.4, 0.14, 3),
                  ]),
                ),
              ),
            ),
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            // With extendBody, this inset is the height of the tab bar.
            MediaQuery.paddingOf(context).bottom + 16,
          ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Stay hydrated, stay healthy',
                              style: TextStyle(fontSize: 14, color: palette.muted),
                            ),
                          ],
                        ),
                      ),
                      _BellButton(
                        showDot: !provider.settings.notificationsOn,
                        onTap: widget.onSettingsTap,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: WaterBowl(
                      progress: percentage,
                      totalConsumed: totalConsumed,
                      dailyTarget: dailyTarget,
                      formatVolume: provider.formatVolume,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SoftCard(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AddWaterScreen()),
                    ),
                    child: Row(
                      children: [
                        const BeakerIcon(fill: 0.7, size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                headline,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: palette.ink,
                                ),
                              ),
                              if (trailingText != null)
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: trailingText,
                                        style: const TextStyle(
                                          color: Color(0xFF3F93F7),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const TextSpan(text: ' to go'),
                                    ],
                                  ),
                                  style: TextStyle(fontSize: 13, color: palette.muted),
                                ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: palette.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  AdjustTodayCard(
                    exerciseMinutes: provider.todayExerciseMinutes,
                    hotDay: provider.todayHotDay,
                    breakdown: provider.todayBreakdown,
                    formatVolume: provider.formatVolume,
                    onTap: _openAdjustSheet,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Quick add',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < presets.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAddTile(
                            amount: presets[i],
                            displayLabel: provider.formatVolume(presets[i]),
                            onTap: () {
                              provider.logDrink(presets[i]);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Logged ${provider.formatVolume(presets[i])} of water! 💧'),
                                  duration: const Duration(seconds: 1),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  GradientButton(
                    label: '+ ADD WATER',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AddWaterScreen()),
                      );
                    },
                  ),
                  if (todayLogs.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      "Today's drinks",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DrinkLogList(logs: todayLogs),
                  ],
                  const SizedBox(height: 18),
                  const _TipBanner(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  final bool showDot;
  final VoidCallback onTap;
  const _BellButton({required this.showDot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: dark ? palette.panel : Colors.white,
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: palette.primary.withValues(alpha: 0.25),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(Icons.notifications, color: palette.primary, size: 26),
            ),
          ),
        ),
        if (showDot)
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: const Color(0xFFFF2D78),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _TipBanner extends StatelessWidget {
  const _TipBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 128,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCFE6F8), Color(0xFF7DBCEB), Color(0xFF3F93D9)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 20,
            top: 18,
            child: Icon(Icons.water_drop, size: 56, color: Colors.white70),
          ),
          const Positioned(
            right: 76,
            top: 38,
            child: Icon(Icons.water_drop_outlined, size: 26, color: Colors.white70),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: WaveStrip(color: Color(0xFF2F7FD8), height: 46),
          ),
          Positioned(
            left: 18,
            top: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Small sips.\nBig difference.',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2B3A4A),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Every drop counts.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF3A4B5C)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAddTile extends StatelessWidget {
  final int amount;
  final String displayLabel;
  final VoidCallback onTap;

  const _QuickAddTile({
    required this.amount,
    required this.displayLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (number, unit) = splitVolume(displayLabel);
    return SoftCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 10),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BeakerIcon(fill: (amount / 500).clamp(0.15, 1.0), size: 52),
          const SizedBox(height: 6),
          Text(
            number,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          Text(
            unit,
            style: TextStyle(fontSize: 12, color: palette.muted),
          ),
        ],
      ),
    );
  }
}
