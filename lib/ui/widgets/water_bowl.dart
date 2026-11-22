import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'hydrio_ui.dart';

class WaterBowl extends StatefulWidget {
  final double progress;
  final int totalConsumed;
  final int dailyTarget;
  final String Function(int) formatVolume;

  const WaterBowl({
    super.key,
    required this.progress,
    required this.totalConsumed,
    required this.dailyTarget,
    required this.formatVolume,
  });

  @override
  State<WaterBowl> createState() => _WaterBowlState();
}

class _WaterBowlState extends State<WaterBowl> with TickerProviderStateMixin {
  late AnimationController _waveController;
  late AnimationController _levelController;
  late Animation<double> _levelAnimation;
  double _prevProgress = 0.0;

  @override
  void initState() {
    super.initState();
    // Continuous wave animation
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      _waveController.repeat();
    }

    // Progress level transition animation
    _levelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _levelAnimation = Tween<double>(
      begin: 0.0,
      end: widget.progress.clamp(0.0, 1.0),
    ).animate(CurvedAnimation(
      parent: _levelController,
      curve: Curves.easeOutCubic,
    ));

    _levelController.forward();
  }

  @override
  void didUpdateWidget(covariant WaterBowl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _prevProgress = oldWidget.progress.clamp(0.0, 1.0);
      _levelAnimation = Tween<double>(
        begin: _prevProgress,
        end: widget.progress.clamp(0.0, 1.0),
      ).animate(CurvedAnimation(
        parent: _levelController,
        curve: Curves.easeOutCubic,
      ));
      _levelController.reset();
      _levelController.forward();
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    _levelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;
    final successColor = theme.colorScheme.secondary;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final (amount, unit) = splitVolume(widget.formatVolume(widget.totalConsumed));
    final targetLabel = splitVolume(widget.formatVolume(widget.dailyTarget)).$1;

    return Center(
      child: AnimatedBuilder(
        animation: Listenable.merge([_waveController, _levelAnimation]),
        builder: (context, child) {
          final level = disableAnimations ? widget.progress.clamp(0.0, 1.0) : _levelAnimation.value;
          final wavePhase = _waveController.value * 2 * math.pi;
          final displayPct = (widget.progress * 100).round();

          return Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 230,
                height: 230,
                child: CustomPaint(
                  painter: _WaterBowlPainter(
                    progress: level,
                    wavePhase: wavePhase,
                    primaryColor: const Color(0xFF3F93F7),
                    successColor: successColor,
                    trackColor: isDark ? const Color(0xFF2A3A4C) : const Color(0xFFC9D6E3),
                    innerColor: isDark ? const Color(0xFF16212E) : const Color(0xFFF4F8FC),
                    isCompleted: widget.progress >= 1.0,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.water_drop, size: 26, color: primaryColor),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$displayPct',
                          style: TextStyle(
                            fontSize: 60,
                            height: 1.05,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '%',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '$amount/$targetLabel $unit',
                      style: TextStyle(
                        fontSize: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WaterBowlPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final double wavePhase; // 0.0 to 2*pi
  final Color primaryColor;
  final Color successColor;
  final Color trackColor;
  final Color innerColor;
  final bool isCompleted;

  _WaterBowlPainter({
    required this.progress,
    required this.wavePhase,
    required this.primaryColor,
    required this.successColor,
    required this.trackColor,
    required this.innerColor,
    required this.isCompleted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 15.0;
    final ringRadius = size.width / 2 - stroke / 2;
    final innerRadius = size.width / 2 - stroke - 2;
    final accent = isCompleted ? successColor : primaryColor;

    // Track ring
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    // Progress arc
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringRadius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    // Inner disc
    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);
    canvas.save();
    canvas.clipPath(Path()..addOval(innerRect));
    canvas.drawCircle(center, innerRadius, Paint()..color = innerColor);

    // Water: gentle waves along the bottom, rising with progress
    final base = innerRect.bottom - innerRect.height * (0.14 + 0.5 * progress.clamp(0.0, 1.0));
    final amp = 4.0;
    for (final layer in [(0.45, math.pi, 0.0), (1.0, 0.0, 1.0)]) {
      final path = Path()..moveTo(innerRect.left, innerRect.bottom);
      for (double x = innerRect.left; x <= innerRect.right; x += 2) {
        final y = base +
            (layer.$3 * 6) +
            math.sin((x - innerRect.left) / innerRect.width * 2 * math.pi +
                    (layer.$3 == 0.0 ? wavePhase + layer.$2 : -wavePhase)) *
                amp;
        path.lineTo(x, y);
      }
      path
        ..lineTo(innerRect.right, innerRect.bottom)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              accent.withValues(alpha: 0.55 * layer.$1),
              const Color(0xFF1F7FC4).withValues(alpha: 0.95 * layer.$1),
            ],
          ).createShader(innerRect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WaterBowlPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.wavePhase != wavePhase ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.successColor != successColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.innerColor != innerColor ||
        oldDelegate.isCompleted != isCompleted;
  }
}
