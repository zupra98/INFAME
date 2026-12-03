import 'dart:async';

/// Lists one folder and returns its sub folders as `[id, name, parentId]`.
typedef CrawlFolderVisitor = Future<List<List<String>>> Function(
    String folderId, String folderName, String parentId);

/// Walks a folder tree with up to [workers] listings in flight instead of
/// paying every folder's round trip in sequence, and returns how many folders
/// were listed successfully.
///
/// The visitor is the only thing that talks to Drive, which keeps the fan-out
/// independent of the API and lets callers merge results synchronously. A
/// folder that throws is reported through [onError] and skipped: one unreadable
/// folder must not cost the user the rest of the library.
Future<int> crawlFolderTree(
  CrawlFolderVisitor visit, {
  required List<List<String>> roots,
  int workers = 6,
  void Function(String folderId, Object error)? onError,
}) async {
  if (workers < 1) workers = 1;

  final queue = <List<String>>[...roots];
  var foldersVisited = 0;
  var inFlight = 0;
  final finished = Completer<void>();

  void completeIfIdle() {
    if (queue.isEmpty && inFlight == 0 && !finished.isCompleted) {
      finished.complete();
    }
  }

  void pump() {
    while (inFlight < workers && queue.isNotEmpty) {
      final next = queue.removeAt(0);
      inFlight++;

      unawaited(
        visit(next[0], next[1], next.length > 2 ? next[2] : '')
            .then<void>((subFolders) {
          foldersVisited++;
          queue.addAll(subFolders);
        }).catchError((Object error) {
          onError?.call(next[0], error);
        }).whenComplete(() {
          inFlight--;
          if (queue.isEmpty && inFlight == 0) {
            if (!finished.isCompleted) finished.complete();
            return;
          }
          pump();
        }),
      );
    }

    completeIfIdle();
  }

  pump();
  await finished.future;

  return foldersVisited;
}

final RegExp _discFolderPattern =
    RegExp(r'[\s\-\[\]()]*\b(disc|cd)\.?\s*\d+\b[\s\-\[\]()]*',
        caseSensitive: false);

/// Which album a folder belongs to: a disc folder joins the folder that holds
/// it, everything else is its own album.
///
/// Albums used to be grouped by folder *name*, which merged different albums
/// that happened to share a name (two "Greatest Hits"), and turned a folder
/// called "Disc 2" into an empty key that absorbed unrelated folders. Folder
/// ids cannot collide, so the junk cannot come back.
String albumGroupKey(String folderId, String folderName, String parentId) {
  final isDisc = _discFolderPattern.hasMatch(folderName);
  return 'folder:${isDisc && parentId.isNotEmpty ? parentId : folderId}';
}

/// The album title for a folder, with a trailing "Disc 2" style suffix removed.
String albumDisplayName(String folderName) =>
    folderName.replaceAll(_discFolderPattern, '').trim();
