import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Builds small but real area packages and a fake server for them.
class FakeAreaServer {
  FakeAreaServer();

  static final indexUrl = Uri.parse('http://test.local/areas/areas.json');

  final Map<String, Uint8List> files = {};
  int requests = 0;
  bool offline = false;

  /// Optional: called per chunk while streaming a zip (for cancel tests).
  void Function(int chunk)? onChunk;

  /// Adds `<id>-v<version>.zip` and an areas.json listing every added package.
  Uint8List addPackage({
    String id = 'test-area',
    String name = 'Testgebied',
    int version = 1,
    Map<String, String>? extraFiles,
    void Function(Map<String, dynamic> manifest)? tweakManifest,
    void Function(Archive archive)? tweakArchive,
    String? listedSha,
  }) {
    final content = <String, List<int>>{
      'style.json': utf8.encode(jsonEncode({
        'version': 8,
        'glyphs': '{{AREA_DIR}}/fonts/{fontstack}/{range}.pbf',
        'sources': {
          'basemap': {'type': 'vector', 'url': 'pmtiles://{{AREA_DIR}}/basemap.pmtiles'},
          'pistes': {'type': 'geojson', 'data': '{{AREA_DIR}}/pistes.geojson'},
        },
        'layers': [],
      })),
      'pistes.geojson': utf8.encode('{"type":"FeatureCollection","features":[]}'),
      // Random bytes do not compress, so the zip spans many 1 KB chunks.
      'basemap.pmtiles': List<int>.generate(20000, (_) => _random.nextInt(256)),
      'fonts/Noto Sans Regular/0-255.pbf': [1, 2, 3],
      ...?extraFiles?.map((k, v) => MapEntry(k, utf8.encode(v))),
    };
    final manifest = <String, dynamic>{
      'format': 1,
      'id': id,
      'name': name,
      'version': version,
      'bbox': [13.0, 47.0, 13.1, 47.1],
      'center': [13.05, 47.05],
      'attribution': '© OpenStreetMap · Protomaps · Mapterhorn',
      'style': {'file': 'style.json', 'area_dir_token': '{{AREA_DIR}}'},
      'files': [
        for (final e in content.entries)
          {'path': e.key, 'bytes': e.value.length, 'sha256': sha256.convert(e.value).toString()},
      ],
    };
    tweakManifest?.call(manifest);

    final archive = Archive()
      ..add(ArchiveFile.bytes('manifest.json', utf8.encode(jsonEncode(manifest))));
    for (final e in content.entries) {
      archive.add(ArchiveFile.bytes(e.key, e.value));
    }
    tweakArchive?.call(archive);
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));
    final zipName = '$id-v$version.zip';
    files['areas/$zipName'] = zip;

    _areas.removeWhere((a) => a['id'] == id);
    _areas.add({
      'id': id,
      'name': name,
      'region': 'Ski amadé',
      'places': ['Flachau'],
      'version': version,
      'bbox': [13.0, 47.0, 13.1, 47.1],
      'url': zipName,
      'size_mb': zip.length / 1e6,
      'sha256': listedSha ?? sha256.convert(zip).toString(),
    });
    files['areas/areas.json'] = utf8.encode(jsonEncode({'version': 1, 'areas': _areas}));
    return zip;
  }

  final List<Map<String, dynamic>> _areas = [];
  final _random = Random(42);

  http.Client client() => MockClient.streaming((request, _) async {
        requests++;
        if (offline) throw http.ClientException('offline', request.url);
        final key = request.url.path.substring(1);
        final body = files[key];
        if (body == null) {
          return http.StreamedResponse(Stream.value(utf8.encode('not found')), 404);
        }
        Stream<List<int>> chunks() async* {
          const size = 1024;
          for (var i = 0; i < body.length; i += size) {
            onChunk?.call(i ~/ size);
            yield body.sublist(i, (i + size).clamp(0, body.length));
          }
        }

        return http.StreamedResponse(chunks(), 200, contentLength: body.length);
      });
}
