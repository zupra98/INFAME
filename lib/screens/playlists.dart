part of '../main.dart';

// ─── Playlists (local) ───────────────────────────────────────────────────────
// Playlists are local-only: they live in SharedPreferences next to liked
// tracks. Drive is read-only in this app (`driveReadonlyScope`), so syncing
// them would need a new scope and a re-consent screen first.
// The live screen state, so plain track rows can reach playlist and offline
// actions. Set once in initState.
_MainScreenState? _appState;

const _playlistsPrefsKey = 'infame_playlists_v1';
const _offlineTracksPrefsKey = 'infame_offline_tracks_v1';

class Playlist {
  final String id;
  String name;
  final List<Map<String, String>> tracks;

  Playlist({
    required this.id,
    required this.name,
    required this.tracks,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tracks': tracks,
      };

  static Playlist? fromJson(Map<String, dynamic> map) {
    final id = (map['id'] ?? '').toString();
    final name = (map['name'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final rawTracks = map['tracks'];
    final tracks = <Map<String, String>>[];
    if (rawTracks is List) {
      for (final entry in rawTracks) {
        if (entry is! Map) continue;
        final track = <String, String>{};
        entry.forEach((key, value) {
          track[key.toString()] = value == null ? '' : value.toString();
        });
        if ((track['key'] ?? '').isNotEmpty) tracks.add(track);
      }
    }
    return Playlist(id: id, name: name.isEmpty ? 'Playlist' : name, tracks: tracks);
  }
}

extension _PlaylistActions on _MainScreenState {
  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_playlistsPrefsKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = json.decode(raw);
      if (decoded is! List) return;
      final loaded = <Playlist>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final playlist = Playlist.fromJson(Map<String, dynamic>.from(entry));
        if (playlist != null) loaded.add(playlist);
      }
      if (!mounted) return;
       _appSetState(() => _playlists = loaded);
    } catch (_) {}
  }

  Future<void> _savePlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _playlistsPrefsKey,
        json.encode(_playlists.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _loadOfflineTracks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored =
          prefs.getStringList(_offlineTracksPrefsKey) ?? const <String>[];
      final next = stored.toSet();
      OfflineDownloads.instance.keys.value = next;
      if (!mounted) return;
       _appSetState(() => _offlineTrackKeys = next);
    } catch (_) {}
  }

  Future<void> _saveOfflineTracks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          _offlineTracksPrefsKey, _offlineTrackKeys.toList()..sort());
    } catch (_) {}
  }

  Map<String, String> _playlistTrackEntry(drive.File file) => {
        'key': _trackKey(file),
        'id': DriveUtils.effectiveId(file) ?? '',
        'name': file.name ?? '',
        'size': file.size ?? '',
        'mime': file.mimeType ?? '',
      };

  List<drive.File> _playlistFiles(Playlist playlist) {
    final seen = <String>{};
    final files = <drive.File>[];
    for (final entry in playlist.tracks) {
      final key = entry['key'] ?? '';
      final id = entry['id'] ?? '';
      if (key.isEmpty || id.isEmpty || !seen.add(key)) continue;
      files.add(drive.File(
        id: id,
        name: entry['name'] ?? '',
        size: entry['size'] ?? '',
        mimeType: entry['mime'] ?? '',
      ));
    }
    return files;
  }

  Future<void> _playPlaylist(Playlist playlist) async {
    final tracks = _playlistFiles(playlist);
    if (tracks.isEmpty) {
      _showError('That playlist is empty.');
      return;
    }
    await _playSong(
      tracks.first,
      queue: tracks,
      idx: 0,
      coverUrl: _nowPlaying.currentCoverUrl,
      colors: _nowPlaying.dynamicColors,
    );
  }

  Future<String?> _promptPlaylistName({String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _bg,
        title: Text(
          initial.isEmpty ? 'New playlist' : 'Rename playlist',
          style: _interStyle(fontWeight: FontWeight.w900),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: _interStyle(fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            hintText: 'Playlist name',
            hintStyle: _interStyle(color: _textSub, fontWeight: FontWeight.w600),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('Cancel',
                style: _interStyle(color: _textSub, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text('Save',
                style: _interStyle(
                    color: _pink, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = (name ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Playlists live in the Library now, behind this shortcut card.
  Future<void> _openPlaylistsPage() async {
    if (!mounted) return;
    final background = _isDarkMode ? _darkBg : _lightBg;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _LibrarySectionPage(
          listenable: _libraryUiVersion,
          background: background,
          builder: _buildPlaylistsView,
        ),
      ),
    );
  }

  Widget _buildPlaylistsView() {
    final background = _isDarkMode ? _darkBg : _lightBg;
    final primary = _isDarkMode ? _textPri : _lightText;
    final secondary = _isDarkMode ? _textSub : _lightSubtext;
    return Container(
      color: background,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(10, 28, 14, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.arrow_back_rounded, color: primary),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Playlists',
                      style: _interStyle(
                        color: primary,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => unawaited(_createPlaylist()),
                    icon: Icon(Icons.add_rounded, color: primary),
                  ),
                ],
              ),
            ),
          ),
          if (_playlists.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Text(
                  'No playlists yet. Use the ⋮ menu on any song and pick '
                  '"Add to playlist" to start one.',
                  style: _interStyle(
                    color: secondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final playlist = _playlists[i];
                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 24),
                    leading: Icon(Icons.queue_music_rounded, color: primary),
                    title: Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _interStyle(
                          color: primary, fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${playlist.tracks.length} songs',
                      style: _interStyle(
                          color: secondary, fontWeight: FontWeight.w600),
                    ),
                    onTap: () => unawaited(_playPlaylist(playlist)),
                    onLongPress: () => unawaited(_confirmDeletePlaylist(playlist)),
                  );
                },
                childCount: _playlists.length,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Future<Playlist?> _createPlaylist({List<drive.File> initial = const []}) async {
    final name = await _promptPlaylistName();
    if (name == null) return null;
    final playlist = Playlist(
      id: 'pl_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      tracks: initial.map(_playlistTrackEntry).toList(),
    );
     _appSetState(() => _playlists = [..._playlists, playlist]);
    _libraryUiVersion.value++;
    await _savePlaylists();
    return playlist;
  }

  Future<void> _addTracksToPlaylist(
      Playlist playlist, List<drive.File> tracks) async {
    final existing = playlist.tracks.map((t) => t['key'] ?? '').toSet();
    var added = 0;
    for (final file in tracks) {
      final entry = _playlistTrackEntry(file);
      if ((entry['key'] ?? '').isEmpty || !existing.add(entry['key']!)) continue;
      playlist.tracks.add(entry);
      added++;
    }
    if (added == 0) {
      _showSuccess('Already in ${playlist.name}.');
      return;
    }
     _appSetState(() {});
    _libraryUiVersion.value++;
    await _savePlaylists();
    _showSuccess(added == 1
        ? 'Added to ${playlist.name}.'
        : 'Added $added songs to ${playlist.name}.');
  }

  Future<void> _deletePlaylist(Playlist playlist) async {
     _appSetState(() => _playlists = _playlists.where((p) => p.id != playlist.id).toList());
    _libraryUiVersion.value++;
    await _savePlaylists();
    _showSuccess('Deleted ${playlist.name}.');
  }

  Future<void> _confirmDeletePlaylist(Playlist playlist) async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _bg,
        title: Text('Delete playlist?',
            style: _interStyle(fontWeight: FontWeight.w900)),
        content: Text(
          '${playlist.name} will be removed. Your songs stay where they are.',
          style: _interStyle(color: _textSub, fontWeight: FontWeight.w600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Keep',
                style: _interStyle(color: _textSub, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Delete',
                style: _interStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (confirmed == true) await _deletePlaylist(playlist);
  }

  void _showAddToPlaylistSheet(List<drive.File> tracks) {
    if (tracks.isEmpty) return;
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.70),
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tracks.length == 1
                      ? 'Add to playlist'
                      : 'Add ${tracks.length} songs to playlist',
                  style: _interStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final playlist in _playlists)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.queue_music_rounded,
                              color: _textPri),
                          title: Text(playlist.name,
                              style: _interStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                            '${playlist.tracks.length} songs',
                            style: _interStyle(
                                color: _textSub, fontWeight: FontWeight.w600),
                          ),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            unawaited(_addTracksToPlaylist(playlist, tracks));
                          },
                        ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.add_circle_outline_rounded,
                            color: _textPri),
                        title: Text('New playlist…',
                            style: _interStyle(fontWeight: FontWeight.w800)),
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          await _createPlaylist(initial: tracks);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared track identity, so a row can ask "is this track downloaded?"
/// without reaching into the screen state.
String trackKeyOf(drive.File file) {
  final id = DriveUtils.effectiveId(file);
  if (id != null && id.trim().isNotEmpty) return id.trim();
  return (file.name ?? '').trim().toLowerCase();
}

/// Track keys that have an offline copy on disk. A notifier, so rows show the
/// pin without rebuilding the whole screen.
class OfflineDownloads {
  OfflineDownloads._();
  static final OfflineDownloads instance = OfflineDownloads._();
  final ValueNotifier<Set<String>> keys = ValueNotifier<Set<String>>({});
}

extension _OfflineDownloadActions on _MainScreenState {
  Future<void> _toggleOfflineDownload(drive.File file) async {
    final key = trackKeyOf(file);
    if (key.isEmpty) return;

    if (_offlineTrackKeys.contains(key)) {
      await TrackAudioCache.instance.removeCached(file);
      final next = {..._offlineTrackKeys}..remove(key);
       _appSetState(() => _offlineTrackKeys = next);
      OfflineDownloads.instance.keys.value = next;
      await _saveOfflineTracks();
      _showSuccess('Removed download.');
      return;
    }

    if (_user == null) {
      _showError('Connect Drive first.');
      return;
    }
    _showSuccess('Downloading…');
    try {
      final headers = await _user!.authHeaders;
      final bearer = headers['Authorization'] ?? headers['authorization'] ?? '';
      final token = bearer.startsWith('Bearer ') ? bearer.substring(7) : '';
      final saved =
          await TrackAudioCache.instance.downloadForOffline(file, token);
      if (saved == null) {
        _showError('Could not download that track.');
        return;
      }
      final next = {..._offlineTrackKeys, key};
       _appSetState(() => _offlineTrackKeys = next);
      OfflineDownloads.instance.keys.value = next;
      await _saveOfflineTracks();
      _showSuccess('Saved for offline.');
    } catch (_) {
      _showError('Download failed.');
    }
  }

}

