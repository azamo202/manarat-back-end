import 'package:intl/intl.dart';

/// Human-readable Arabic formatting helpers.
abstract final class Fmt {
  /// 75 → "1:15", 3725 → "1:02:05".
  static String clock(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
    final ss = sec.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  /// 5400 → "ساعة و30 دقيقة".
  static String duration(int seconds) {
    if (seconds <= 0) return '—';
    if (seconds < 60) return '$seconds ثانية';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h == 0) return minutes(m);
    final hours = h == 1 ? 'ساعة' : (h == 2 ? 'ساعتان' : (h <= 10 ? '$h ساعات' : '$h ساعة'));
    return m == 0 ? hours : '$hours و${minutes(m)}';
  }

  /// 1 → "دقيقة واحدة", 2 → "دقيقتان", 5 → "5 دقائق", 20 → "20 دقيقة".
  static String minutes(int count) {
    if (count == 1) return 'دقيقة واحدة';
    if (count == 2) return 'دقيقتان';
    if (count % 100 >= 3 && count % 100 <= 10) return '$count دقائق';
    return '$count دقيقة';
  }

  static String percent(num? value) {
    if (value == null) return '—';
    final rounded = value.roundToDouble() == value ? value.toInt().toString() : value.toStringAsFixed(1);
    return '$rounded%';
  }

  static String date(DateTime? value) => value == null ? '—' : pattern('d MMM y', value);

  static String dateTime(DateTime? value) => value == null ? '—' : pattern('d MMM y، h:mm a', value);

  /// Formats with Arabic month and day names but the same Western digits the
  /// rest of the app uses for scores and counts, so numbers read one way.
  static String pattern(String pattern, DateTime value) {
    final text = DateFormat(pattern, 'ar').format(value);
    final out = StringBuffer();
    for (final rune in text.runes) {
      // U+0660–U+0669 are the Arabic-Indic digits ٠–٩.
      out.writeCharCode(rune >= 0x660 && rune <= 0x669 ? rune - 0x660 + 0x30 : rune);
    }
    return out.toString();
  }

  /// Arabic plural for a count of lessons: 1 درس / 2 درسان / 3–10 دروس / 11+ درساً.
  static String lessons(int count) => _plural(count, 'درس واحد', 'درسان', 'دروس', 'درساً');

  static String questions(int count) => _plural(count, 'سؤال واحد', 'سؤالان', 'أسئلة', 'سؤالاً');

  static String attempts(int count) => _plural(count, 'محاولة واحدة', 'محاولتان', 'محاولات', 'محاولة');

  static String points(int count) => _plural(count, 'درجة واحدة', 'درجتان', 'درجات', 'درجة');

  static String _plural(int n, String one, String two, String few, String many) {
    if (n == 0) return 'لا يوجد';
    if (n == 1) return one;
    if (n == 2) return two;
    if (n % 100 >= 3 && n % 100 <= 10) return '$n $few';
    return '$n $many';
  }
}
