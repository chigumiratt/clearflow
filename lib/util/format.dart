// Formatting and arithmetic helpers.
//
// The prototype uses doubles. The backend must use decimal arithmetic
// (C# decimal / SQL DECIMAL) as specified in the design.

String _group(double v, int decimals) {
  final neg = v < 0 && v.abs() >= 0.5 / _pow10(decimals);
  final s = v.abs().toStringAsFixed(decimals);
  final parts = s.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  final out = parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
  return neg ? '-$out' : out;
}

double _pow10(int n) {
  var r = 1.0;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// USD amount, e.g. $1,234.50 or -$20.00
String usd(double v) {
  final s = _group(v, 2);
  return s.startsWith('-') ? '-\$${s.substring(1)}' : '\$$s';
}

/// Native funding amount, e.g. ZAR 18,000.00
String money(double v, String currency) => '$currency ${_group(v, 2)}';

/// Rate in funding-currency units per USD, at least 2 and at most 4 decimals.
String rate(double v) {
  var s = v.toStringAsFixed(4);
  while (s.endsWith('0') && s.split('.')[1].length > 2) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Round half away from zero to cents, matching the workbook's ROUND(x, 2).
double round2(double v) => (v * 100).round() / 100;

double? parseAmount(String s) {
  final t = s.replaceAll(',', '').trim();
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${_two(d.day)} ${_months[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
String fmtDateTime(DateTime d) => '${fmtDate(d)}, ${fmtTime(d)}';

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime nextDay(DateTime d) => DateTime(d.year, d.month, d.day + 1);

/// Monday of the week containing [d].
DateTime weekStart(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));
