import 'package:flutter/material.dart';

/// One release offered by a metadata source.
class ReleasePick {
  final String id;
  final String title;
  final String artist;
  final String subtitle;
  final String thumbUrl;

  const ReleasePick({
    required this.id,
    required this.title,
    required this.artist,
    this.subtitle = '',
    this.thumbUrl = '',
  });
}

/// The one release picker both metadata sources use. [search] is called with
/// the album and artist typed into the fields, never with the folder name.
Future<ReleasePick?> showReleasePickerSheet(
  BuildContext context, {
  required String heading,
  required String hint,
  required String albumName,
  required String artistName,
  required Future<List<ReleasePick>> Function(String album, String artist)
      search,
}) {
  return showModalBottomSheet<ReleasePick>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReleasePickerSheet(
      heading: heading,
      hint: hint,
      albumName: albumName,
      artistName: artistName,
      search: search,
    ),
  );
}

class _ReleasePickerSheet extends StatefulWidget {
  final String heading;
  final String hint;
  final String albumName;
  final String artistName;
  final Future<List<ReleasePick>> Function(String album, String artist) search;

  const _ReleasePickerSheet({
    required this.heading,
    required this.hint,
    required this.albumName,
    required this.artistName,
    required this.search,
  });

  @override
  State<_ReleasePickerSheet> createState() => _ReleasePickerSheetState();
}

class _ReleasePickerSheetState extends State<_ReleasePickerSheet> {
  static const _surface = Color(0xFF141218);
  static const _textSub = Color(0xFFA9A3B3);
  static const _accent = Color(0xFFFF5CC8);

  late final TextEditingController _album =
      TextEditingController(text: widget.albumName);
  late final TextEditingController _artist = TextEditingController(
      text: widget.artistName == 'Unknown Artist' ? '' : widget.artistName);

  List<ReleasePick> _releases = const [];
  bool _loading = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _runSearch();
  }

  @override
  void dispose() {
    _album.dispose();
    _artist.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final found = await widget.search(_album.text.trim(), _artist.text.trim());
      if (!mounted) return;
      setState(() {
        _releases = found;
        _loading = false;
        _error = found.isEmpty
            ? 'Nothing found. Try a shorter album name, or only the artist.'
            : '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Search failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      // Lift the sheet itself above the keyboard; the shell does not resize.
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
            maxHeight: (media.size.height - media.viewInsets.bottom) * 0.95),
        decoration: const BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.heading,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.hint,
                      style: const TextStyle(
                        color: _textSub,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _field(_album, 'Album')),
                        const SizedBox(width: 8),
                        Expanded(child: _field(_artist, 'Artist')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            onPressed: _loading ? null : _runSearch,
                            icon: const Icon(Icons.search_rounded,
                                size: 18, color: _accent),
                            label: const Text(
                              'Search',
                              style: TextStyle(
                                color: _accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (_loading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _accent,
                            ),
                          ),
                      ],
                    ),
                    if (_error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _error,
                          style: const TextStyle(
                            color: Colors.orangeAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _releases.length,
                  itemBuilder: (context, index) => _tile(_releases[index]),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: _accent.withOpacity(0.28)),
    );
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _loading ? null : _runSearch(),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        labelStyle: const TextStyle(color: _textSub, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withOpacity(0.07),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _accent, width: 1.4),
        ),
      ),
    );
  }

  Widget _tile(ReleasePick release) {
    final parts = [release.artist, release.subtitle]
        .where((part) => part.trim().isNotEmpty)
        .join(' — ');
    return ListTile(
      onTap: () => Navigator.of(context).pop(release),
      leading: SizedBox(
        width: 44,
        height: 44,
        child: release.thumbUrl.isEmpty
            ? const Icon(Icons.album_rounded, color: Colors.white24)
            : ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  release.thumbUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.album_rounded, color: Colors.white24),
                ),
              ),
      ),
      title: Text(
        release.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
      subtitle: parts.isEmpty
          ? null
          : Text(
              parts,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _textSub, fontSize: 12),
            ),
    );
  }
}
