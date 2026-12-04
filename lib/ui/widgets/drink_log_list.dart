import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/drink_log_model.dart';
import '../../core/providers/hydrio_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/volume_utils.dart';
import 'hydrio_ui.dart';

/// One day's drinks, oldest first. Tapping a drink edits its amount; swiping
/// it or tapping the bin deletes it.
class DrinkLogList extends StatelessWidget {
  final List<DrinkLog> logs;

  const DrinkLogList({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    final ordered = [...logs]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return SoftCard(
      radius: 20,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final log in ordered)
            _DrinkRow(key: ValueKey(log.id), log: log),
        ],
      ),
    );
  }
}

String _timeOf(BuildContext context, DrinkLog log) => TimeOfDay.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(log.timestamp))
    .format(context);

class _DrinkRow extends StatelessWidget {
  final DrinkLog log;

  const _DrinkRow({super.key, required this.log});

  Future<bool> _confirmDelete(BuildContext context) async {
    final provider = context.read<HydrioProvider>();
    final danger = AppPalette.of(context).danger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this drink?'),
        content: Text('${provider.formatVolume(log.amountMl)} logged at '
            '${_timeOf(context, log)} will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _askThenDelete(BuildContext context) async {
    if (await _confirmDelete(context) && context.mounted) {
      await _delete(context);
    }
  }

  Future<void> _delete(BuildContext context) async {
    // Read before awaiting: this row is gone once the drink is deleted.
    final provider = context.read<HydrioProvider>();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted ${provider.formatVolume(log.amountMl)}.'),
        behavior: SnackBarBehavior.floating,
        persist: false,
        action: SnackBarAction(label: 'Undo', onPressed: provider.undoDelete),
      ),
    );
    await provider.deleteDrink(log.id!);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<HydrioProvider>();
    final palette = AppPalette.of(context);
    final amount = provider.formatVolume(log.amountMl);
    final time = _timeOf(context, log);

    return Dismissible(
      key: ValueKey('drink-${log.id}'),
      direction: DismissDirection.endToStart,
      // The row is not dismissed by the swipe itself: it goes when the list
      // rebuilds without the drink, which waits for the database.
      confirmDismiss: (_) async {
        await _askThenDelete(context);
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: palette.danger,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: const Icon(Icons.water_drop, color: Color(0xFF3F93F7)),
          title: Text(
            amount,
            style: TextStyle(fontWeight: FontWeight.w700, color: palette.ink),
          ),
          subtitle: Text(time, style: TextStyle(color: palette.muted)),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => _EditDrinkDialog(log: log, provider: provider),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.edit, size: 20, color: palette.muted),
              IconButton(
                tooltip: 'Delete $amount logged at $time',
                icon: Icon(Icons.delete_outline, color: palette.muted),
                onPressed: () => _askThenDelete(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditDrinkDialog extends StatefulWidget {
  final DrinkLog log;
  final HydrioProvider provider;

  const _EditDrinkDialog({required this.log, required this.provider});

  @override
  State<_EditDrinkDialog> createState() => _EditDrinkDialogState();
}

class _EditDrinkDialogState extends State<_EditDrinkDialog> {
  late final String _unit = widget.provider.settings.unit;
  late final String _original = mlToInputText(widget.log.amountMl, _unit);
  late final _controller = TextEditingController(text: _original);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text;
    // Left as it was, the amount is kept exactly: converting ounces back
    // would shift it by a millilitre or so.
    if (text != _original) {
      final error = drinkAmountError(text, _unit);
      if (error != null) {
        setState(() => _error = error);
        return;
      }
      widget.provider.updateDrink(
          widget.log, unitToMl(parseDecimalInput(text)!, _unit));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit drink'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: decimalInputFormatters,
        decoration: InputDecoration(
          labelText: 'Amount',
          suffixText: widget.provider.unitSuffix,
          errorText: _error,
          errorMaxLines: 2,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
