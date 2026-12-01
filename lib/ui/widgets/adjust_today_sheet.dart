import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/target_calculator.dart';
import 'hydrio_ui.dart';

/// What was saved from the adjustment sheet.
typedef AdjustmentResult = ({bool isAdjusted, int targetMl});

/// Opens the sheet for adjusting today's goal. Completes with null when it is
/// closed without saving.
Future<AdjustmentResult?> showAdjustTodaySheet(BuildContext context) {
  return showModalBottomSheet<AdjustmentResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AdjustTodaySheet(),
  );
}

class AdjustTodaySheet extends StatefulWidget {
  const AdjustTodaySheet({super.key});

  @override
  State<AdjustTodaySheet> createState() => _AdjustTodaySheetState();
}

class _AdjustTodaySheetState extends State<AdjustTodaySheet> {
  static const List<int> _minuteChoices = [0, 15, 30, 45, 60];

  final TextEditingController _customController = TextEditingController();

  /// The day being adjusted, captured so a save cannot land on a later day.
  late String _dayKey;
  late int _chipMinutes;
  late bool _isCustom;
  late bool _hotDay;
  bool _saving = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _loadDraft(context.read<HydrioProvider>());
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _loadDraft(HydrioProvider provider) {
    final minutes = provider.todayExerciseMinutes;
    _dayKey = provider.todayKey;
    _isCustom = !_minuteChoices.contains(minutes);
    _chipMinutes = _isCustom ? 0 : minutes;
    _customController.text = _isCustom ? '$minutes' : '';
    _hotDay = provider.todayHotDay;
  }

  /// The chosen exercise minutes, or null while the custom entry is invalid.
  int? get _draftMinutes {
    if (!_isCustom) return _chipMinutes;
    final text = _customController.text.trim();
    if (!RegExp(r'^\d+$').hasMatch(text)) return null;
    final minutes = int.tryParse(text);
    if (minutes == null || minutes > maxExerciseMinutes) return null;
    return minutes;
  }

  Future<void> _save() async {
    final minutes = _draftMinutes;
    if (minutes == null || _saving) return;
    final provider = context.read<HydrioProvider>();
    final hotDay = _hotDay;
    setState(() {
      _saving = true;
      _notice = null;
    });

    try {
      final saved = await provider.saveTodayAdjustment(
        dayKey: _dayKey,
        exerciseMinutes: minutes,
        hotDay: hotDay,
      );
      if (!mounted) return;

      if (saved) {
        // The sheet may already be closing, and must not pop the screen below.
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop<AdjustmentResult>((
            isAdjusted: minutes > 0 || hotDay,
            targetMl: provider.todayTargetMl,
          ));
        }
        return;
      }

      // The day changed while the sheet was open: start the new day afresh.
      await provider.loadTodayData();
      if (!mounted) return;
      setState(() {
        _loadDraft(provider);
        _notice = "It's a new day! Here's a fresh start for today.";
        _saving = false;
      });
    } catch (e) {
      debugPrint('Could not save the adjustment: $e');
      if (!mounted) return;
      setState(() {
        _notice = "That didn't save just yet. Please try again.";
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HydrioProvider>();
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    final minutes = _draftMinutes;
    final breakdown = calculateTargetBreakdown(
      baseMl: provider.calculatedDailyTarget,
      exerciseMinutes: minutes ?? 0,
      hotDay: _hotDay,
    );
    // Softened ink: the muted colour is too faint on the low-hydration
    // background for text this small.
    final hintStyle = TextStyle(
      fontSize: 13,
      color: palette.ink.withValues(alpha: 0.85),
    );

    return Material(
      color: dark ? palette.surface : palette.panel,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        // Keeps the content above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    "Adjust today's goal",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (_notice != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _notice!,
                      style: TextStyle(fontSize: 14, color: palette.ink),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'Exercise',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text('Enter your total exercise for today', style: hintStyle),
                const SizedBox(height: 10),
                _buildChips(),
                if (_isCustom) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _customController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: palette.ink),
                    decoration: InputDecoration(
                      labelText: 'Exercise minutes',
                      suffixText: 'min',
                      errorText: minutes == null
                          ? 'Enter minutes between 0 and $maxExerciseMinutes'
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _hotDay,
                  onChanged: (value) => setState(() => _hotDay = value),
                  title: Text(
                    'Hot day',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  subtitle: Text(
                    'Adds extra water for today only',
                    style: hintStyle,
                  ),
                ),
                const SizedBox(height: 8),
                _buildPreview(breakdown, provider.formatVolume, palette),
                if (breakdown.isCapped) ...[
                  const SizedBox(height: 10),
                  Text(
                    "We've capped today's goal to keep it comfortable and safe.",
                    style: TextStyle(fontSize: 13, color: palette.ink),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  "General guidance, not medical advice. If you've been told "
                  "to limit fluids, follow your clinician's advice.",
                  style: hintStyle,
                ),
                const SizedBox(height: 16),
                GradientButton(
                  label: 'Save',
                  showDrop: false,
                  onPressed: minutes == null || _saving ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChips() {
    const spacing = 8.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 2 * spacing) / 3;

        Widget chip(String label, bool selected, VoidCallback onTap) {
          return SizedBox(
            width: width,
            child: PillChoice(label: label, selected: selected, onTap: onTap),
          );
        }

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final choice in _minuteChoices)
              chip(
                choice == 0 ? 'None' : '$choice min',
                !_isCustom && _chipMinutes == choice,
                () {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _isCustom = false;
                    _chipMinutes = choice;
                    _customController.clear();
                  });
                },
              ),
            chip('Custom', _isCustom, () {
              if (_isCustom) return;
              setState(() => _isCustom = true);
            }),
          ],
        );
      },
    );
  }

  Widget _buildPreview(
    TargetBreakdown breakdown,
    String Function(int ml) formatVolume,
    AppPalette palette,
  ) {
    Widget row(String label, String value, {bool strong = false}) {
      final style = TextStyle(
        fontSize: strong ? 17 : 14,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
        color: palette.ink,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: style)),
            const SizedBox(width: 8),
            Text(value, style: style),
          ],
        ),
      );
    }

    // Merged and live, so a screen reader announces changes as one summary.
    return Semantics(
      container: true,
      liveRegion: true,
      child: MergeSemantics(
        child: SoftCard(
          radius: 18,
          child: Column(
            children: [
              row('Base target', formatVolume(breakdown.baseMl)),
              row('Exercise', '+${formatVolume(breakdown.exerciseMl)}'),
              row('Hot day', '+${formatVolume(breakdown.hotDayMl)}'),
              Divider(color: palette.divider),
              row("Today's target", formatVolume(breakdown.targetMl),
                  strong: true),
            ],
          ),
        ),
      ),
    );
  }
}
