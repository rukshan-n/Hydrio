import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/utils/target_calculator.dart';

class SetupScreen extends StatefulWidget {
  final int step;

  const SetupScreen({super.key, required this.step});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late int _currentStep;

  // Wizard state matching mockups and HydrioSettings properties
  // Gender starts unselected so the user must choose explicitly.
  String? _gender;
  int? _age = 28;
  static const int _minAge = 13;
  static const int _maxAge = 100;
  static const int _minCupMl = 1;
  static const int _maxCupMl = 2000;
  final TextEditingController _ageController = TextEditingController(
    text: '28',
  );
  final TextEditingController _customCupController = TextEditingController();
  String? _genderError;
  String? _ageError;
  String? _customCupError;
  bool _isCustomCup = false;
  String _wakeTime = '07:00';
  String _sleepTime = '23:00'; // maps to "11:00 PM"
  int _reminderIntervalMin = 90;
  int _cupSizeMl = 250;

  // Options lists matching mockup designs
  final List<String> _genderOptions = ['Female', 'Male'];

  final List<String> _wakeTimeOptions = ['05:00', '06:00', '07:00', '08:00'];

  final List<Map<String, String>> _sleepTimeOptions = [
    {'display': '9:00 PM', 'value': '21:00'},
    {'display': '10:00 PM', 'value': '22:00'},
    {'display': '11:00 PM', 'value': '23:00'},
    {'display': '12:00 AM', 'value': '00:00'},
  ];

  final List<Map<String, dynamic>> _reminderOptions = [
    {'display': '60 min', 'value': 60},
    {'display': '90 min', 'value': 90},
    {'display': '120 min', 'value': 120},
    {'display': '180 min', 'value': 180},
  ];

  final List<int> _cupSizeOptions = [100, 150, 200, 250, 500];

  @override
  void initState() {
    super.initState();
    _currentStep = widget.step;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _customCupController.dispose();
    super.dispose();
  }

  void _onAgeChanged(String text) {
    final parsed = int.tryParse(text.trim());
    setState(() {
      if (text.trim().isEmpty) {
        _age = null;
        _ageError = 'Please enter your age';
      } else if (parsed == null) {
        _age = null;
        _ageError = 'Please enter a valid whole number';
      } else if (parsed < _minAge || parsed > _maxAge) {
        _age = null;
        _ageError = 'Age must be between $_minAge and $_maxAge';
      } else {
        _age = parsed;
        _ageError = null;
      }
    });
  }

  void _stepAge(int delta) {
    final next = ((_age ?? (delta > 0 ? _minAge - 1 : _maxAge + 1)) + delta)
        .clamp(_minAge, _maxAge);
    _ageController.text = '$next';
    _ageController.selection = TextSelection.collapsed(
      offset: _ageController.text.length,
    );
    _onAgeChanged('$next');
  }

  void _onCustomCupChanged(String text) {
    final parsed = int.tryParse(text.trim());
    setState(() {
      if (text.trim().isEmpty) {
        _customCupError = 'Please enter a cup size';
      } else if (parsed == null || parsed < _minCupMl || parsed > _maxCupMl) {
        _customCupError = 'Size must be between $_minCupMl and $_maxCupMl ml';
      } else {
        _customCupError = null;
        _cupSizeMl = parsed;
      }
    });
  }

  // Plain-language explanation shown before the OS permission prompt.
  Future<bool?> _showReminderExplanation() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Stay on track with reminders'),
        content: const Text(
          'Hydrio can send gentle reminders during the day to help you reach '
          'your target. Your phone will now ask if Hydrio may send '
          'notifications. You can change this anytime in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  // Validates the current step; returns true when the user may proceed.
  bool _validateStep() {
    FocusScope.of(context).unfocus();
    if (_currentStep == 1) {
      setState(() {
        _genderError = _gender == null ? 'Please select your gender' : null;
        if (_age == null && _ageError == null) {
          _ageError = 'Please enter your age';
        }
      });
      return _gender != null && _age != null;
    }
    if (_currentStep == 3 && _isCustomCup) {
      _onCustomCupChanged(_customCupController.text);
      return _customCupError == null;
    }
    return true;
  }

  // Dynamic daily target recommendation logic (matches calculatedDailyTarget in provider)
  int get _calculatedTarget => recommendedDailyTargetMl(_gender ?? '');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: colorScheme.onSurface),
          onPressed: () {
            if (_currentStep > 1) {
              setState(() => _currentStep--);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        title: Text(
          'Set up Hydrio',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24.0,
                      vertical: 16.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Step indicator & progress bar
                        Text(
                          'Step $_currentStep of 3',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _currentStep / 3.0,
                            backgroundColor: colorScheme.primaryContainer,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colorScheme.primary,
                            ),
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Wizard Step Content
                        Expanded(child: _buildStepContent(theme, colorScheme)),

                        const SizedBox(height: 24),

                        // Bottom Navigation Action Button
                        ElevatedButton(
                          style: theme.elevatedButtonTheme.style?.copyWith(
                            shape: MaterialStateProperty.all(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.0),
                              ),
                            ),
                          ),
                          onPressed: () async {
                            if (!_validateStep()) return;
                            if (_currentStep < 3) {
                              setState(() => _currentStep++);
                            } else {
                              // Target is confirmed; explain reminders, then ask the OS.
                              final provider = context.read<HydrioProvider>();
                              final wantsReminders = await _showReminderExplanation();
                              if (wantsReminders == true) {
                                await NotificationService.instance.requestPermissions();
                              }
                              if (!context.mounted) return;
                              final newSettings = provider.settings.copyWith(
                                gender: _gender!,
                                age: _age!,
                                wakeTime: _wakeTime,
                                sleepTime: _sleepTime,
                                reminderIntervalMin: _reminderIntervalMin,
                                cupSizeMl: _cupSizeMl,
                                dailyTargetMl: _calculatedTarget,
                                manualOverride:
                                    false, // target calculated dynamically initially
                                // "Not now" leaves reminders off, so later
                                // launches do not ask again (NTF-038).
                                notificationsOn: wantsReminders == true,
                              );

                              await provider.updateSettings(newSettings);
                              await provider.completeOnboarding();

                              if (context.mounted) {
                                Navigator.of(
                                  context,
                                ).popUntil((route) => route.isFirst);
                              }
                            }
                          },
                          child: Text(
                            _currentStep < 3 ? 'Continue' : 'Start Tracking',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStepContent(ThemeData theme, ColorScheme colorScheme) {
    switch (_currentStep) {
      case 1:
        return _buildStep1(theme, colorScheme);
      case 2:
        return _buildStep2(theme, colorScheme);
      case 3:
        return _buildStep3(theme, colorScheme);
      default:
        return const SizedBox.shrink();
    }
  }

  // --- Step 1: Personal Details (Gender & Age) ---
  Widget _buildStep1(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Gender Title
        Text(
          'Gender',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        // Gender Selectors Row
        Row(
          children: _genderOptions.map((gender) {
            final isActive = _gender == gender;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: InkWell(
                  onTap: () => setState(() {
                    _gender = gender;
                    _genderError = null;
                  }),
                  borderRadius: BorderRadius.circular(16.0),
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: isActive
                          ? colorScheme.primary
                          : theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(16.0),
                      border: isActive
                          ? null
                          : Border.all(
                              color: colorScheme.onSurface.withOpacity(0.12),
                            ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      gender,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: isActive
                            ? colorScheme.onPrimary
                            : colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_genderError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8.0, left: 4.0),
            child: Text(
              _genderError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 32),

        // Age Title
        Text(
          'Age',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        // Age Selector Card
        Container(
          width: double.infinity,
          height: 72,
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: colorScheme.onSurface.withOpacity(0.08)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Decrement Button
                InkWell(
                  onTap: (_age == null || _age! > _minAge)
                      ? () => _stepAge(-1)
                      : null,
                  borderRadius: BorderRadius.circular(24.0),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withOpacity(0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.remove, color: colorScheme.onSurface),
                  ),
                ),

                // Age Display
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 3,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: _onAgeChanged,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),

                // Increment Button
                InkWell(
                  onTap: (_age == null || _age! < _maxAge)
                      ? () => _stepAge(1)
                      : null,
                  borderRadius: BorderRadius.circular(24.0),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withOpacity(0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.add, color: colorScheme.onSurface),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_ageError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8.0, left: 4.0),
            child: Text(
              _ageError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }

  // --- Step 2: Wake & Sleep Time & Reminder Interval ---
  Widget _buildStep2(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wake-up Time Header
        Text(
          'Wake-up time',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _wakeTimeOptions.map((time) {
            final isActive = _wakeTime == time;
            return _buildSelectionOption(
              time,
              isActive,
              () {
                setState(() => _wakeTime = time);
              },
              theme,
              colorScheme,
            );
          }).toList(),
        ),
        const SizedBox(height: 24),

        // Sleep Time Header
        Text(
          'Sleep time',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _sleepTimeOptions.map((opt) {
            final isActive = _sleepTime == opt['value'];
            return _buildSelectionOption(
              opt['display']!,
              isActive,
              () {
                setState(() => _sleepTime = opt['value']!);
              },
              theme,
              colorScheme,
            );
          }).toList(),
        ),
        const SizedBox(height: 24),

        // Reminder Interval Header
        Text(
          'Reminder interval',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _reminderOptions.map((opt) {
            final isActive = _reminderIntervalMin == opt['value'];
            return _buildSelectionOption(
              opt['display']!,
              isActive,
              () {
                setState(() => _reminderIntervalMin = opt['value'] as int);
              },
              theme,
              colorScheme,
            );
          }).toList(),
        ),
      ],
    );
  }

  // --- Step 3: Usual Cup Size & Target Presentation ---
  Widget _buildStep3(ThemeData theme, ColorScheme colorScheme) {
    final formattedTarget = NumberFormat('#,###').format(_calculatedTarget);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cup Size Selection Header
        Text(
          'Usual cup / bottle size',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              _cupSizeOptions.map((size) {
                final isActive = !_isCustomCup && _cupSizeMl == size;
                return _buildSelectionOption(
                  '$size ml',
                  isActive,
                  () {
                    FocusScope.of(context).unfocus();
                    setState(() {
                      _isCustomCup = false;
                      _customCupError = null;
                      _cupSizeMl = size;
                    });
                  },
                  theme,
                  colorScheme,
                );
              }).toList()..add(
                _buildSelectionOption(
                  'Custom',
                  _isCustomCup,
                  () {
                    setState(() {
                      _isCustomCup = true;
                      if (_customCupController.text.isEmpty) {
                        _customCupError = 'Please enter a cup size';
                      }
                    });
                  },
                  theme,
                  colorScheme,
                ),
              ),
        ),
        if (_isCustomCup) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _customCupController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(5),
            ],
            onChanged: _onCustomCupChanged,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            decoration: InputDecoration(
              hintText: 'Enter size in ml',
              suffixText: 'ml',
              errorText: _customCupError,
            ),
          ),
        ],
        const SizedBox(height: 40),

        // Target Presentation Panel Card
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: colorScheme.onSurface.withOpacity(0.08)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
          child: Column(
            children: [
              Text(
                'YOUR DAILY TARGET',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  fontSize: 12.0,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$formattedTarget mL',
                style: theme.textTheme.displayLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: colorScheme.onSurface,
                  fontSize: 34.0,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Based on your profile — you can change this anytime',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 13.0,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Common UI builder helper for grid-like selectable pills
  Widget _buildSelectionOption(
    String displayLabel,
    bool isActive,
    VoidCallback onTap,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
        decoration: BoxDecoration(
          color: isActive ? colorScheme.primary : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(16.0),
          border: isActive
              ? null
              : Border.all(color: colorScheme.onSurface.withOpacity(0.12)),
        ),
        child: Text(
          displayLabel,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: isActive ? colorScheme.onPrimary : colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
