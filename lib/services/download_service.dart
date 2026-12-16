import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:audio_service/audio_service.dart';
import 'package:hive_flutter/hive_flutter.dart';

class DownloadService {
  static const MethodChannel _channel =
      MethodChannel('com.example.media_app/newpipe');

  static final ValueNotifier<dynamic> progressMap =
      ValueNotifier<dynamic>(<String, double>{});

  static String? getLocalPath(String videoId) {
    if (!Hive.isBoxOpen('downloads')) return null;
    final box = Hive.box('downloads');
    if (!box.containsKey(videoId)) return null;
    final data = box.get(videoId);
    if (data is Map) {
      final path = data['localPath']?.toString() ?? '';
      if (path.isNotEmpty && File(path).existsSync()) {
        return path;
      }
    }
    return null;
  }

  static bool isDownloaded(String videoId) => getLocalPath(videoId) != null;

  static void _updateProgress(String videoId, double? value) {
    final next = Map<String, double>.from(progressMap.value as Map);
    if (value == null) {
      next.remove(videoId);
    } else {
      next[videoId] = value.clamp(0.0, 1.0);
    }
    progressMap.value = next;
  }

  static Future<bool> downloadTrack(MediaItem item) async {
    final currentMap = progressMap.value as Map;
    if (currentMap.containsKey(item.id)) return false;
    if (isDownloaded(item.id)) return true;

    _updateProgress(item.id, 0.02);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    File? targetFile;

    try {
      final box = Hive.box('downloads');
      final baseDir = File(box.path!).parent;
      final audioDir = Directory('${baseDir.path}/offline_audio');
      if (!audioDir.existsSync()) {
        audioDir.createSync(recursive: true);
      }

      final audioUrl = await _channel.invokeMethod<String>(
        'getAudioUrl',
        {'videoId': item.id},
      ).timeout(const Duration(seconds: 25));

      if (audioUrl == null || audioUrl.isEmpty) {
        throw Exception('URL de audio vacía');
      }

      final req = await client.getUrl(Uri.parse(audioUrl));
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0',
      );
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('HTTP ${res.statusCode}');
      }

      final mime = res.headers.contentType?.mimeType.toLowerCase() ?? '';
      final ext = mime.contains('webm') ? 'webm' : 'm4a';
      targetFile = File('${audioDir.path}/${item.id}.$ext');
      sink = targetFile.openWrite();

      final totalBytes = res.contentLength;
      int receivedBytes = 0;

      await for (final chunk in res.timeout(const Duration(seconds: 20))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          _updateProgress(item.id, receivedBytes / totalBytes);
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      await box.put(item.id, {
        'id': item.id,
        'title': item.title,
        'artist': item.artist ?? '',
        'artUri': item.artUri?.toString() ?? '',
        'duration': item.duration?.inMilliseconds ?? 0,
        'localPath': targetFile.path,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      _updateProgress(item.id, null);
      return true;
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (targetFile != null && targetFile.existsSync()) {
          targetFile.deleteSync();
        }
      } catch (_) {}
      _updateProgress(item.id, null);
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> deleteDownload(String videoId) async {
    final box = Hive.box('downloads');
    if (box.containsKey(videoId)) {
      final data = box.get(videoId);
      if (data is Map) {
        final path = data['localPath']?.toString() ?? '';
        if (path.isNotEmpty) {
          final file = File(path);
          if (file.existsSync()) {
            try {
              file.deleteSync();
            } catch (_) {}
          }
        }
      }
      await box.delete(videoId);
    }
  }
}
