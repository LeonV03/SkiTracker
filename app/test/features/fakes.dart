import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skitracker/data/areas/area_models.dart';
import 'package:skitracker/data/areas/area_store.dart';
import 'package:skitracker/data/areas/areas_repository.dart';
import 'package:skitracker/features/areas/areas_controller.dart';

final indexUrl = Uri.parse('http://test.local/areas.json');

Map<String, dynamic> areaJson(String id, String name, {int version = 1}) => {
      'id': id,
      'name': name,
      'region': 'Ski amadé',
      'places': ['Flachau', 'Wagrain'],
      'version': version,
      'bbox': [13.18, 47.27, 13.41, 47.38],
      'url': '$id-v$version.zip',
      'size_mb': 12.1,
    };

AreaManifest manifestFor(String id, String name, int version) => AreaManifest.fromJson({
      'format': 1,
      'id': id,
      'name': name,
      'version': version,
      'bbox': [13.18, 47.27, 13.41, 47.38],
      'center': [13.29, 47.32],
      'attribution': '© OpenStreetMap · Protomaps · Mapterhorn',
      'files': [],
    });

/// In-memory store whose installs can be held open to show progress.
class FakeAreaStore implements AreaStore {
  final Map<String, InstalledArea> areas = {};
  Completer<void>? hold;
  String? failWith;

  @override
  bool get worksOffline => true;

  @override
  Future<String?> readIndexCache() async => null;

  @override
  Future<void> writeIndexCache(String json) async {}

  @override
  Future<Map<String, InstalledArea>> installed() async => Map.of(areas);

  @override
  Future<InstalledArea> install(AreaInfo area, http.Client client,
      {ProgressCallback? onProgress, CancelToken? cancel}) async {
    onProgress?.call(0.42);
    if (hold != null) await hold!.future;
    cancel?.throwIfCancelled();
    if (failWith != null) throw AreaPackageException(failWith!);
    onProgress?.call(1);
    return areas[area.id] = InstalledArea(
      folderName: area.folderName,
      manifest: manifestFor(area.id, area.name, area.version),
      baseUri: Uri.parse('file:///fake/${area.folderName}/'),
    );
  }

  @override
  Future<void> remove(String areaId) async => areas.remove(areaId);

  @override
  Future<String> readText(InstalledArea area, String path) async => '{}';
}

AreasController controllerWith(FakeAreaStore store, List<Map<String, dynamic>> areas) {
  // UTF-8 bytes like the real server (http.Response(String) would use Latin-1).
  final client = MockClient((_) async => http.Response.bytes(
      utf8.encode(jsonEncode({'version': 1, 'areas': areas})), 200,
      headers: {'content-type': 'application/json; charset=utf-8'}));
  return AreasController(AreasRepository(store: store, client: client, indexUrl: indexUrl));
}

void install(FakeAreaStore store, String id, String name, {int version = 1}) {
  store.areas[id] = InstalledArea(
    folderName: '$id-v$version',
    manifest: manifestFor(id, name, version),
    baseUri: Uri.parse('file:///fake/$id-v$version/'),
  );
}
