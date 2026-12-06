/// Age maths for Momen (design D8). Pure Dart, calendar dates only.
class MomenAge {
  /// Completed months since birth.
  final int months;

  /// Whole weeks in the remainder after [months].
  final int weeks;

  /// Days in the remainder after [months] (0–30).
  final int days;

  /// Days from birth to the date.
  final int totalDays;

  const MomenAge(this.months, this.weeks, this.days, this.totalDays);

  static const monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const monthNamesLong = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  /// The birth day-of-month in [year]-[month], clamped to the month's length
  /// (born on the 31st → the 30th, or 28th/29th in February).
  static DateTime monthDay(DateTime birth, int year, int month) {
    final first = DateTime(year, month, 1);
    final d = birth.day.clamp(1, daysInMonth(first.year, first.month));
    return DateTime(first.year, first.month, d);
  }

  /// The date [n] months after birth.
  static DateTime anniversary(DateTime birth, int n) {
    final total = birth.month - 1 + n;
    return monthDay(birth, birth.year + total ~/ 12, total % 12 + 1);
  }

  factory MomenAge.of(DateTime birth, DateTime date) {
    final b = day(birth);
    final d = day(date);
    final total = d.difference(b).inDays;
    if (total <= 0) return const MomenAge(0, 0, 0, 0);
    var m = (d.year - b.year) * 12 + d.month - b.month;
    if (anniversary(b, m).isAfter(d)) m--;
    if (m < 0) m = 0;
    final rem = d.difference(anniversary(b, m)).inDays;
    return MomenAge(m, rem ~/ 7, rem % 7, total);
  }

  /// "4 bln 3 mgg", "4 bln", "12 hari".
  String get shortLabel {
    if (months == 0) return '$totalDays hari';
    if (weeks == 0) return '$months bln';
    return '$months bln $weeks mgg';
  }

  /// "4 bulan 3 minggu".
  String get longLabel {
    if (months == 0) return '$totalDays hari';
    if (weeks == 0) return '$months bulan';
    return '$months bulan $weeks minggu';
  }

  /// "5 bulan" under two years, then "2 tahun".
  String get cardLabel => months < 24 ? '$months bulan' : '${months ~/ 12} tahun';

  /// Group key: `b5` (Bulan ke-5, under 24 months) or `t3` (Tahun ke-3).
  String get groupKey => months < 24 ? 'b${months + 1}' : 't${months ~/ 12 + 1}';

  static String groupTitle(String key) {
    final n = int.parse(key.substring(1));
    return key.startsWith('b') ? 'Bulan ke-$n' : 'Tahun ke-$n';
  }

  /// First and last day of a group.
  static (DateTime, DateTime) groupSpan(DateTime birth, String key) {
    final n = int.parse(key.substring(1));
    final startM = key.startsWith('b') ? n - 1 : (n - 1) * 12;
    final span = key.startsWith('b') ? 1 : 12;
    final start = anniversary(birth, startM);
    final end = anniversary(
      birth,
      startM + span,
    ).subtract(const Duration(days: 1));
    return (start, end);
  }

  /// "19 Okt – 18 Nov 2026".
  static String groupRange(DateTime birth, String key) {
    final (s, e) = groupSpan(birth, key);
    final from = '${s.day} ${monthNames[s.month - 1]}';
    final to = '${e.day} ${monthNames[e.month - 1]} ${e.year}';
    return s.year == e.year ? '$from – $to' : '$from ${s.year} – $to';
  }

  /// The month number (1–24) when [date] is the child's "genap N bulan" day,
  /// else null.
  static int? monthDayN(DateTime birth, DateTime date) {
    final d = day(date);
    if (d != monthDay(birth, d.year, d.month)) return null;
    final m = MomenAge.of(birth, d).months;
    return m >= 1 && m <= 24 ? m : null;
  }

  /// The month number when [today] lies in the 7-day window that starts on
  /// the month-day, else null.
  static int? monthDayWindow(DateTime birth, DateTime today) {
    final t = day(today);
    for (var k = 0; k < 7; k++) {
      final n = monthDayN(birth, t.subtract(Duration(days: k)));
      if (n != null) return n;
    }
    return null;
  }

  static bool isMonthDayWindow(DateTime birth, DateTime today) =>
      monthDayWindow(birth, today) != null;

  /// "12 Nov 2026".
  static String dateLabel(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1]} ${d.year}';

  /// "12 Nov".
  static String dayMonth(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
}
