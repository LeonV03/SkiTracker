import 'package:flutter/foundation.dart';

import '../../data/areas/area_models.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';

enum AreaPhase { notDownloaded, downloading, ready, updateAvailable, failed }

/// What the areas screen shows for one area.
class AreaState {
  const AreaState({
    required this.info,
    required this.phase,
    this.installed,
    this.progress = 0,
    this.error,
  });

  final AreaInfo? info;
  final AreaPhase phase;
  final InstalledArea? installed;
  final double progress;
  final String? error;

  String get id => info?.id ?? installed!.id;

  String get name => info?.name ?? installed!.manifest.name;

  bool get canOpen => installed != null;
}

/// Holds the area list and download state. Plain ChangeNotifier: no extra packages.
class AreasController extends ChangeNotifier {
  AreasController(this.repository);

  final AreasRepository repository;

  List<AreaInfo> _index = const [];
  Map<String, InstalledArea> _installed = const {};
  final Map<String, double> _progress = {};
  final Map<String, CancelToken> _cancels = {};
  final Map<String, String> _errors = {};

  bool loading = false;
  bool offlineList = false;
  String? listError;

  bool get worksOffline => repository.store.worksOffline;

  List<AreaState> get areas {
    final seen = <String>{};
    final result = <AreaState>[];
    for (final info in _index) {
      seen.add(info.id);
      result.add(_stateFor(info.id, info));
    }
    // Downloaded areas that are no longer listed stay usable.
    for (final installed in _installed.values) {
      if (!seen.contains(installed.id)) result.add(_stateFor(installed.id, null));
    }
    return result;
  }

  AreaState _stateFor(String id, AreaInfo? info) {
    final installed = _installed[id];
    final AreaPhase phase;
    if (_progress.containsKey(id)) {
      phase = AreaPhase.downloading;
    } else if (_errors.containsKey(id)) {
      phase = AreaPhase.failed;
    } else if (installed == null) {
      phase = AreaPhase.notDownloaded;
    } else if (info != null && info.version > installed.version) {
      phase = AreaPhase.updateAvailable;
    } else {
      phase = AreaPhase.ready;
    }
    return AreaState(
      info: info,
      phase: phase,
      installed: installed,
      progress: _progress[id] ?? 0,
      error: _errors[id],
    );
  }

  /// First installed area, used to open straight on the map.
  InstalledArea? get firstInstalled => _installed.isEmpty ? null : _installed.values.first;

  Future<void> load() async {
    loading = true;
    listError = null;
    notifyListeners();
    try {
      _installed = await repository.installed();
      final result = await repository.loadIndex();
      _index = result.index.areas;
      offlineList = result.fromCache;
    } on AreaIndexNotConfigured catch (e) {
      listError = e.toString();
    } catch (e) {
      // No network and nothing saved yet: only downloaded areas can be shown.
      listError = 'Geen verbinding. Download een gebied thuis op wifi.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> download(AreaInfo info) async {
    if (_progress.containsKey(info.id)) return;
    final cancel = CancelToken();
    _cancels[info.id] = cancel;
    _errors.remove(info.id);
    _progress[info.id] = 0;
    notifyListeners();
    var lastNotified = 0.0;
    try {
      final installed = await repository.download(info, cancel: cancel, onProgress: (f) {
        _progress[info.id] = f;
        if (f - lastNotified >= 0.01 || f >= 1) {
          lastNotified = f;
          notifyListeners();
        }
      });
      _installed = {..._installed, info.id: installed};
    } on DownloadCancelled {
      // Stopped by the user: back to the previous state, no error.
    } on AreaPackageException catch (e) {
      _errors[info.id] = e.message;
    } catch (e) {
      _errors[info.id] = 'Download mislukt. Controleer je verbinding.';
    } finally {
      _progress.remove(info.id);
      _cancels.remove(info.id);
      notifyListeners();
    }
  }

  void cancel(String id) => _cancels[id]?.cancel();

  Future<void> remove(String id) async {
    await repository.remove(id);
    _installed = Map.of(_installed)..remove(id);
    notifyListeners();
  }
}
