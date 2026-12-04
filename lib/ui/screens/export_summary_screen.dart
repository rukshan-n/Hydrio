import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/utils/email_utils.dart';
import '../../core/utils/export_helper.dart';
import '../../core/models/daily_summary_model.dart';
import '../../core/models/drink_log_model.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/hydrio_ui.dart';

class ExportSummaryScreen extends StatefulWidget {
  final String initialPeriod;

  const ExportSummaryScreen({
    super.key,
    required this.initialPeriod,
  });

  @override
  State<ExportSummaryScreen> createState() => _ExportSummaryScreenState();
}

class _ExportSummaryScreenState extends State<ExportSummaryScreen> {
  late TextEditingController _emailController;
  late String _selectedPeriod;
  String _selectedFormat = 'Email text';
  String? _tempFilePath;
  late ScrollController _previewScrollController;
  final GlobalKey _shareButtonKey = GlobalKey();

  // Formatted data states
  List<DailySummary> _summaries = [];
  List<DrinkLog> _logs = [];
  bool _isLoading = true;
  String _previewText = '';
  bool _isEmailValid = true;

  /// Set once the user has finished with the field, so that an address is not
  /// reported as wrong while it is still being typed.
  bool _showEmailError = false;

  @override
  void initState() {
    super.initState();
    _selectedPeriod = widget.initialPeriod.toLowerCase();
    _emailController = TextEditingController();
    _emailController.addListener(_onEmailChanged);
    _previewScrollController = ScrollController();

    // Load initial settings pre-fill
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<HydrioProvider>(context, listen: false);
      _emailController.text = provider.settings.exportEmail;
      _updateData();
    });
  }

  @override
  void dispose() {
    _emailController.removeListener(_onEmailChanged);
    _emailController.dispose();
    _previewScrollController.dispose();
    _cleanupTempFile();
    super.dispose();
  }

  void _onEmailChanged() {
    final text = _emailController.text.trim();
    setState(() {
      _isEmailValid = text.isEmpty || isValidEmail(text);
      if (_isEmailValid) _showEmailError = false;
    });
  }

  void _checkEmail() => setState(() => _showEmailError = !_isEmailValid);

  Future<void> _cleanupTempFile() async {
    if (_tempFilePath != null) {
      try {
        final file = File(_tempFilePath!);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Silent catch for deletion issues
      }
      _tempFilePath = null;
    }
  }

  Future<void> _updateData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final provider = Provider.of<HydrioProvider>(context, listen: false);
      final data = await provider.getPeriodData(_selectedPeriod);

      if (mounted) {
        setState(() {
          _summaries = data.summaries;
          _logs = data.logs;
          _isLoading = false;
          _generatePreview();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }

  void _generatePreview() {
    final provider = Provider.of<HydrioProvider>(context, listen: false);
    final unit = provider.settings.unit;

    if (_selectedFormat == 'Email text') {
      final subject = ExportHelper.getEmailSubject(summaries: _summaries, period: _selectedPeriod);
      final body = ExportHelper.generateEmailContent(
        summaries: _summaries,
        logs: _logs,
        unit: unit,
        period: _selectedPeriod,
      );
      _previewText = 'Subject: $subject\n\n$body';
    } else {
      _previewText = ExportHelper.generateCsvContent(
        summaries: _summaries,
        logs: _logs,
        unit: unit,
      );
    }
  }

  bool get _hasData => _summaries.isNotEmpty || _logs.isNotEmpty;

  /// On-screen bounds of the share button, used to anchor the iOS share sheet.
  Rect? _shareButtonRect() {
    final box = _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    // iOS rejects an anchor that extends beyond the screen.
    return (box.localToGlobal(Offset.zero) & box.size).intersect(screen);
  }

  Future<void> _onSharePressed() async {
    final shareOrigin = _shareButtonRect();
    final provider = Provider.of<HydrioProvider>(context, listen: false);
    final unit = provider.settings.unit;
    final email = _emailController.text.trim();
    _checkEmail();
    // A mistyped address is corrected or cleared before anything is shared.
    if (!_isEmailValid) return;

    // Persist the address back to settings
    if (email.isNotEmpty) {
      await provider.updateExportEmail(email);
    }

    if (email.isNotEmpty && _selectedFormat == 'Email text') {
      // Trigger mailto intent pre-fill path
      final subject = ExportHelper.getEmailSubject(summaries: _summaries, period: _selectedPeriod);
      final body = ExportHelper.generateEmailContent(
        summaries: _summaries,
        logs: _logs,
        unit: unit,
        period: _selectedPeriod,
      );

      final launched = await ExportHelper.launchMailto(
        email: email,
        subject: subject,
        body: body,
      );

      if (launched) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Opening mail application... ✉️')),
          );
        }
        return;
      }
      // Mail app unavailable or not set up: say so, then fall back to share.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No mail app is set up on this device. Choose another app to send your summary.',
            ),
          ),
        );
      }
    }

    // Standard Share Sheet Fallback
    try {
      if (_selectedFormat == 'CSV file') {
        // Write temp CSV file
        await _cleanupTempFile();
        final tempDir = await getTemporaryDirectory();
        final fileName = 'hydrio_export_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv';
        final file = File('${tempDir.path}/$fileName');
        await file.writeAsString(_previewText);
        _tempFilePath = file.path;

        await ExportHelper.shareCsvExport(
          summaries: _summaries,
          logs: _logs,
          unit: unit,
          subjectEmail: email,
          sharePositionOrigin: shareOrigin,
        );
      } else {
        // Email text share
        final subject = ExportHelper.getEmailSubject(summaries: _summaries, period: _selectedPeriod);
        await ExportHelper.shareContent(
          text: _previewText,
          subject: subject,
          sharePositionOrigin: shareOrigin,
        );
      }
    } catch (e) {
      debugPrint('Export share failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _selectedFormat == 'CSV file'
                  ? 'Your CSV file could not be shared. Please try again.'
                  : 'Your summary could not be shared. You can copy it from the preview instead.',
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Widget _sectionLabel(String text, AppPalette palette) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 10),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.muted,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget calendarIcon(String day, bool selected) => Container(
          width: 24,
          height: 24,
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 2),
          decoration: BoxDecoration(
            color: selected ? Colors.white : const Color(0xFF3F93F7),
            borderRadius: BorderRadius.circular(6),
            border: selected ? Border.all(color: Colors.white) : null,
          ),
          child: Text(
            day,
            // Part of a fixed-size icon, so it does not grow with the text.
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: selected ? const Color(0xFF3F93F7) : Colors.white,
            ),
          ),
        );

    const periods = [('daily', 'Daily', '1'), ('weekly', 'Weekly', '7'), ('monthly', 'Monthly', '31')];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: HydrioBackground(
        child: SafeArea(
          child: Column(
            children: [
              const HydrioHeader(title: 'Export Summary'),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _sectionLabel('Send summary to', palette),
                            Container(
                              decoration: BoxDecoration(
                                color: dark ? palette.panel : Colors.white,
                                borderRadius: BorderRadius.circular(30),
                                border: _showEmailError
                                    ? Border.all(color: palette.danger, width: 1.5)
                                    : null,
                                boxShadow: [
                                  BoxShadow(
                                    color: palette.primary.withValues(alpha: 0.08),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                // Wraps, so a long address stays readable.
                                minLines: 1,
                                maxLines: null,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _checkEmail(),
                                onTapOutside: (_) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  _checkEmail();
                                },
                                inputFormatters: [
                                  FilteringTextInputFormatter.deny('\n'),
                                ],
                                style: TextStyle(fontSize: 16, color: palette.ink),
                                decoration: InputDecoration(
                                  hintText: 'you@email.com',
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                  prefixIcon: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: IconBadge(icon: Icons.mail_outline, size: 36),
                                  ),
                                ),
                              ),
                            ),
                            if (_showEmailError)
                              Padding(
                                padding: const EdgeInsets.only(top: 6, left: 16),
                                child: Text(
                                  emailErrorMessage,
                                  style: TextStyle(fontSize: 14, color: palette.danger),
                                ),
                              ),
                            const SizedBox(height: 22),

                            _sectionLabel('Period', palette),
                            Row(
                              children: [
                                for (var i = 0; i < periods.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 10),
                                  Expanded(
                                    child: PillChoice(
                                      label: periods[i].$2,
                                      selected: _selectedPeriod == periods[i].$1,
                                      leading: calendarIcon(
                                        periods[i].$3,
                                        _selectedPeriod == periods[i].$1,
                                      ),
                                      onTap: () {
                                        setState(() => _selectedPeriod = periods[i].$1);
                                        _updateData();
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 22),

                            _sectionLabel('Format', palette),
                            Row(
                              children: [
                                Expanded(
                                  child: PillChoice(
                                    label: 'Email text',
                                    selected: _selectedFormat == 'Email text',
                                    leading: Icon(
                                      Icons.article,
                                      size: 22,
                                      color: _selectedFormat == 'Email text'
                                          ? Colors.white
                                          : const Color(0xFF3F93F7),
                                    ),
                                    onTap: () {
                                      setState(() => _selectedFormat = 'Email text');
                                      _generatePreview();
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: PillChoice(
                                    label: 'CSV file',
                                    selected: _selectedFormat == 'CSV file',
                                    leading: Icon(
                                      Icons.table_chart,
                                      size: 22,
                                      color: _selectedFormat == 'CSV file'
                                          ? Colors.white
                                          : const Color(0xFF2DBE60),
                                    ),
                                    onTap: () {
                                      setState(() => _selectedFormat = 'CSV file');
                                      _generatePreview();
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            _sectionLabel('Preview', palette),
                            Container(
                              height: 240,
                              decoration: BoxDecoration(
                                color: dark ? palette.panel : Colors.white.withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: palette.divider),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: _hasData
                                    ? Scrollbar(
                                        controller: _previewScrollController,
                                        thumbVisibility: true,
                                        child: SingleChildScrollView(
                                          controller: _previewScrollController,
                                          padding: const EdgeInsets.all(18),
                                          child: SelectableText(
                                            _previewText,
                                            style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 14,
                                              color: palette.ink.withValues(alpha: 0.8),
                                              height: 1.6,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 24),
                                          child: Text(
                                            'No hydration records found for this period.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 15,
                                              color: palette.muted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 22),

                            GradientButton(
                              key: _shareButtonKey,
                              label: 'OPEN SHARE SHEET',
                              icon: Icons.north_east,
                              onPressed: _hasData ? _onSharePressed : null,
                            ),
                            const SizedBox(height: 14),
                            Icon(Icons.verified_user_outlined, size: 22, color: palette.primary),
                            const SizedBox(height: 4),
                            Text(
                              'Your data privacy is our priority.\nNothing is stored on our servers.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: palette.primary.withValues(alpha: 0.85)),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
