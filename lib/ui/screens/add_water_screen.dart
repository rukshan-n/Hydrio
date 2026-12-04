import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/volume_utils.dart';
import '../widgets/hydrio_ui.dart';

class AddWaterScreen extends StatefulWidget {
  const AddWaterScreen({super.key});

  @override
  State<AddWaterScreen> createState() => _AddWaterScreenState();
}

class _AddWaterScreenState extends State<AddWaterScreen> {
  late int _selectedAmountMl;
  bool _isCustomSelected = false;
  bool _debounceLock = false;
  final TextEditingController _customController = TextEditingController();
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<HydrioProvider>(context, listen: false);
    _selectedAmountMl = provider.settings.cupSizeMl;
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _onCustomInputChanged(String text, HydrioProvider provider) {
    if (text.isEmpty) {
      setState(() {
        _validationError = 'Please enter an amount';
        _selectedAmountMl = 0;
      });
      return;
    }

    final isOz = provider.settings.unit == 'oz';
    final parsed = parseDecimalInput(text);
    if (parsed == null || parsed <= 0) {
      setState(() {
        _validationError = 'Please enter a positive number';
        _selectedAmountMl = 0;
      });
      return;
    }

    final amountMl = unitToMl(parsed, provider.settings.unit);

    // Limit checks: 1 to 2000 ml
    if (amountMl < 1 || amountMl > 2000) {
      final unitLabel = provider.unitSuffix;
      // Two decimals for oz, as 1 mL would otherwise read as "0.0".
      final maxDisplay = isOz
          ? provider.toOz(2000).toStringAsFixed(1)
          : formatExportAmount(2000, provider.settings.unit);
      final minDisplay = isOz
          ? provider.toOz(1).toStringAsFixed(2)
          : formatExportAmount(1, provider.settings.unit);
      setState(() {
        _validationError =
            'Amount must be between $minDisplay and $maxDisplay $unitLabel';
        _selectedAmountMl = 0;
      });
    } else {
      setState(() {
        _validationError = null;
        _selectedAmountMl = amountMl;
      });
    }
  }

  Future<void> _confirmAdd(HydrioProvider provider) async {
    if (_validationError != null || _selectedAmountMl <= 0) return;
    if (_debounceLock) return;
    setState(() => _debounceLock = true);
    await provider.logDrink(_selectedAmountMl);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Logged ${provider.formatVolume(_selectedAmountMl)} of water! 💧',
          ),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  void _selectPreset(int amountMl) {
    FocusScope.of(context).unfocus();
    setState(() {
      _isCustomSelected = false;
      _selectedAmountMl = amountMl;
      _validationError = null;
      _customController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HydrioProvider>();
    final palette = AppPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOz = provider.settings.unit == 'oz';
    final unitLabel = provider.unitSuffix;

    final List<Map<String, dynamic>> presets = [
      {'label': '100ml', 'ml': 100},
      {'label': '200ml', 'ml': 200},
      {'label': '250ml', 'ml': 250},
      {'label': '500ml', 'ml': 500},
      {'label': 'Bottle', 'ml': 750, 'bottle': true},
    ];

    final (displayNumber, displayUnit) = _selectedAmountMl > 0
        ? splitVolume(provider.formatVolume(_selectedAmountMl))
        : ('0', unitLabel);
    final canAdd = _validationError == null && _selectedAmountMl > 0;

    Widget tile({
      required Widget icon,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return SoftCard(
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        onTap: onTap,
        border: selected
            ? Border.all(color: const Color(0xFF6EC6E8), width: 1.5)
            : null,
        color: selected
            ? (isDark
                  ? Color.lerp(palette.panel, palette.primary, 0.35)
                  : Color.lerp(Colors.white, const Color(0xFFD6F0FB), 0.7))
            : null,
        child: Row(
          children: [
            icon,
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.ink.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final tiles = <Widget>[
      for (final preset in presets)
        tile(
          icon: preset['bottle'] == true
              ? const BottleIcon(size: 46)
              : BeakerIcon(
                  fill: ((preset['ml'] as int) / 500).clamp(0.15, 1.0),
                  size: 40,
                ),
          label: isOz
              ? '${provider.toOz(preset['ml'] as int).toStringAsFixed(1)} oz'
              : preset['label'] as String,
          selected: !_isCustomSelected && _selectedAmountMl == preset['ml'],
          onTap: () => _selectPreset(preset['ml'] as int),
        ),
      tile(
        icon: const Icon(Icons.edit, color: Color(0xFF6DB3EC), size: 26),
        label: 'Custom',
        selected: _isCustomSelected,
        onTap: () {
          setState(() {
            _isCustomSelected = true;
            _selectedAmountMl = 0;
            _validationError = 'Please enter an amount';
          });
          _customController.clear();
        },
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      body: GestureDetector(
        // Tapping anywhere outside a control dismisses the keyboard.
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: HydrioBackground(
          child: SafeArea(
            child: Column(
              children: [
                const HydrioHeader(title: 'Add Water'),
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Text(
                            'How much did you drink?',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SoftCard(
                          radius: 22,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [palette.panel, palette.surface]
                                : [
                                    Colors.white.withValues(alpha: 0.95),
                                    const Color(0xFFD9F3FC),
                                  ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const IconBadge(
                                    icon: Icons.water_drop,
                                    size: 46,
                                  ),
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          displayNumber,
                                          style: TextStyle(
                                            fontSize: 54,
                                            fontWeight: FontWeight.w800,
                                            color: palette.ink,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          displayUnit,
                                          style: TextStyle(
                                            fontSize: 26,
                                            fontWeight: FontWeight.w800,
                                            color: palette.ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 46),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const _RulerTicks(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Choose a size',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 3,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.45,
                          children: tiles,
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'Custom amount ($unitLabel)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? palette.panel
                                : Colors.white,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: palette.primary.withValues(alpha: 0.08),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _customController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: decimalInputFormatters,
                            onTap: () {
                              if (!_isCustomSelected) {
                                setState(() {
                                  _isCustomSelected = true;
                                  _selectedAmountMl = 0;
                                  _validationError = 'Please enter an amount';
                                });
                              }
                            },
                            onChanged: (text) {
                              if (!_isCustomSelected) {
                                setState(() => _isCustomSelected = true);
                              }
                              _onCustomInputChanged(text, provider);
                            },
                            style: TextStyle(fontSize: 16, color: palette.ink),
                            decoration: InputDecoration(
                              hintText: isOz
                                  ? 'Enter fl oz'
                                  : 'Enter $unitLabel',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 18,
                              ),
                              prefixIcon: const Padding(
                                padding: EdgeInsets.all(8),
                                child: IconBadge(
                                  icon: Icons.water_drop,
                                  size: 36,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_isCustomSelected &&
                            _validationError != null &&
                            _customController.text.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 16),
                            child: Text(
                              _validationError!,
                              style: TextStyle(
                                color: palette.danger,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: GradientButton(
                    label: '+ ADD',
                    onPressed: canAdd ? () => _confirmAdd(provider) : null,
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

class _RulerTicks extends StatelessWidget {
  const _RulerTicks();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      width: double.infinity,
      child: CustomPaint(painter: _RulerPainter()),
    );
  }
}

class _RulerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const count = 27;
    final inset = size.width * 0.06;
    final step = (size.width - inset * 2) / (count - 1);
    for (var i = 0; i < count; i++) {
      final x = inset + i * step;
      final center = i == count ~/ 2;
      final major = i % 5 == 0;
      final h = center ? 22.0 : (major ? 16.0 : 9.0);
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - h),
        Paint()
          ..color = center ? const Color(0xFF3F93F7) : const Color(0xFF9CC9E6)
          ..strokeWidth = center ? 2.2 : 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
