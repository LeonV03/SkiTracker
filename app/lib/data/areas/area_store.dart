import 'dart:convert';

import 'package:http/http.dart' as http;

import 'area_models.dart';

/// A package that is ready to use on this device.
class InstalledArea {
  const InstalledArea({
    required this.folderName,
    required this.manifest,
    required this.baseUri,
  });

  final String folderName;
  final AreaManifest manifest;

  /// Folder of the unpacked package: `file:///…` on a phone, `http://…` on web.
  final Uri baseUri;

  String get id => manifest.id;
  int get version => manifest.version;
}

/// Thrown when a download is stopped by the user.
class DownloadCancelled implements Exception {
  const DownloadCancelled();

  @override
  String toString() => 'Download gestopt';
}

/// Thrown when a package is broken or does not match areas.json / its manifest.
class AreaPackageException implements Exception {
  const AreaPackageException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;

  void throwIfCancelled() {
    if (_cancelled) throw const DownloadCancelled();
  }
}

typedef ProgressCallback = void Function(double fraction);

/// Where area packages live. Phones keep real files (offline); the web build
/// only points at a package served unpacked by `area-builder/serve.py`.
abstract interface class AreaStore {
  /// True when installed packages work without a network connection.
  bool get worksOffline;

  Future<String?> readIndexCache();

  Future<void> writeIndexCache(String json);

  /// Installed packages by area id (newest version only).
  Future<Map<String, InstalledArea>> installed();

  Future<InstalledArea> install(
    AreaInfo area,
    http.Client client, {
    ProgressCallback? onProgress,
    CancelToken? cancel,
  });

  Future<void> remove(String areaId);

  /// Reads a text file from the package (style.json, *.geojson).
  Future<String> readText(InstalledArea area, String path);
}

/// Replaces the area-dir token in style.json and inlines the GeoJSON sources.
///
/// GeoJSON is inlined so the style does not depend on `file://` loading for
/// `geojson` sources, which differs between MapLibre Native and GL JS.
Future<String> resolveStyle(AreaStore store, InstalledArea area) async {
  final token = area.manifest.areaDirToken;
  final raw = await store.readText(area, 'style.json');
  final base = area.baseUri.toString().replaceAll(RegExp(r'/$'), '');
  final style = jsonDecode(raw.replaceAll(token, base)) as Map<String, dynamic>;

  final sources = style['sources'] as Map<String, dynamic>;
  for (final source in sources.values.cast<Map<String, dynamic>>()) {
    if (source['type'] == 'geojson' && source['data'] is String) {
      final url = source['data'] as String;
      final name = url.substring(url.lastIndexOf('/') + 1);
      source['data'] = jsonDecode(await store.readText(area, name));
    }
  }
  return jsonEncode(style);
}
