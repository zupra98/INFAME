import 'dart:async';

// ignore_for_file: experimental_member_use

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

class DriveAudioSource extends StreamAudioSource {
  final String fileId;
  final String token;
  final int? knownSourceLength;
  static Future<void> Function(String fileId)? onEndReached;

  /// One client for every range request.
  ///
  /// Building a client per request meant every chunk paid for its own TLS
  /// handshake, which kept the radio awake for the whole track. The client is
  /// shared, so it is never closed here; cancelling the body subscription
  /// releases the connection instead.
  static final http.Client _sharedClient = http.Client();

  DriveAudioSource(
    this.fileId,
    this.token, {
    this.knownSourceLength,
    super.tag,
  });

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final uri = Uri.parse(
        'https://www.googleapis.com/drive/v3/files/$fileId?alt=media');

    final headers = {
      'Authorization': 'Bearer $token',
      'User-Agent': 'InfameApp/1.0',
    };

    String? rangeHeader;
    if (start != null || end != null) {
      final safeStart = start ?? 0;
      if (end != null) {
        final endExclusive = end;
        final endInclusive =
            endExclusive <= safeStart ? safeStart : endExclusive - 1;
        rangeHeader = 'bytes=$safeStart-$endInclusive';
      } else {
        rangeHeader = 'bytes=$safeStart-';
      }
      headers['Range'] = rangeHeader;
    }
    debugPrint(
      'DriveAudioSource request file=$fileId start=$start end=$end range=$rangeHeader',
    );

    final request = http.Request('GET', uri)
      ..headers.addAll(headers)
      ..followRedirects = false;

    final response = await _sharedClient.send(request);

    if (response.isRedirect && response.headers.containsKey('location')) {
      final redirectUri = Uri.parse(response.headers['location']!);
      final secondRequest = http.Request('GET', redirectUri);

      if (rangeHeader != null) {
        secondRequest.headers['Range'] = rangeHeader;
      }

      final finalResponse = await _sharedClient.send(secondRequest);
      return _handleResponse(finalResponse, start, end);
    }

    return _handleResponse(response, start, end);
  }

  Future<StreamAudioResponse> _handleResponse(
    http.StreamedResponse res,
    int? start,
    int? end,
  ) async {
    final safeStart = start ?? 0;
    final requestedRange = start != null || end != null;

    if (res.statusCode == 416) {
      final body = await res.stream.bytesToString();
      final contentRange = res.headers['content-range'] ?? body;
      final match = RegExp(r'bytes \*/(\d+)').firstMatch(contentRange);
      final totalSize = match != null ? int.tryParse(match.group(1)!) : null;
      debugPrint(
        'DriveAudioSource response status=416 offset=$safeStart contentLength=0 sourceLength=$totalSize',
      );
      debugPrint(
        'DriveAudioSource 416 file=$fileId requestedStart=$safeStart requestedEnd=$end knownSourceLength=$totalSize',
      );
      throw Exception(
        'Drive API Error: 416 requested range not satisfiable '
        '(start=$safeStart end=$end sourceLength=$totalSize)',
      );
    }

    if (res.statusCode != 200 && res.statusCode != 206) {
      final body = await res.stream.bytesToString();
      throw Exception('Drive API Error: ${res.statusCode} - $body');
    }

    // Non-zero seeks must be partial responses; a full 200 body would replay
    // from byte 0 and desync UI position from heard audio.
    if (requestedRange && safeStart > 0 && res.statusCode != 206) {
      final body = await res.stream.bytesToString();
      debugPrint(
        'DriveAudioSource response status=${res.statusCode} offset=$safeStart contentLength=${res.contentLength} sourceLength=unknown',
      );
      throw Exception(
        'Drive ignored range for seek (status=${res.statusCode}, start=$safeStart). '
        'Body: $body',
      );
    }

    int? totalSize;
    int? contentLength;
    int responseOffset = safeStart;
    final contentRange = res.headers['content-range'];

    if (contentRange != null) {
      final match =
          RegExp(r'bytes\s+(\d+)-(\d+)/(\d+|\*)').firstMatch(contentRange);
      if (match != null) {
        final startHeader = int.tryParse(match.group(1)!);
        final endHeader = int.tryParse(match.group(2)!);
        final totalHeader = match.group(3);
        if (startHeader != null) responseOffset = startHeader;
        if (startHeader != null &&
            endHeader != null &&
            endHeader >= startHeader) {
          contentLength = (endHeader - startHeader) + 1;
        }
        if (totalHeader != null && totalHeader != '*') {
          totalSize = int.tryParse(totalHeader);
        }
      }
    }

    totalSize ??= knownSourceLength;
    totalSize ??= res.contentLength;
    contentLength ??= res.contentLength;
    if (contentLength == null && totalSize != null) {
      final remaining = totalSize - responseOffset;
      contentLength = remaining > 0 ? remaining : 0;
    }
    final responseContentType =
        res.headers['content-type'] ?? 'application/octet-stream';

    debugPrint(
      'DriveAudioSource response status=${res.statusCode} offset=$responseOffset contentLength=$contentLength sourceLength=$totalSize',
    );

    // Forward the response body as it arrives instead of buffering the whole
    // chunk in memory. Cancelling the controller (just_audio seeking or
    // dropping the source) cancels the body subscription, which frees the
    // connection for the shared client.
    StreamSubscription<List<int>>? bodySub;
    final controller = StreamController<List<int>>();

    controller.onListen = () {
      bodySub = res.stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
        cancelOnError: true,
      );
    };

    controller.onCancel = () async {
      await bodySub?.cancel();
      bodySub = null;
    };

    return StreamAudioResponse(
      sourceLength: totalSize,
      contentLength: contentLength,
      offset: responseOffset,
      stream: controller.stream,
      contentType: responseContentType,
    );
  }
}
