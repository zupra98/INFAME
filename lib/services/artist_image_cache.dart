part of '../main.dart';

/// Bounded on-disk cache for artist photos.
///
/// Deezer serves 500 px press photos (~40 KB each), so a whole library of a few
/// hundred artists is only a handful of megabytes. Keeping them on disk means
/// the Artists screen is instant after a restart instead of re-downloading
/// every avatar, and the cap keeps a pathological library in check.
class ArtistPhotoStore {
  ArtistPhotoStore._();

  static final ArtistPhotoStore instance = ArtistPhotoStore._();

  /// Hard cap for the photo folder; oldest files are dropped first.
  static const int maxCacheBytes = 16 * 1024 * 1024;

  static const String _folderName = 'artist_photos';

  Directory? _directory;
  Future<Directory?>? _directoryFuture;
  bool _pruning = false;

  Future<Directory?> _dir() {
    final existing = _directory;
    if (existing != null) return Future<Directory?>.value(existing);
    return _directoryFuture ??= _resolveDir();
  }

  Future<Directory?> _resolveDir() async {
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}$_folderName');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _directory = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  String _fileStem(String cacheKey) {
    final slug = cacheKey
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final trimmed = slug.length > 48 ? slug.substring(0, 48) : slug;
    final hash = cacheKey.hashCode.toUnsigned(32).toRadixString(16);
    return trimmed.isEmpty ? 'artist_$hash' : '${trimmed}_$hash';
  }

  File _fileFor(Directory dir, String cacheKey) =>
      File('${dir.path}${Platform.pathSeparator}${_fileStem(cacheKey)}.jpg');

  /// Returns a `file://` URL for a cached photo, or null when there is none.
  Future<String?> getPath(String cacheKey) async {
    try {
      final dir = await _dir();
      if (dir == null) return null;
      final file = _fileFor(dir, cacheKey);
      if (!await file.exists()) return null;
      if (await file.length() == 0) {
        await file.delete();
        return null;
      }
      return 'file://${file.path}';
    } catch (_) {
      return null;
    }
  }

  /// Stores [bytes] and returns its `file://` URL, or null when unavailable.
  Future<String?> put(String cacheKey, Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    try {
      final dir = await _dir();
      if (dir == null) return null;
      final file = _fileFor(dir, cacheKey);
      await file.writeAsBytes(bytes, flush: true);
      unawaited(_enforceBudget());
      return 'file://${file.path}';
    } catch (_) {
      return null;
    }
  }

  Future<void> _enforceBudget() async {
    if (_pruning) return;
    _pruning = true;
    try {
      final dir = await _dir();
      if (dir == null) return;

      final entries = <({File file, int size, int modified})>[];
      var total = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        try {
          final stat = await entity.stat();
          total += stat.size;
          entries.add((
            file: entity,
            size: stat.size,
            modified: stat.modified.millisecondsSinceEpoch,
          ));
        } catch (_) {}
      }
      if (total <= maxCacheBytes) return;

      entries.sort((a, b) => a.modified.compareTo(b.modified));
      var remaining = total;
      for (final entry in entries) {
        if (remaining <= maxCacheBytes) break;
        try {
          await entry.file.delete();
          remaining -= entry.size;
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      _pruning = false;
    }
  }

  Future<void> clear() async {
    try {
      final dir = await _dir();
      if (dir == null) return;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        try {
          await entity.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }
}
