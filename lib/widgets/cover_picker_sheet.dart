import 'package:flutter/material.dart';

/// One artwork candidate shown in the picker.
class CoverPick {
  final String source;
  final String title;
  final String artist;
  final String year;
  final String imageUrl;
  final String thumbnailUrl;

  const CoverPick({
    required this.source,
    required this.title,
    required this.artist,
    required this.year,
    required this.imageUrl,
    required this.thumbnailUrl,
  });

  /// Short caption under the thumbnail: "Artist • Album • Year".
  String get label => <String>[
        artist.trim(),
        title.trim(),
        year.trim(),
      ].where((part) => part.isNotEmpty).join(' • ');
}

/// Drops repeated images (the same cover often comes back from several
/// sources) while keeping the original order, which is the search ranking.
List<CoverPick> dedupeCoverPicks(List<CoverPick> picks) {
  final seen = <String>{};
  final unique = <CoverPick>[];
  for (final pick in picks) {
    final key = pick.imageUrl.trim();
    if (key.isEmpty || !seen.add(key)) continue;
    unique.add(pick);
  }
  return unique;
}

/// Opens the cover picker. [load] does the searching so the sheet starts
/// drawing immediately and shows its own progress and error states.
Future<CoverPick?> showCoverPickerSheet(
  BuildContext context, {
  required String albumName,
  required String artist,
  required Future<List<CoverPick>> Function() load,
}) {
  return showModalBottomSheet<CoverPick>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _CoverPickerSheet(
      albumName: albumName,
      artist: artist,
      load: load,
    ),
  );
}

class _CoverPickerSheet extends StatefulWidget {
  final String albumName;
  final String artist;
  final Future<List<CoverPick>> Function() load;

  const _CoverPickerSheet({
    required this.albumName,
    required this.artist,
    required this.load,
  });

  @override
  State<_CoverPickerSheet> createState() => _CoverPickerSheetState();
}

class _CoverPickerSheetState extends State<_CoverPickerSheet> {
  static const _surface = Color(0xFF141218);
  static const _textMain = Colors.white;
  static const _textSub = Color(0xFFA9A3B3);
  static const _accent = Color(0xFFFF5CC8);

  late Future<List<CoverPick>> _future = widget.load();

  void _retry() {
    setState(() => _future = widget.load());
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.82),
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
              _dragHandle(),
              _header(),
              Flexible(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dragHandle() => Center(
        child: Container(
          width: 42,
          height: 4,
          margin: const EdgeInsets.only(top: 10, bottom: 14),
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );

  Widget _header() {
    final artist = widget.artist.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pick a cover',
            style: TextStyle(
              color: _textMain,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            artist.isEmpty ? widget.albumName : '${widget.albumName} — $artist',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textSub,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    return FutureBuilder<List<CoverPick>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 56),
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: _accent,
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return _message(
            'Cover search failed. Check the connection and try again.',
            retry: true,
          );
        }

        final picks = snapshot.data ?? const <CoverPick>[];
        if (picks.isEmpty) {
          return _message(
            'No covers found for this album. Try a different album name, '
            'or use Refresh cover to read art from the files.',
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 14,
            childAspectRatio: 0.62,
          ),
          itemCount: picks.length,
          itemBuilder: (context, index) => _tile(picks[index]),
        );
      },
    );
  }

  Widget _tile(CoverPick pick) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).pop(pick),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                pick.thumbnailUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.white10,
                  child: const Icon(Icons.broken_image_outlined,
                      color: _textSub, size: 22),
                ),
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : Container(color: Colors.white10),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            pick.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textSub,
              fontSize: 10.5,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (pick.source.trim().isNotEmpty)
            Text(
              pick.source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _accent,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
        ],
      ),
    );
  }

  Widget _message(String text, {bool retry = false}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textSub,
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (retry) ...[
            const SizedBox(height: 14),
            TextButton(
              onPressed: _retry,
              child: const Text(
                'Search again',
                style: TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
