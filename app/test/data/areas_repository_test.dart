import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/areas/area_models.dart';
import 'package:skitracker/data/areas/area_store.dart';
import 'package:skitracker/data/areas/area_store_io.dart';
import 'package:skitracker/data/areas/area_store_web.dart';
import 'package:skitracker/data/areas/areas_repository.dart';

import 'area_package_fixture.dart';

void main() {
  late Directory tmp;
  late FakeAreaServer server;
  late AreasRepository repo;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('skitracker_test_');
    server = FakeAreaServer();
    repo = AreasRepository(
      store: IoAreaStore(tmp),
      client: server.client(),
      indexUrl: FakeAreaServer.indexUrl,
    );
  });

  tearDown(() async => tmp.delete(recursive: true));

  Future<AreaInfo> firstArea() async => (await repo.loadIndex()).index.areas.single;

  List<String> leftovers() => Directory('${tmp.path}/areas')
      .listSync()
      .map((e) => e.path.split(Platform.pathSeparator).last)
      .where((n) => n.startsWith('.'))
      .toList();

  test('index: zip url is resolved relative to areas.json', () async {
    server.addPackage();
    final area = await firstArea();
    expect(area.zipUrl.toString(), 'http://test.local/areas/test-area-v1.zip');
    expect(area.folderName, 'test-area-v1');
  });

  test('index: offline falls back to the saved copy', () async {
    server.addPackage();
    await repo.loadIndex();
    server.offline = true;
    final result = await repo.loadIndex();
    expect(result.fromCache, isTrue);
    expect(result.index.areas.single.id, 'test-area');
  });

  test('index: offline without saved copy fails', () async {
    server.offline = true;
    expect(repo.loadIndex(), throwsA(anything));
  });

  test('download installs, verifies and reports progress', () async {
    server.addPackage();
    final area = await firstArea();
    final progress = <double>[];
    final installed = await repo.download(area, onProgress: progress.add);

    expect(installed.id, 'test-area');
    expect(progress.last, 1.0);
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
    }
    expect(File('${tmp.path}/areas/test-area-v1/basemap.pmtiles').existsSync(), isTrue);
    expect(File('${tmp.path}/areas/test-area-v1/fonts/Noto Sans Regular/0-255.pbf').existsSync(),
        isTrue);
    expect((await repo.installed()).keys, ['test-area']);
    expect(leftovers(), isEmpty);
  });

  test('installed packages are found again after a restart', () async {
    server.addPackage();
    await repo.download(await firstArea());
    final fresh = IoAreaStore(tmp);
    final again = await fresh.installed();
    expect(again['test-area']!.manifest.name, 'Testgebied');
  });

  test('style: token replaced by local folder, geojson inlined', () async {
    server.addPackage();
    final installed = await repo.download(await firstArea());
    final style = jsonDecode(await repo.style(installed)) as Map<String, dynamic>;
    final base = installed.baseUri.toString().replaceAll(RegExp(r'/$'), '');
    expect(base, startsWith('file:///'));
    expect(style['glyphs'], '$base/fonts/{fontstack}/{range}.pbf');
    expect(style['sources']['basemap']['url'], 'pmtiles://$base/basemap.pmtiles');
    expect(style['sources']['pistes']['data'], {'type': 'FeatureCollection', 'features': []});
    expect(jsonEncode(style), isNot(contains('{{AREA_DIR}}')));
  });

  test('wrong zip hash: rejected, nothing installed, no leftovers', () async {
    server.addPackage(listedSha: '0' * 64);
    final area = await firstArea();
    await expectLater(repo.download(area), throwsA(isA<AreaPackageException>()));
    expect(await repo.installed(), isEmpty);
    expect(leftovers(), isEmpty);
  });

  test('file that does not match the manifest is rejected', () async {
    server.addPackage(tweakManifest: (m) {
      (m['files'] as List).first['sha256'] = 'f' * 64;
    });
    await expectLater(repo.download(await firstArea()),
        throwsA(isA<AreaPackageException>().having((e) => e.message, 'message', contains('beschadigd'))));
    expect(await repo.installed(), isEmpty);
  });

  test('zip-slip entry is rejected', () async {
    server.addPackage(tweakArchive: (a) => a.add(ArchiveFile.bytes('../evil.txt', [1])));
    await expectLater(repo.download(await firstArea()), throwsA(isA<AreaPackageException>()));
    expect(File('${tmp.path}/evil.txt').existsSync(), isFalse);
    expect(File('${tmp.path}/areas/evil.txt').existsSync(), isFalse);
  });

  test('package for another area is rejected', () async {
    server.addPackage(tweakManifest: (m) => m['id'] = 'other');
    await expectLater(repo.download(await firstArea()), throwsA(isA<AreaPackageException>()));
  });

  test('cancel stops the download and cleans up', () async {
    server.addPackage();
    final area = await firstArea();
    final cancel = CancelToken();
    server.onChunk = (i) {
      if (i == 2) cancel.cancel();
    };
    await expectLater(repo.download(area, cancel: cancel), throwsA(isA<DownloadCancelled>()));
    expect(await repo.installed(), isEmpty);
    expect(leftovers(), isEmpty);
  });

  test('a new version replaces the old one', () async {
    server.addPackage(version: 1);
    await repo.download(await firstArea());
    server.addPackage(version: 2);
    final v2 = await firstArea();
    expect(v2.version, 2);
    await repo.download(v2);
    final dirs = Directory('${tmp.path}/areas').listSync().map((e) => e.path.split(Platform.pathSeparator).last);
    expect(dirs, ['test-area-v2']);
    expect((await repo.installed())['test-area']!.version, 2);
  });

  test('remove deletes the package', () async {
    server.addPackage();
    await repo.download(await firstArea());
    await repo.remove('test-area');
    expect(await repo.installed(), isEmpty);
  });

  test('web store points at the unpacked folder next to the zip', () {
    final info = AreaInfo.fromJson({
      'id': 'x', 'name': 'X', 'version': 1, 'bbox': [0, 0, 1, 1], 'url': 'x-v1.zip',
    }, Uri.parse('http://localhost:8000/areas.json'));
    expect(WebAreaStore.unpackedFolder(info).toString(), 'http://localhost:8000/x-v1/');
  });
}
