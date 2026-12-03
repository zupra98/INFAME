import 'dart:async';

/// Lists one folder and returns its sub folders as `[id, name]` pairs.
typedef CrawlFolderVisitor = Future<List<List<String>>> Function(
    String folderId, String folderName);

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
        visit(next[0], next[1]).then<void>((subFolders) {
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
