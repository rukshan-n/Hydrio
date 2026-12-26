import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/models/history_data_model.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/hydrio_ui.dart';
import 'drink_log_screen.dart';
import 'export_summary_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _selectedPeriod = 'weekly';
  int? _touchedIndex;

  String _formatAverage(double ml, HydrioProvider provider) {
    final unit = provider.settings.unit;
    // In litres, small averages stay in litres too (AVG-015).
    if (unit == 'l') return provider.formatVolume(ml.round());
    if (unit == 'oz') {
      final oz = ml * 0.033814;
      return '${oz.toStringAsFixed(1)} oz';
    } else {
      if (ml >= 1000.0) {
        final l = ml / 1000.0;
        return '${l.toStringAsFixed(1)} L';
      } else {
        return '${ml.toStringAsFixed(0)} mL';
      }
    }
  }

  double _niceInterval(double maxY) {
    for (final step in [100.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0]) {
      if (maxY / step <= 5) return step;
    }
    return 5000.0;
  }

  String _axisLabel(double ml, String unit) {
    if (unit == 'oz') return (ml * 0.033814).round().toString();
    if (unit == 'l') {
      final l = ml / 1000;
      return l == l.roundToDouble() ? l.toStringAsFixed(0) : l.toStringAsFixed(1);
    }
    return ml.round().toString().replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  }

  /// Whether the monthly chart labels [day] of a month with [lastDay] days:
  /// the 1st, every 5th, and the last day only if it has room after those.
  static bool _showsMonthDay(int day, int lastDay) =>
      day == 1 || day % 5 == 0 || (day == lastDay && lastDay % 5 >= 3);

  /// Chart labels follow the system text size up to this factor; beyond it
  /// the days of the month no longer fit side by side.
  static const _maxChartTextScale = 1.6;

  bool _isToday(DateTime? d) {
    if (d == null) return false;
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HydrioProvider>();
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final unit = provider.settings.unit;
    final historyData = provider.getHistoryData(_selectedPeriod);

    double maxVal = historyData.chartBars
        .fold<double>(0.0, (m, bar) => bar.value > m ? bar.value : m);
    double maxY =
        (maxVal > historyData.targetVolume ? maxVal : historyData.targetVolume) * 1.15;
    if (maxY == 0.0) maxY = 2000.0;
    final interval = _niceInterval(maxY);
    maxY = (maxY / interval).ceil() * interval;

    final bool isEmpty = historyData.chartBars.every((bar) => bar.value == 0.0);
    final (avgNumber, avgUnit) = splitVolume(_formatAverage(historyData.averageIntake, provider));

    final chartTextScale = (MediaQuery.textScalerOf(context).scale(10) / 10)
        .clamp(1.0, _maxChartTextScale);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            // With extendBody, this inset is the height of the tab bar.
            MediaQuery.paddingOf(context).bottom + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Text(
                  'History',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Period selector
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: dark ? palette.panel : Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    for (final period in const ['daily', 'weekly', 'monthly'])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() {
                            _selectedPeriod = period;
                            _touchedIndex = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _selectedPeriod == period
                                  ? const Color(0xFF3F93F7)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: Text(
                              '${period[0].toUpperCase()}${period.substring(1)}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: _selectedPeriod == period
                                    ? Colors.white
                                    : palette.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Target chip
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: dark ? palette.panel : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.water_drop, size: 16, color: Color(0xFF3F93F7)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Target: ${provider.formatVolume(historyData.targetVolume.toInt())}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.ink.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Chart
              SizedBox(
                height: 250 * chartTextScale,
                child: isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.water_drop_outlined,
                              size: 48,
                              color: palette.muted.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No intake logged yet.\nStart tracking today! 💧',
                              style: TextStyle(
                                fontSize: 16,
                                color: palette.muted,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : MediaQuery.withClampedTextScaling(
                        maxScaleFactor: _maxChartTextScale,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              // The top axis value is centred on the chart's
                              // edge, so leave room for its upper half.
                              padding: EdgeInsets.only(
                                left: 6,
                                bottom: 4 + 8 * chartTextScale,
                              ),
                              child: Text(
                                provider.unitSuffix,
                                style: TextStyle(fontSize: 11, color: palette.muted),
                              ),
                            ),
                            Expanded(
                              child: _buildChart(historyData, palette, maxY,
                                  interval, unit, chartTextScale),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 22),

              // Stat cards
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.check,
                        iconColor: const Color(0xFF2DBE60),
                        value: historyData.successCount.toString(),
                        valueColor: const Color(0xFF2DBE60),
                        caption: 'Days',
                        label: 'Goal met',
                        tint: const Color(0xFFF2FBF5),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.contrast,
                        iconColor: const Color(0xFF5B4FE0),
                        value: historyData.missedCount.toString(),
                        valueColor: const Color(0xFF5B4FE0),
                        caption: 'Days',
                        label: 'Below goal',
                        tint: const Color(0xFFF6F4FE),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.local_drink,
                        iconColor: const Color(0xFF3F93F7),
                        value: avgNumber,
                        unit: avgUnit,
                        valueColor: const Color(0xFF3F93F7),
                        caption: 'Average',
                        label: 'Daily intake',
                        tint: const Color(0xFFF0F9FE),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              _ActionRow(
                icon: Icons.edit_note,
                label: 'View and edit drinks',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DrinkLogScreen()),
                ),
              ),
              const SizedBox(height: 12),

              // Export row
              _ActionRow(
                icon: Icons.north_east,
                label: 'Export/Email summary',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ExportSummaryScreen(
                      initialPeriod: _selectedPeriod,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChart(
    HistoryPeriodData data,
    AppPalette palette,
    double maxY,
    double interval,
    String unit,
    double textScale,
  ) {
    const touchedColor = Color(0xFF2B5F6B);
    const todayColor = Color(0xFF9FD2EA);
    const barColor = Color(0xFF3F93F7);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        minY: 0,
        barTouchData: BarTouchData(
          touchCallback: (event, response) {
            if (!event.isInterestedForInteractions) return;
            final idx = response?.spot?.touchedBarGroupIndex;
            if (idx != _touchedIndex) setState(() => _touchedIndex = idx);
          },
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => palette.surface.withValues(alpha: 0.95),
            tooltipRoundedRadius: 8,
            tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final bar = data.chartBars[groupIndex];
              return BarTooltipItem(
                bar.tooltipText,
                TextStyle(
                  color: palette.ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26 * textScale,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= data.chartBars.length) {
                  return const SizedBox.shrink();
                }
                final label = data.chartBars[index].label;
                if (_selectedPeriod == 'monthly') {
                  final day = int.tryParse(label) ?? 0;
                  if (!_showsMonthDay(day, data.chartBars.length)) {
                    return const SizedBox.shrink();
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40 * textScale,
              interval: interval,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  _axisLabel(value, unit),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
              ),
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: palette.divider.withValues(alpha: 0.8),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: data.chartBars.asMap().entries.map((entry) {
          final idx = entry.key;
          final bar = entry.value;
          final color = idx == _touchedIndex
              ? touchedColor
              : (_isToday(bar.date) ? todayColor : barColor);
          return BarChartGroupData(
            x: idx,
            barRods: [
              BarChartRodData(
                toY: bar.value,
                color: color,
                width: _selectedPeriod == 'monthly'
                    ? 5
                    : (_selectedPeriod == 'weekly' ? 28 : 14),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(
            icon: icon,
            size: 34,
            circle: false,
            color: Colors.white,
            background: const Color(0xFF3F93F7),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
          ),
          Icon(Icons.chevron_right, color: palette.muted),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String? unit;
  final Color valueColor;
  final String caption;
  final String label;
  final Color tint;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.valueColor,
    required this.caption,
    required this.label,
    required this.tint,
    this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: dark ? palette.panel : tint,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: dark ? 0 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: WaveStrip(color: iconColor, height: 44),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 50),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: iconColor, shape: BoxShape.circle),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: valueColor,
                          ),
                        ),
                      ),
                    ),
                    if (unit != null && unit!.isNotEmpty)
                      Text(
                        ' $unit',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: valueColor,
                        ),
                      ),
                  ],
                ),
                Text(caption, style: TextStyle(fontSize: 14, color: palette.muted)),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
