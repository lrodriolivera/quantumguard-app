import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final DateFormat _date = DateFormat('d MMM yyyy', 'es_ES');
  static final DateFormat _dateTime =
      DateFormat('d MMM yyyy, HH:mm', 'es_ES');

  static String date(DateTime? d) =>
      d == null ? '—' : _date.format(d.toLocal());

  static String dateTime(DateTime? d) =>
      d == null ? '—' : _dateTime.format(d.toLocal());

  static String bytes(int? value, {String fallback = '—'}) {
    if (value == null || value <= 0) return fallback;
    if (value < 1024) return '$value B';
    if (value < 1024 * 1024) {
      return '${(value / 1024).toStringAsFixed(1)} KB';
    }
    return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String hash(String? value, {int length = 16}) {
    if (value == null || value.isEmpty) return '—';
    return value.length <= length ? value : '${value.substring(0, length)}…';
  }

  static String shortBase64(String? value, {int length = 32}) {
    if (value == null || value.isEmpty) return '—';
    final clean = value.replaceAll(RegExp(r'\s'), '');
    return clean.length <= length ? clean : '${clean.substring(0, length)}…';
  }

  static String initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) +
            parts.last.substring(0, 1))
        .toUpperCase();
  }
}
