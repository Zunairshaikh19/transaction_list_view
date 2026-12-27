import 'package:intl/intl.dart';

import 'models.dart';

const _zeroDigit = {
  'BIF', 'CLP', 'DJF', 'GNF', 'ISK', 'JPY', 'KMF', 'KRW', 'PYG', 'RWF', //
  'UGX', 'VND', 'VUV', 'XAF', 'XOF', 'XPF',
};
const _threeDigit = {'BHD', 'IQD', 'JOD', 'KWD', 'LYD', 'OMR', 'TND'};

/// Decimal places for an ISO 4217 currency.
///
/// This doesn't use `intl`'s figures, because they follow display habits
/// rather than ISO. They give PKR no decimals, for example, which would show
/// a balance held in paisa as 100 times too large.
int currencyFractionDigits(String currency) {
  final code = currency.toUpperCase();
  if (_zeroDigit.contains(code)) return 0;
  if (_threeDigit.contains(code)) return 3;
  return 2;
}

/// Formats [amountMinor] for display, such as `+$1,200.00` or `−Rs 450.00`.
String formatAmount(
  int amountMinor,
  String currency, {
  String? locale,
  bool showSign = true,
}) {
  final code = currency.toUpperCase();
  final digits = currencyFractionDigits(code);
  var symbol = NumberFormat.simpleCurrency(
    locale: locale,
    name: code,
  ).currencySymbol;
  // "Rs450" is hard to read, "$450" isn't.
  if (RegExp(r'[A-Za-z]$').hasMatch(symbol)) symbol = '$symbol\u00A0';

  var scale = 1;
  for (var i = 0; i < digits; i++) {
    scale *= 10;
  }
  final text = NumberFormat.currency(
    locale: locale,
    symbol: symbol,
    decimalDigits: digits,
  ).format(amountMinor.abs() / scale).trim();

  if (!showSign || amountMinor == 0) return text;
  return '${amountMinor < 0 ? '\u2212' : '+'}$text';
}

/// Midnight at the start of [date]'s day, in the device's time zone.
DateTime dayOf(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Whether [item] matches [search], ignoring case.
bool matchesSearch(TransactionItem item, String search) {
  final words = search.toLowerCase().split(RegExp(r'\s+'));
  final text = [
    item.title,
    item.subtitle,
    item.reference,
    item.category?.label,
    formatAmount(item.amountMinor, item.currency, showSign: false),
    // Lets people type 1200 as well as 1,200.
    formatAmount(
      item.amountMinor,
      item.currency,
      showSign: false,
    ).replaceAll(',', ''),
  ].nonNulls.join('\n').toLowerCase();
  return words.every(text.contains);
}
