import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/features/report/data/report_models.dart';

/// Pure text for the report, so it can be tested without widgets.

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "11–17 Nov", "28 Okt – 3 Nov".
String weekRange(DateTime from, DateTime to) => from.month == to.month
    ? '${from.day}–${shortDate(to)}'
    : '${shortDate(from)} – ${shortDate(to)}';

String weekTitle(LearningReport r, DateTime now) {
  final range = weekRange(r.from, r.to);
  if (r.isCurrent) return '${AppStrings.reportThisWeek} · $range';
  final today = DateTime(now.year, now.month, now.day);
  final lastMonday = today.subtract(Duration(days: today.weekday - 1 + 7));
  final isLast =
      r.from.year == lastMonday.year &&
      r.from.month == lastMonday.month &&
      r.from.day == lastMonday.day;
  return isLast ? '${AppStrings.reportLastWeek} · $range' : range;
}

String _two(int n) => n.toString().padLeft(2, '0');

String updatedLine(DateTime generatedAt, {DateTime? savedAt}) {
  if (savedAt == null) {
    final t = generatedAt.toLocal();
    return AppStrings.reportUpdated('${_two(t.hour)}.${_two(t.minute)}');
  }
  final t = savedAt.toLocal();
  return '${AppStrings.reportUpdated('${shortDate(t)}, ${_two(t.hour)}.${_two(t.minute)}')}'
      ' · ${AppStrings.reportOffline}';
}

String minutesLabel(int minutes, int? prev) {
  if (prev == null) return AppStrings.reportPlayTime;
  final d = minutes - prev;
  final delta = d == 0
      ? 'sama'
      : d > 0
      ? '+$d'
      : '−${-d}';
  return '${AppStrings.reportPlayTime} · $delta';
}

String? favouriteName(String? feature) => switch (feature) {
  'berburu_huruf' => 'Berburu Huruf',
  'huruf' => 'Belajar Huruf',
  'angka' => 'Belajar Angka',
  'dongeng' => 'Dongeng',
  'kartu_ar' => 'Kartu AR',
  _ => null,
};

/// "HP ini", "Tablet", "HP 2" in the order given.
List<String> deviceLabels(List<DeviceMinutes> devices, String? ownId) {
  final seen = <String, int>{};
  return [
    for (final d in devices)
      () {
        final base = d.kind == 'tablet' ? 'Tablet' : 'HP';
        if (d.id == ownId) return '$base ini';
        final n = seen[base] = (seen[base] ?? 0) + 1;
        return n == 1 ? base : '$base $n';
      }(),
  ];
}

/// "A", "A dan B", "A, B dan C".
String joinNames(List<String> xs) => xs.length <= 1
    ? xs.join()
    : '${xs.sublist(0, xs.length - 1).join(', ')} dan ${xs.last}';

String? deviceSentence(List<DeviceMinutes> devices, String? ownId) {
  if (devices.isEmpty) return null;
  final labels = deviceLabels(devices, ownId);
  return '${AppStrings.reportPlayedOn} ${joinNames([for (var i = 0; i < devices.length; i++) '${labels[i]} (${devices[i].minutes} mnt)'])}.';
}

String? minutesNote(WeeklyNumbers w, DateTime weekFrom) {
  final since = w.minutesSince;
  if (since == null) return AppStrings.reportMinutesAfterUpdate;
  final d = DateTime.parse(since);
  return d.isAfter(weekFrom)
      ? AppStrings.reportMinutesSince(shortDate(d))
      : null;
}

String angkaRangeText(int min, int max) => min <= 1
    ? AppStrings.angkaReportStageRange(max)
    : 'Menghitung $min sampai $max';

String stateName(ReportState s) => switch (s) {
  ReportState.strong => AppStrings.reportStrong,
  ReportState.nearly => AppStrings.reportNearly,
  ReportState.practice => AppStrings.reportPractice,
};

String letterDetail(LetterMastery m) {
  final out = StringBuffer(
    'Huruf ${m.letter}: ${stateName(m.state).toLowerCase()}.',
  );
  if (m.found > 0) {
    out.write(' ${m.found} benda ditemukan (${m.words.join(', ')}).');
  } else if (m.attempts > 0) {
    out.write(' Mencoba ${m.attempts} kali, belum menemukan benda.');
  }
  if (m.built > 0) out.write(' ${m.built} kata disusun sendiri.');
  for (final e in m.confusions.entries) {
    final times = e.value == 1 ? 'satu kali' : '${e.value} kali';
    out.write(' Pernah tertukar dengan ${e.key} $times.');
  }
  return out.toString();
}

String goalText(ReportGoal g) {
  final name = switch (g.key) {
    'bentuk_nama_huruf' => 'Mengenal bentuk dan nama huruf',
    'bunyi_awal' => 'Mengenal bunyi awal kata benda di sekitar',
    'suku_kata' => 'Memecah kata menjadi suku kata',
    'susun_huruf' => 'Menyusun huruf menjadi kata',
    _ => g.key,
  };
  if (g.key == 'bentuk_nama_huruf' || g.status == 'done') return name;
  if (g.status == 'progress') {
    return g.level == null
        ? '$name (${g.progress}%)'
        : '$name (level ${g.level}, ${g.progress}%)';
  }
  return g.level == null ? name : '$name (level ${g.level}, belum mulai)';
}
