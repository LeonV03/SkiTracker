import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skitracker/data/areas/area_store_io.dart';
import 'package:skitracker/data/areas/areas_repository.dart';

/// Installs the package that `area-builder/build_area.py` made, if it exists.
void main() {
  final output = Directory('../area-builder/output');
  final index = File('${output.path}/areas.json');

  test('real package from area-builder installs and resolves', () async {
    final tmp = await Directory.systemTemp.createTemp('skitracker_real_');
    addTearDown(() => tmp.delete(recursive: true));
    final client = MockClient.streaming((request, _) async {
      final file = File('${output.path}/${request.url.pathSegments.last}');
      if (!file.existsSync()) return http.StreamedResponse(const Stream.empty(), 404);
      return http.StreamedResponse(file.openRead(), 200, contentLength: file.lengthSync());
    });
    final repo = AreasRepository(
      store: IoAreaStore(tmp),
      client: client,
      indexUrl: Uri.parse('http://localhost:8000/areas.json'),
    );

    final area = (await repo.loadIndex()).index.areas.firstWhere((a) => a.id == 'snow-space-salzburg');
    final installed = await repo.download(area);
    expect(installed.manifest.attribution, contains('OpenStreetMap'));
    expect(installed.manifest.attribution, contains('Mapterhorn'));

    final style = jsonDecode(await repo.style(installed)) as Map<String, dynamic>;
    final sources = style['sources'] as Map<String, dynamic>;
    expect(sources['basemap']['url'], startsWith('pmtiles://file:///'));
    expect(sources['terrain']['encoding'], 'terrarium');
    final lifts = sources['lifts']['data'] as Map<String, dynamic>;
    expect((lifts['features'] as List).length, greaterThan(40));
    expect(jsonEncode(style), isNot(contains('{{AREA_DIR}}')));
  }, skip: index.existsSync() ? false : 'draai eerst area-builder/build_area.py');
}
