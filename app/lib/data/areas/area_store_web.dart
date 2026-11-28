import 'dart:convert';

import 'package:http/http.dart' as http;

import 'area_models.dart';
import 'area_store.dart';

/// Web build (testing on the PC only): no file system, so a package is used
/// straight from the unpacked folder that `area-builder/serve.py` serves next
/// to the zip. Nothing works offline here.
class WebAreaStore implements AreaStore {
  WebAreaStore(this._client);

  final http.Client _client;
  final Map<String, InstalledArea> _installed = {};
  String? _indexCache;

  @override
  bool get worksOffline => false;

  @override
  Future<String?> readIndexCache() async => _indexCache;

  @override
  Future<void> writeIndexCache(String json) async => _indexCache = json;

  @override
  Future<Map<String, InstalledArea>> installed() async => Map.of(_installed);

  /// `…/snow-space-salzburg-v1.zip` → `…/snow-space-salzburg-v1/`
  static Uri unpackedFolder(AreaInfo area) {
    final zip = area.zipUrl.toString();
    final folder = zip.endsWith('.zip') ? zip.substring(0, zip.length - 4) : zip;
    return Uri.parse('$folder/');
  }

  @override
  Future<InstalledArea> install(
    AreaInfo area,
    http.Client client, {
    ProgressCallback? onProgress,
    CancelToken? cancel,
  }) async {
    final base = unpackedFolder(area);
    onProgress?.call(0.1);
    final response = await client.get(base.resolve('manifest.json'));
    cancel?.throwIfCancelled();
    if (response.statusCode != 200) {
      throw AreaPackageException(
          'Uitgepakt pakket niet gevonden op $base (HTTP ${response.statusCode}). '
          'Start area-builder/serve.py.');
    }
    final manifest = AreaManifest.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    if (manifest.id != area.id || manifest.version != area.version) {
      throw const AreaPackageException('Pakket hoort niet bij dit gebied.');
    }
    onProgress?.call(1);
    return _installed[area.id] =
        InstalledArea(folderName: area.folderName, manifest: manifest, baseUri: base);
  }

  @override
  Future<void> remove(String areaId) async => _installed.remove(areaId);

  @override
  Future<String> readText(InstalledArea area, String path) async {
    final response = await _client.get(area.baseUri.resolve(path));
    if (response.statusCode != 200) {
      throw AreaPackageException('Kon $path niet laden (HTTP ${response.statusCode}).');
    }
    return utf8.decode(response.bodyBytes);
  }
}
