import 'package:flutter/services.dart';

/// Millilitres per fluid ounce factor used across the app (fl oz per mL).
const double _ozPerMl = 0.033814;

/// Parses user-typed decimal text. Accepts both '.' and ',' as the decimal
/// separator, since keyboards in comma locales type ','.
double? parseDecimalInput(String text) {
  return double.tryParse(text.trim().replaceAll(',', '.'));
}

/// Digits plus a single '.' or ',' decimal separator.
final List<TextInputFormatter> decimalInputFormatters = [
  FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
];

/// Converts a value typed in [unit] ('ml', 'l' or 'oz') to whole millilitres.
int unitToMl(double value, String unit) {
  switch (unit) {
    case 'l':
      return (value * 1000).round();
    case 'oz':
      return (value / _ozPerMl).round();
    default:
      return value.round();
  }
}

/// Formats millilitres for a CSV / text export in [unit], without a suffix.
/// Always uses '.' as the decimal separator, regardless of device locale.
String formatExportAmount(int ml, String unit) {
  switch (unit) {
    case 'oz':
      return (ml * _ozPerMl).toStringAsFixed(1);
    case 'l':
      var s = (ml / 1000).toStringAsFixed(3);
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
      return s;
    default:
      return ml.toString();
  }
}

/// Text shown in an input box for [ml] expressed in [unit].
String mlToInputText(int ml, String unit) {
  switch (unit) {
    case 'l':
      return formatExportAmount(ml, 'l');
    case 'oz':
      return (ml * _ozPerMl).toStringAsFixed(1);
    default:
      return '$ml';
  }
}

/// Why [text], typed in [unit], is not a valid amount for one drink, or null
/// if it is. A drink is 1 to 2000 mL.
String? drinkAmountError(String text, String unit) {
  if (text.isEmpty) return 'Please enter an amount';
  final parsed = parseDecimalInput(text);
  if (parsed == null || parsed <= 0) return 'Please enter a positive number';

  final ml = unitToMl(parsed, unit);
  if (ml >= 1 && ml <= 2000) return null;

  // Two decimals for oz, as 1 mL would otherwise read as "0.0".
  final min = unit == 'oz'
      ? _ozPerMl.toStringAsFixed(2)
      : formatExportAmount(1, unit);
  final max = unit == 'oz'
      ? (2000 * _ozPerMl).toStringAsFixed(1)
      : formatExportAmount(2000, unit);
  final suffix = unit == 'oz' ? 'fl oz' : (unit == 'l' ? 'L' : 'ml');
  return 'Amount must be between $min and $max $suffix';
}
