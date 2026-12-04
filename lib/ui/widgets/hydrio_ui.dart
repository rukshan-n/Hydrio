import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Shared building blocks for the Hydrio "soft aqua" look: gradient
/// backgrounds, glass cards, pill buttons, beakers and wave decorations.

/// Full-screen soft blue gradient used behind every screen.
class HydrioBackground extends StatelessWidget {
  final Widget child;
  const HydrioBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = dark
        ? Color.lerp(p.primaryTint, p.surface, 0.35)!
        : Color.lerp(p.primaryTint, p.surface, 0.15)!;
    final bottom = Color.lerp(p.surface, p.primary, dark ? 0.0 : 0.05)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ),
      ),
      child: child,
    );
  }
}

/// Rounded white (or dark-panel) surface with a soft shadow.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final Border? border;
  final VoidCallback? onTap;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.color,
    this.gradient,
    this.border,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = color ?? (dark ? p.panel : Colors.white.withValues(alpha: 0.92));
    return Container(
      decoration: BoxDecoration(
        color: gradient == null ? fill : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: [
          BoxShadow(
            color: p.primary.withValues(alpha: dark ? 0.0 : 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Full-width gradient pill button with optional leading drop icon.
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool showDrop;

  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.showDrop = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(29),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4FA3FF), Color(0xFF4F8BF7)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4F8BF7).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(29),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null)
                  Icon(icon, color: Colors.white, size: 20)
                else if (showDrop)
                  const Icon(Icons.water_drop, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                // Shrinks rather than overflowing at large text sizes.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen header: circular back button + title (used on pushed screens).
class HydrioHeader extends StatelessWidget {
  final String title;
  final bool showBack;
  final Widget? trailing;

  const HydrioHeader({
    super.key,
    required this.title,
    this.showBack = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          if (showBack) ...[
            Material(
              color: Theme.of(context).brightness == Brightness.dark
                  ? p.panel
                  : Colors.white.withValues(alpha: 0.9),
              shape: const CircleBorder(),
              elevation: 1,
              shadowColor: p.primary.withValues(alpha: 0.2),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).maybePop(),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(Icons.chevron_left, color: p.ink, size: 28),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Pill-shaped selectable chip (period / format selectors).
class PillChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  const PillChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? const Color(0xFF3F93F7)
            : (dark ? p.panel : Colors.white.withValues(alpha: 0.95)),
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: selected ? Colors.white : p.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded-square icon badge with a tinted background.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;
  final Color? background;
  final bool circle;

  const IconBadge({
    super.key,
    required this.icon,
    this.size = 40,
    this.color,
    this.background,
    this.circle = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final fg = color ?? const Color(0xFF3F93F7);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? fg.withValues(alpha: 0.14),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.28),
      ),
      child: Icon(icon, size: size * 0.5, color: fg == Colors.transparent ? p.primary : fg),
    );
  }
}

/// Glass beaker whose fill level is configurable (0..1).
class BeakerIcon extends StatelessWidget {
  final double fill;
  final double size;
  const BeakerIcon({super.key, required this.fill, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 0.62,
      height: size,
      child: CustomPaint(painter: _BeakerPainter(fill.clamp(0.0, 1.0))),
    );
  }
}

class _BeakerPainter extends CustomPainter {
  final double fill;
  _BeakerPainter(this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, h * 0.04, w, h * 0.92),
      bottomLeft: Radius.circular(w * 0.18),
      bottomRight: Radius.circular(w * 0.18),
      topLeft: const Radius.circular(2),
      topRight: const Radius.circular(2),
    );
    canvas.drawRRect(
      body,
      Paint()..color = const Color(0xFFEAF3FA).withValues(alpha: 0.7),
    );
    if (fill > 0) {
      canvas.save();
      canvas.clipRRect(body);
      final top = h * 0.96 - (h * 0.84 * fill);
      canvas.drawRect(
        Rect.fromLTWH(0, top, w, h),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA9D4F5), Color(0xFF6DB3EC)],
          ).createShader(Rect.fromLTWH(0, top, w, h)),
      );
      canvas.restore();
    }
    final line = Paint()
      ..color = const Color(0xFF9FB6C8).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(body, line);
    // Measurement ticks
    for (var i = 1; i <= 4; i++) {
      final y = h * 0.2 + i * h * 0.14;
      canvas.drawLine(Offset(w * 0.1, y), Offset(w * (i.isEven ? 0.4 : 0.3), y), line..strokeWidth = 1);
    }
  }

  @override
  bool shouldRepaint(covariant _BeakerPainter old) => old.fill != fill;
}

/// Bottle glyph used for the "Bottle" preset.
class BottleIcon extends StatelessWidget {
  final double size;
  const BottleIcon({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 0.4,
      height: size,
      child: CustomPaint(painter: _BottlePainter()),
    );
  }
}

class _BottlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.3, 0, w * 0.4, h * 0.1), const Radius.circular(2)),
      Paint()..color = const Color(0xFF2F7FD8),
    );
    final body = Path()
      ..moveTo(w * 0.32, h * 0.1)
      ..lineTo(w * 0.68, h * 0.1)
      ..lineTo(w * 0.7, h * 0.24)
      ..quadraticBezierTo(w, h * 0.3, w, h * 0.42)
      ..lineTo(w, h * 0.94)
      ..quadraticBezierTo(w, h, w * 0.85, h)
      ..lineTo(w * 0.15, h)
      ..quadraticBezierTo(0, h, 0, h * 0.94)
      ..lineTo(0, h * 0.42)
      ..quadraticBezierTo(0, h * 0.3, w * 0.3, h * 0.24)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCFE8FA), Color(0xFF7DBAEF)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFF9FB6C8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Soft translucent bubbles scattered over a region (decorative).
class BubblesPainter extends CustomPainter {
  final List<(double, double, double)> bubbles; // x%, y%, radius
  final Color color;
  BubblesPainter(this.bubbles, {this.color = const Color(0xFF6DB3EC)});

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bubbles) {
      final c = Offset(b.$1 * size.width, b.$2 * size.height);
      canvas.drawCircle(c, b.$3, Paint()..color = color.withValues(alpha: 0.14));
      canvas.drawCircle(
        c,
        b.$3,
        Paint()
          ..color = color.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        c.translate(-b.$3 * 0.3, -b.$3 * 0.3),
        b.$3 * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BubblesPainter old) => false;
}

/// Layered wave strip (used on welcome screen footer and stat cards).
class WaveStrip extends StatelessWidget {
  final Color color;
  final double height;
  const WaveStrip({super.key, required this.color, this.height = 40});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _WavePainter(color)),
    );
  }
}

class _WavePainter extends CustomPainter {
  final Color color;
  _WavePainter(this.color);

  Path _wave(Size s, double amp, double phase, double base) {
    final path = Path()..moveTo(0, s.height);
    for (double x = 0; x <= s.width; x += 2) {
      final y = s.height * base + math.sin(x / s.width * 2 * math.pi + phase) * amp;
      path.lineTo(x, y);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _wave(size, size.height * 0.16, 1.2, 0.45),
      Paint()..color = color.withValues(alpha: 0.35),
    );
    canvas.drawPath(
      _wave(size, size.height * 0.18, 3.4, 0.6),
      Paint()..color = color.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.color != color;
}

/// Floating pill-shaped bottom navigation bar.
class HydrioNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const HydrioNavBar({super.key, required this.currentIndex, required this.onTap});

  static const _items = [
    (Icons.water_drop, 'TODAY'),
    (Icons.bar_chart_rounded, 'HISTORY'),
    (Icons.settings, 'SETTINGS'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 76,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: dark ? p.panel : Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(38),
            boxShadow: [
              BoxShadow(
                color: p.primary.withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: List.generate(_items.length, (i) {
              final selected = i == currentIndex;
              final item = _items[i];
              return Expanded(
                flex: selected ? 5 : 4,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFF3F93F7) : Colors.transparent,
                      borderRadius: BorderRadius.circular(33),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          item.$1,
                          size: 24,
                          color: selected ? Colors.white : p.muted.withValues(alpha: 0.8),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: selected ? Colors.white : p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Splits a formatted volume ("250 ml", "1.5 L") into number and unit.
(String, String) splitVolume(String formatted) {
  final i = formatted.indexOf(' ');
  if (i < 0) return (formatted, '');
  return (formatted.substring(0, i), formatted.substring(i + 1));
}
