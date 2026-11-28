import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../tracking/analysis/area_geo.dart';
import 'area_models.dart';
import 'area_store.dart';

/// Result of loading the area list: from the network, or the last saved copy.
class AreaIndexResult {
  const AreaIndexResult(this.index, {required this.fromCache});

  final AreaIndex index;

  /// True when the network failed and the saved copy was used (offline).
  final bool fromCache;
}

class AreaIndexNotConfigured implements Exception {
  const AreaIndexNotConfigured();

  @override
  String toString() => 'Geen gebiedenlijst ingesteld (AREAS_INDEX_URL in het env-bestand).';
}

class AreasRepository {
  AreasRepository({required this.store, required this.client, required this.indexUrl});

  final AreaStore store;
  final http.Client client;

  /// Null when AREAS_INDEX_URL is not set in the env file.
  final Uri? indexUrl;

  /// Fetches areas.json, falling back to the saved copy when offline.
  Future<AreaIndexResult> loadIndex() async {
    final indexUrl = this.indexUrl;
    if (indexUrl == null) throw const AreaIndexNotConfigured();
    try {
      final response = await client.get(indexUrl).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}', indexUrl);
      }
      final text = utf8.decode(response.bodyBytes);
      final index = AreaIndex.fromJson(jsonDecode(text) as Map<String, dynamic>, indexUrl);
      await store.writeIndexCache(text);
      return AreaIndexResult(index, fromCache: false);
    } catch (e) {
      final cached = await store.readIndexCache();
      if (cached == null) rethrow;
      final index = AreaIndex.fromJson(jsonDecode(cached) as Map<String, dynamic>, indexUrl);
      return AreaIndexResult(index, fromCache: true);
    }
  }

  Future<Map<String, InstalledArea>> installed() => store.installed();

  Future<InstalledArea> download(AreaInfo area,
          {ProgressCallback? onProgress, CancelToken? cancel}) =>
      store.install(area, client, onProgress: onProgress, cancel: cancel);

  Future<void> remove(String areaId) => store.remove(areaId);

  Future<String> style(InstalledArea area) => resolveStyle(store, area);

  /// Lifts, pistes and huts of a package, for the analysis.
  Future<AreaGeo> geo(InstalledArea area) async => AreaGeo.fromGeoJson(
        lifts: await store.readText(area, 'lifts.geojson'),
        pistes: await store.readText(area, 'pistes.geojson'),
        huts: await store.readText(area, 'huts.geojson'),
      );
}
