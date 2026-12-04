import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/models/drink_log_model.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/drink_log_list.dart';
import '../widgets/hydrio_ui.dart';

/// Every logged drink, newest day first, so that past days can be corrected.
class DrinkLogScreen extends StatelessWidget {
  const DrinkLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HydrioProvider>();
    final palette = AppPalette.of(context);

    final byDay = <String, List<DrinkLog>>{};
    for (final log in provider.allHistoryLogs) {
      byDay.putIfAbsent(log.dayKey, () => []).add(log);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    final summaries = {
      for (final summary in provider.historySummaries) summary.dayKey: summary,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: HydrioBackground(
        child: SafeArea(
          child: Column(
            children: [
              const HydrioHeader(title: 'Drink log'),
              Expanded(
                child: days.isEmpty
                    ? Center(
                        child: Text(
                          'No drinks logged yet.',
                          style: TextStyle(fontSize: 16, color: palette.muted),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: days.length,
                        itemBuilder: (context, index) {
                          final day = days[index];
                          final logs = byDay[day]!;
                          final total = logs.fold<int>(
                              0, (sum, log) => sum + log.amountMl);
                          final target = summaries[day]?.targetMl;
                          final date = day == provider.todayKey
                              ? 'Today'
                              : DateFormat('EEE, d MMM yyyy')
                                  .format(DateTime.parse(day));
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                                child: Text(
                                  target == null
                                      ? '$date · ${provider.formatVolume(total)}'
                                      : '$date · ${provider.formatVolume(total)}'
                                          ' of ${provider.formatVolume(target)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.muted,
                                  ),
                                ),
                              ),
                              DrinkLogList(logs: logs),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
