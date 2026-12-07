/// Models for `areas.json` and a package's `manifest.json` (see docs/KAART-EN-3D.md).
library;

/// One entry in `areas.json`.
class AreaInfo {
  const AreaInfo({
    required this.id,
    required this.name,
    required this.region,
    required this.places,
    required this.version,
    required this.bbox,
    required this.zipUrl,
    required this.sizeMb,
    required this.sha256,
  });

  /// [indexUrl] is where `areas.json` came from; the zip `url` is relative to it.
  factory AreaInfo.fromJson(Map<String, dynamic> json, Uri indexUrl) => AreaInfo(
        id: json['id'] as String,
        name: json['name'] as String,
        region: json['region'] as String? ?? '',
        places: [for (final p in (json['places'] as List? ?? const [])) p as String],
        version: (json['version'] as num).toInt(),
        bbox: [for (final v in json['bbox'] as List) (v as num).toDouble()],
        zipUrl: indexUrl.resolve(json['url'] as String),
        sizeMb: (json['size_mb'] as num?)?.toDouble() ?? 0,
        sha256: json['sha256'] as String?,
      );

  final String id;
  final String name;
  final String region;
  final List<String> places;
  final int version;

  /// [minLon, minLat, maxLon, maxLat]
  final List<double> bbox;
  final Uri zipUrl;
  final double sizeMb;
  final String? sha256;

  /// Folder name of the unpacked package, e.g. `snow-space-salzburg-v1`.
  String get folderName => '$id-v$version';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'region': region,
        'places': places,
        'version': version,
        'bbox': bbox,
        'url': zipUrl.toString(),
        'size_mb': sizeMb,
        'sha256': sha256,
      };
}

class AreaIndex {
  const AreaIndex(this.areas);

  factory AreaIndex.fromJson(Map<String, dynamic> json, Uri indexUrl) {
    final version = (json['version'] as num?)?.toInt() ?? 0;
    if (version != 1) {
      throw FormatException('Onbekende versie van areas.json: $version');
    }
    return AreaIndex([
      for (final a in json['areas'] as List)
        AreaInfo.fromJson(a as Map<String, dynamic>, indexUrl),
    ]);
  }

  final List<AreaInfo> areas;
}

class ManifestFile {
  const ManifestFile(this.path, this.bytes, this.sha256);

  final String path;
  final int bytes;
  final String sha256;
}

/// The `manifest.json` inside a package.
class AreaManifest {
  const AreaManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.bbox,
    required this.center,
    required this.attribution,
    required this.files,
    required this.areaDirToken,
    this.emergency = const [],
  });

  factory AreaManifest.fromJson(Map<String, dynamic> json) {
    final format = (json['format'] as num?)?.toInt() ?? 0;
    if (format != 1) {
      throw FormatException('Onbekend pakketformaat: $format');
    }
    return AreaManifest(
      id: json['id'] as String,
      name: json['name'] as String,
      version: (json['version'] as num).toInt(),
      bbox: [for (final v in json['bbox'] as List) (v as num).toDouble()],
      center: [for (final v in json['center'] as List) (v as num).toDouble()],
      attribution: json['attribution'] as String,
      files: [
        for (final f in json['files'] as List)
          ManifestFile(
            (f as Map<String, dynamic>)['path'] as String,
            (f['bytes'] as num).toInt(),
            f['sha256'] as String,
          ),
      ],
      areaDirToken: (json['style'] as Map<String, dynamic>?)?['area_dir_token'] as String? ??
          '{{AREA_DIR}}',
      emergency: [
        for (final e in json['emergency'] as List? ?? const [])
          if (e is Map && e['number'] is String && e['label'] is String)
            EmergencyNumber(e['label'] as String, e['number'] as String,
                note: e['note'] as String?, isLift: e['kind'] == 'lift'),
      ],
    );
  }

  final String id;
  final String name;
  final int version;
  final List<double> bbox;
  final List<double> center;
  final String attribution;
  final List<ManifestFile> files;
  final String areaDirToken;

  /// Emergency numbers for this area (packages from version 2 on).
  final List<EmergencyNumber> emergency;
}

/// A number to call on the mountain, e.g. 144 for the piste rescue.
class EmergencyNumber {
  const EmergencyNumber(this.label, this.number, {this.note, this.isLift = false});

  final String label;
  final String number;
  final String? note;

  /// Lift staff or ticket office: no emergency, shown in its own section.
  final bool isLift;

  /// The emergency numbers to show: the area's own, and always 112 at the end.
  static List<EmergencyNumber> forArea(List<EmergencyNumber> all) {
    final area = [for (final e in all) if (!e.isLift) e];
    return [
        ...area,
        if (!area.any((e) => e.number.replaceAll(' ', '') == '112'))
          const EmergencyNumber('Europees alarmnummer', '112',
              note: 'Werkt ook zonder simkaart of bereik van je eigen provider.'),
      ];
  }

  /// Lift staff and ticket offices of the area.
  static List<EmergencyNumber> liftsOf(List<EmergencyNumber> all) => [for (final e in all) if (e.isLift) e];
}
