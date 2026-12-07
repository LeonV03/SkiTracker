/// Name and color shown to the group. Stored on the phone first.
class Profile {
  const Profile({required this.name, required this.color});

  final String name;

  /// `#RRGGBB`, matches the check in the `profiles` table.
  final String color;

  static const maxNameLength = 30;

  Map<String, dynamic> toJson() => {'name': name, 'color': color};

  factory Profile.fromJson(Map<String, dynamic> json) =>
      Profile(name: json['name'] as String, color: json['color'] as String);

  @override
  bool operator ==(Object other) => other is Profile && other.name == name && other.color == color;

  @override
  int get hashCode => Object.hash(name, color);
}

/// Colors for friends on the map (docs/ONTWERP.md), given out by the group
/// in order of joining; see [assignColor]. Your own dot is always the normal
/// blue, and pistes are blue, red and black: none of these colors is close.
const profileColors = <(String hex, String label)>[
  ('#F97316', 'Oranje'),
  ('#D946EF', 'Magenta'),
  ('#84CC16', 'Limoen'),
  ('#FACC15', 'Geel'),
  ('#14B8A6', 'Turquoise'),
  ('#A855F7', 'Paars'),
];

bool _isProfileColor(String hex) =>
    profileColors.any((c) => c.$1.toUpperCase() == hex.toUpperCase());

/// My color in a group: members who joined earlier keep theirs; I take the
/// first one nobody before me has. [members] is in order of joining.
/// Keeps [current] when it is still free and still in [profileColors] (an
/// old color from an earlier palette is replaced); repeats after six members.
String assignColor(List<GroupMember> members, String myId, String current) {
  final index = members.indexWhere((m) => m.userId == myId);
  if (index < 0) return current;
  final taken = {for (final m in members.take(index)) m.color.toUpperCase()};
  if (_isProfileColor(current) && !taken.contains(current.toUpperCase())) return current;
  for (final (hex, _) in profileColors) {
    if (!taken.contains(hex.toUpperCase())) return hex;
  }
  return profileColors[index % profileColors.length].$1;
}

class Group {
  const Group({
    required this.id,
    required this.code,
    required this.name,
    required this.areaId,
    this.startsOn,
    this.endsOn,
    this.createdBy,
    this.createdAt,
    this.closedAt,
  });

  final String id;
  final String code;
  final String name;
  final String areaId;
  final DateTime? startsOn;
  final DateTime? endsOn;

  /// Who made the group: only they can close it.
  final String? createdBy;
  final DateTime? createdAt;

  /// Set when the vacation was closed: read-only, in the history, with a report.
  final DateTime? closedAt;

  bool get isClosed => closedAt != null;

  static const maxNameLength = 40;

  /// Row from the `groups` table or from the create/join functions.
  factory Group.fromJson(Map<String, dynamic> json) => Group(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        areaId: json['area_id'] as String,
        startsOn: _date(json['starts_on']),
        endsOn: _date(json['ends_on']),
        createdBy: json['created_by'] as String?,
        createdAt: _date(json['created_at']),
        closedAt: _date(json['closed_at']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'area_id': areaId,
        'starts_on': _dateString(startsOn),
        'ends_on': _dateString(endsOn),
        if (createdBy != null) 'created_by': createdBy,
        if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
        if (closedAt != null) 'closed_at': closedAt!.toUtc().toIso8601String(),
      };

  /// The period of the vacation, as the server's `group_period`: the group's
  /// dates, else from the day it was made until the end of the day it was
  /// closed (or the end of today). Never ends before it starts.
  (DateTime from, DateTime to) period(DateTime now) {
    DateTime day(DateTime t) => DateTime(t.year, t.month, t.day);
    final made = createdAt?.toLocal();
    final from = startsOn ?? (made == null ? DateTime.utc(2000) : day(made));
    final closed = closedAt?.toLocal();
    final end = endsOn ?? closed ?? now.toLocal();
    final to = DateTime(end.year, end.month, end.day + 1);
    return (from, to.isBefore(from) ? from : to);
  }

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

  static String? _dateString(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class GroupMember {
  const GroupMember({required this.userId, required this.name, required this.color, required this.sharing});

  final String userId;
  final String name;
  final String color;
  final bool sharing;
}

/// Group codes: 6 characters without look-alikes (no 0/O, 1/I/L), see the migration.
abstract final class GroupCode {
  static const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const length = 6;

  /// What the user typed, without spaces or dashes, in capitals.
  static String normalize(String input) => input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  static bool isValid(String input) {
    final code = normalize(input);
    return code.length == length && code.split('').every(alphabet.contains);
  }

  /// `K7Q4ZM` → `K7Q 4ZM`, easier to read out loud.
  static String format(String code) {
    final c = normalize(code);
    return c.length == length ? '${c.substring(0, 3)} ${c.substring(3)}' : c;
  }
}

/// Message for WhatsApp and other apps.
String inviteText(Group group, {String? inviteUrl}) {
  final buffer = StringBuffer()
    ..writeln('Doe mee met "${group.name}" in SkiTracker! ⛷️')
    ..writeln('Groepscode: ${GroupCode.format(group.code)}');
  if (inviteUrl != null && inviteUrl.isNotEmpty) {
    buffer.writeln('App downloaden: $inviteUrl');
  }
  buffer.write('Open de app, ga naar Groep en kies "Lid worden".');
  return buffer.toString();
}

/// A backend call failed. [message] is Dutch and can be shown as is.
class GroupException implements Exception {
  const GroupException(this.message);

  final String message;

  static const offline = GroupException('Geen bereik. Probeer het opnieuw als je verbinding hebt.');
  static const notConfigured = GroupException('Groepen zijn niet ingesteld in deze versie van de app.');

  /// The server has no profile for this account (e.g. it was reset).
  static const noProfile = GroupException('Kies eerst een naam.');

  @override
  String toString() => message;
}

/// One member in the vacation report (the `group_report` function).
class ReportRow {
  const ReportRow({
    required this.userId,
    required this.name,
    required this.color,
    required this.distanceKm,
    required this.verticalM,
    required this.runs,
    required this.topSpeedKmh,
    required this.days,
    this.firstStartMin,
    required this.longestRunM,
  });

  factory ReportRow.fromJson(Map<String, dynamic> j) => ReportRow(
        userId: j['user_id'] as String,
        name: j['name'] as String? ?? '?',
        color: j['color'] as String? ?? profileColors.first.$1,
        distanceKm: (j['distance_km'] as num?)?.toDouble() ?? 0,
        verticalM: (j['vertical_m'] as num?)?.toDouble() ?? 0,
        runs: (j['runs'] as num?)?.toInt() ?? 0,
        topSpeedKmh: (j['top_speed_kmh'] as num?)?.toDouble() ?? 0,
        days: (j['days'] as num?)?.toInt() ?? 0,
        firstStartMin: (j['first_start_min'] as num?)?.toInt(),
        longestRunM: (j['longest_run_m'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'name': name,
        'color': color,
        'distance_km': distanceKm,
        'vertical_m': verticalM,
        'runs': runs,
        'top_speed_kmh': topSpeedKmh,
        'days': days,
        'first_start_min': firstStartMin,
        'longest_run_m': longestRunM,
      };

  final String userId;
  final String name;
  final String color;
  final double distanceKm;
  final double verticalM;
  final int runs;
  final double topSpeedKmh;
  final int days;

  /// Earliest first run of a day, in minutes after midnight (Austrian time).
  final int? firstStartMin;
  final double longestRunM;
}
