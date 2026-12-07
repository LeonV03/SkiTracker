/// Dutch number and time formats: "6.120 m", "38,4 km", "2u 05m", "71 km/u".
String _thousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

String metres(double m) => '${_thousands(m.round())} m';

String km(double m) {
  final v = m / 1000;
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1).replaceAll('.', ',')} km';
}

String kmh(double v) => '${v.round()} km/u';

String hoursMinutes(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h == 0 ? '${m}m' : '${h}u ${m.toString().padLeft(2, '0')}m';
}

/// 3:42:10
String clock(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// Race time: "1:23,4" (minutes, seconds, tenths) or "48,2 s".
String raceTime(double seconds) {
  final tenths = (seconds * 10).round();
  final m = tenths ~/ 600, s = (tenths % 600) ~/ 10, t = tenths % 10;
  return m == 0 ? '$s,$t s' : '$m:${s.toString().padLeft(2, '0')},$t';
}

/// 9:05 in local time.
String timeOfDay(DateTime t) {
  final l = t.toLocal();
  return '${l.hour}:${l.minute.toString().padLeft(2, '0')}';
}

/// Dutch names for the piste classes, as on the piste map.
String pisteClassName(String? cls) => switch (cls) {
      'blue' => 'blauw',
      'red' => 'rood',
      'black' => 'zwart',
      'skiroute' => 'skiroute',
      _ => 'piste',
    };

const _weekdays = ['maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag', 'zondag'];
const _months = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];

/// "zaterdag 16 jan 2027" in local time.
String longDate(DateTime t) {
  final l = t.toLocal();
  return '${_weekdays[l.weekday - 1]} ${l.day} ${_months[l.month - 1]} ${l.year}';
}

/// "16 jan" or "16 jan – 23 jan 2027".
String dateRange(DateTime from, DateTime to) {
  final a = from.toLocal(), b = to.toLocal();
  final left = '${a.day} ${_months[a.month - 1]}${a.year == b.year ? '' : ' ${a.year}'}';
  final right = '${b.day} ${_months[b.month - 1]} ${b.year}';
  return a.year == b.year && a.month == b.month && a.day == b.day ? right : '$left – $right';
}
