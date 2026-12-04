part of '../main.dart';

/// On-disk cache for Drive tracks.
///
/// The whole point is that a track played twice moves zero bytes, so the radio
/// can idle during background playback. Playback prefers a cached file and
/// falls back to the streaming [DriveAudioSource] only when nothing is cached.
class TrackAudioCache {
  TrackAudioCache._();
  static final TrackAudioCache instance = TrackAudioCache._();

  static const int maxCacheFileBytes = 80 * 1024 * 1024;
  static const int maxCacheTotalBytes = 1500 * 1024 * 1024;

  final Set<String> _inFlight = <String>{};
  Directory? _dir;
  bool _pruning = false;

  Future<Directory> _cacheDir() async {
    final existing = _dir;
    if (existing != null) return existing;
    final base = await getApplicationCacheDirectory();
    final dir = Directory('${base.path}/audio_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    _dir = dir;
    return dir;
  }

  String _keyFor(drive.File file) {
    final id = DriveUtils.effectiveId(file) ?? '';
    final size = int.tryParse(file.size ?? '') ?? 0;
    return '${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}_$size';
  }

  String _extensionFor(drive.File file) {
    final name = (file.name ?? '').toLowerCase();
    final dot = name.lastIndexOf('.');
    if (dot < 0) return '.audio';
    final ext = name.substring(dot);
    if (ext.length < 2 || ext.length > 6) return '.audio';
    if (!RegExp(r'^\.[a-z0-9]+$').hasMatch(ext)) return '.audio';
    return ext;
  }

  Future<File> _fileFor(drive.File file) async {
    final dir = await _cacheDir();
    return File('${dir.path}/${_keyFor(file)}${_extensionFor(file)}');
  }

  Future<File?> cachedFile(drive.File file) async {
    if (DriveUtils.isLocalFile(file)) return null;
    try {
      final target = await _fileFor(file);
      if (!await target.exists()) return null;
      if (await target.length() <= 0) {
        await target.delete();
        return null;
      }
      return target;
    } catch (_) {
      return null;
    }
  }

  /// Waits up to [budget] for a download so even the first play is local.
  Future<File?> ensureCurrent(drive.File file, String token,
      {Duration budget = const Duration(milliseconds: 2500)}) async {
    if (DriveUtils.isLocalFile(file) || token.isEmpty) return null;
    final hit = await cachedFile(file);
    if (hit != null) return hit;
    final pending = _download(file, token);
    try {
      return await pending.timeout(budget);
    } on TimeoutException {
      unawaited(pending.then<void>((_) {}, onError: (Object _, StackTrace __) {}));
      return null;
    }
  }

  /// Downloads a track and keeps it on disk until the user removes it.
  /// Files pinned here are skipped by the cache pruner.
  static final Set<String> pinnedNames = <String>{};

  Future<File?> downloadForOffline(drive.File file, String token) async {
    if (token.isEmpty) return null;
    if (DriveUtils.isLocalFile(file)) return null;
    final hit = await cachedFile(file);
    if (hit != null) {
      pinnedNames.add(hit.uri.pathSegments.last);
      return hit;
    }
    final result = await _download(file, token);
    if (result != null) pinnedNames.add(result.uri.pathSegments.last);
    return result;
  }

  Future<bool> removeCached(drive.File file) async {
    try {
      final target = await _fileFor(file);
      pinnedNames.remove(target.uri.pathSegments.last);
      if (await target.exists()) await target.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> prefetchNext(List<drive.File> queue, int index, String token) async {
    if (token.isEmpty) return;
    final nextIndex = index + 1;
    if (nextIndex < 0 || nextIndex >= queue.length) return;
    final next = queue[nextIndex];
    if (DriveUtils.isLocalFile(next)) return;
    try {
      if (await cachedFile(next) != null) return;
      if (await _download(next, token) != null) {
        debugPrint('TrackCache ready ${next.name}');
        unawaited(_pruneIfNeeded());
      }
    } catch (e) {
      debugPrint('TrackCache prefetch failed: $e');
    }
  }

  Future<File?> _download(drive.File file, String token) async {
    final id = DriveUtils.effectiveId(file);
    if (id == null || id.isEmpty) return null;
    final declaredSize = int.tryParse(file.size ?? '');
    if (declaredSize != null && declaredSize > maxCacheFileBytes) return null;

    final key = _keyFor(file);
    if (!_inFlight.add(key)) return null;

    final target = await _fileFor(file);
    final temp = File('${target.path}.part');
    http.Client? client;
    try {
      if (await target.exists()) return target;
      client = http.Client();
      final uri = Uri.parse('https://www.googleapis.com/drive/v3/files/$id?alt=media');
      final request = http.Request('GET', uri)
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['User-Agent'] = 'InfameApp/1.0'
        ..followRedirects = false;

      var response = await client.send(request);
      if (response.isRedirect && response.headers.containsKey('location')) {
        response = await client
            .send(http.Request('GET', Uri.parse(response.headers['location']!)));
      }
      if (response.statusCode != 200) return null;

      final sink = temp.openWrite();
      try {
        await sink.addStream(response.stream);
      } finally {
        await sink.close();
      }
      if (await temp.length() <= 0) {
        await temp.delete();
        return null;
      }
      await temp.rename(target.path);
      return target;
    } catch (e) {
      debugPrint('TrackCache download failed for $id: $e');
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
      return null;
    } finally {
      client?.close();
      _inFlight.remove(key);
    }
  }

  Future<void> _pruneIfNeeded() async {
    if (_pruning) return;
    _pruning = true;
    try {
      final dir = await _cacheDir();
      final entries = <File>[];
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.part')) {
          try {
            if (DateTime.now()
                    .difference((await entity.stat()).modified)
                    .inHours >=
                1) {
              await entity.delete();
            }
          } catch (_) {}
          continue;
        }
        try {
          total += await entity.length();
          entries.add(entity);
        } catch (_) {}
      }
      if (total <= maxCacheTotalBytes || entries.isEmpty) return;
      entries.sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
      for (final file in entries) {
        if (total <= maxCacheTotalBytes) break;
        // Never evict a track the user downloaded for offline listening.
        if (pinnedNames.contains(file.uri.pathSegments.last)) continue;
        try {
          final s = await file.length();
          await file.delete();
          total -= s;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('TrackCache prune failed: $e');
    } finally {
      _pruning = false;
    }
  }
}
