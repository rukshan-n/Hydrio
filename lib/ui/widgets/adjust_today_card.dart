import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/target_calculator.dart';
import 'hydrio_ui.dart';

/// Today screen entry point for the exercise and hot-day adjustments. It also
/// summarises what is applied today.
class AdjustTodayCard extends StatelessWidget {
  final int exerciseMinutes;
  final bool hotDay;
  final TargetBreakdown breakdown;
  final String Function(int ml) formatVolume;
  final VoidCallback onTap;

  const AdjustTodayCard({
    super.key,
    required this.exerciseMinutes,
    required this.hotDay,
    required this.breakdown,
    required this.formatVolume,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    final applied = [
      if (exerciseMinutes > 0) '$exerciseMinutes min exercise',
      if (hotDay) 'Hot day',
    ];
    final String summary;
    String? extra;
    if (applied.isEmpty) {
      summary = "Exercised or hot day? Adjust today's goal";
    } else {
      summary = applied.join(' · ');
      extra = breakdown.isCapped && breakdown.extraMl == 0
          ? 'Already at the daily maximum'
          : '+${formatVolume(breakdown.extraMl)} today';
    }

    return Semantics(
      button: true,
      label: ['Adjust today', summary, ?extra].join('. '),
      onTap: onTap,
      excludeSemantics: true,
      child: SoftCard(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        onTap: onTap,
        child: Row(
          children: [
            const IconBadge(icon: Icons.wb_sunny_outlined, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Adjust today',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: TextStyle(fontSize: 13, color: palette.muted),
                  ),
                  if (extra != null)
                    Text(
                      extra,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF3F93F7),
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: palette.ink),
          ],
        ),
      ),
    );
  }
}
