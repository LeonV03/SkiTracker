import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'area_models.dart';
import 'area_store.dart';

/// Packages as real files under `<root>/areas/<id>-v<version>/`. Works offline.
class IoAreaStore implements AreaStore {
  IoAreaStore(this.root);

  /// App support directory (or a temp dir in tests).
  final Directory root;

  Directory get _areasDir => Directory(p.join(root.path, 'areas'));

  File get _indexCache => File(p.join(root.path, 'areas.json'));

  @override
  bool get worksOffline => true;

  @override
  Future<String?> readIndexCache() async =>
      await _indexCache.exists() ? _indexCache.readAsString() : null;

  @override
  Future<void> writeIndexCache(String json) async {
    await root.create(recursive: true);
    final tmp = File('${_indexCache.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(_indexCache.path);
  }

  @override
  Future<Map<String, InstalledArea>> installed() async {
    final result = <String, InstalledArea>{};
    if (!await _areasDir.exists()) return result;
    await for (final entity in _areasDir.list()) {
      if (entity is! Directory || p.basename(entity.path).startsWith('.')) continue;
      final manifestFile = File(p.join(entity.path, 'manifest.json'));
      if (!await manifestFile.exists()) continue;
      try {
        final manifest = AreaManifest.fromJson(
            jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>);
        final current = result[manifest.id];
        if (current == null || current.version < manifest.version) {
          result[manifest.id] = InstalledArea(
            folderName: p.basename(entity.path),
            manifest: manifest,
            baseUri: Uri.directory(entity.path),
          );
        }
      } on FormatException {
        // A broken folder is ignored; a new download replaces it.
      }
    }
    return result;
  }

  @override
  Future<InstalledArea> install(
    AreaInfo area,
    http.Client client, {
    ProgressCallback? onProgress,
    CancelToken? cancel,
  }) async {
    await _areasDir.create(recursive: true);
    final part = File(p.join(_areasDir.path, '.${area.folderName}.zip.part'));
    final staging = Directory(p.join(_areasDir.path, '.${area.folderName}.staging'));
    try {
      final digest = await _download(area, client, part, onProgress, cancel);
      if (area.sha256 != null && digest != area.sha256) {
        throw const AreaPackageException('De download is beschadigd. Probeer het opnieuw.');
      }
      cancel?.throwIfCancelled();

      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create();
      await _extract(part, staging);
      final manifest = await _verify(staging, area);

      final target = Directory(p.join(_areasDir.path, area.folderName));
      if (await target.exists()) await target.delete(recursive: true);
      await staging.rename(target.path);
      await _removeOtherVersions(area.id, keep: area.folderName);
      return InstalledArea(
        folderName: area.folderName,
        manifest: manifest,
        baseUri: Uri.directory(target.path),
      );
    } finally {
      if (await part.exists()) await part.delete();
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }

  Future<String> _download(AreaInfo area, http.Client client, File part,
      ProgressCallback? onProgress, CancelToken? cancel) async {
    final response = await client.send(http.Request('GET', area.zipUrl));
    if (response.statusCode != 200) {
      throw AreaPackageException('Download mislukt (HTTP ${response.statusCode}).');
    }
    final total = response.contentLength ?? (area.sizeMb * 1000000).round();
    final sink = part.openWrite();
    final hashOut = _DigestSink();
    final hasher = sha256.startChunkedConversion(hashOut);
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        cancel?.throwIfCancelled();
        sink.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call((received / total).clamp(0.0, 1.0));
      }
    } finally {
      await sink.close();
    }
    hasher.close();
    onProgress?.call(1);
    return hashOut.value.toString();
  }

  Future<void> _extract(File zip, Directory dest) async {
    final input = InputFileStream(zip.path);
    try {
      final archive = ZipDecoder().decodeStream(input);
      final destPath = p.canonicalize(dest.path);
      for (final entry in archive) {
        final outPath = p.canonicalize(p.join(destPath, entry.name));
        // Zip-slip guard: every entry must stay inside the destination folder.
        if (!p.isWithin(destPath, outPath)) {
          throw AreaPackageException('Ongeldig bestand in pakket: ${entry.name}');
        }
        if (!entry.isFile) {
          await Directory(outPath).create(recursive: true);
          continue;
        }
        await Directory(p.dirname(outPath)).create(recursive: true);
        final out = OutputFileStream(outPath);
        entry.writeContent(out);
        await out.close();
      }
    } finally {
      await input.close();
    }
  }

  Future<AreaManifest> _verify(Directory dir, AreaInfo area) async {
    final manifestFile = File(p.join(dir.path, 'manifest.json'));
    if (!await manifestFile.exists()) {
      throw const AreaPackageException('Pakket mist manifest.json.');
    }
    final AreaManifest manifest;
    try {
      manifest = AreaManifest.fromJson(
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>);
    } on FormatException catch (e) {
      throw AreaPackageException('manifest.json is ongeldig: ${e.message}');
    }
    if (manifest.id != area.id || manifest.version != area.version) {
      throw const AreaPackageException('Pakket hoort niet bij dit gebied.');
    }
    for (final f in manifest.files) {
      final file = File(p.join(dir.path, f.path));
      if (!p.isWithin(dir.path, file.path) || !await file.exists()) {
        throw AreaPackageException('Bestand ontbreekt in pakket: ${f.path}');
      }
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString() != f.sha256) {
        throw AreaPackageException('Bestand beschadigd: ${f.path}');
      }
    }
    return manifest;
  }

  Future<void> _removeOtherVersions(String id, {required String keep}) async {
    await for (final entity in _areasDir.list()) {
      final name = p.basename(entity.path);
      if (entity is Directory && name != keep && name.startsWith('$id-v')) {
        await entity.delete(recursive: true);
      }
    }
  }

  @override
  Future<void> remove(String areaId) async {
    if (!await _areasDir.exists()) return;
    await for (final entity in _areasDir.list()) {
      if (entity is Directory && p.basename(entity.path).startsWith('$areaId-v')) {
        await entity.delete(recursive: true);
      }
    }
  }

  @override
  Future<String> readText(InstalledArea area, String path) {
    final file = File(p.join(_areasDir.path, area.folderName, path));
    return file.readAsString();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
