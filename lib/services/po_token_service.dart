import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;

class PoTokenService {
  static String? _cachedPoToken;
  static String? _cachedVisitorData;
  static DateTime? _cacheTime;

  static const _mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36';

  static bool get _hasValidCache =>
      _cachedPoToken != null &&
      _cachedVisitorData != null &&
      _cacheTime != null &&
      DateTime.now().difference(_cacheTime!).inMinutes < 25;

  static Uri _cleanDirectAudioUri(Uri uri) {
    final params = Map<String, String>.from(uri.queryParameters);
    params.remove('range');
    params.remove('rn');
    params.remove('rbuf');
    params.remove('ump');
    params.remove('srfvp');
    return uri.replace(queryParameters: params);
  }

static Future<Uri?> _extractFromWebView(String videoId) async {
    final completer = Completer<void>();
    Uri? directAudioUri;
    String debugInfo = 'timeout';

    HeadlessInAppWebView? headlessWebView;
    headlessWebView = HeadlessInAppWebView(
      initialSize: const Size(400, 700),
      initialUrlRequest: URLRequest(
        url: WebUri('https://m.youtube.com/watch?v=$videoId'),
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        databaseEnabled: true,
        mediaPlaybackRequiresUserGesture: true,
        userAgent: _mobileUserAgent,
      ),
      onLoadStop: (controller, url) async {
        try {
          final raw = await controller.evaluateJavascript(
            source: """
              (() => {
                const pr = window.ytInitialPlayerResponse;
                if (!pr) return JSON.stringify({err: 'no_pr'});
                const sd = pr.streamingData || {};
                const adaptive = sd.adaptiveFormats || [];
                const formats = sd.formats || [];
                let bestAudio = null;
                for (const f of adaptive) {
                  if (f.url && f.mimeType && f.mimeType.startsWith('audio/')) {
                    if (!bestAudio || (f.bitrate || 0) > (bestAudio.bitrate || 0)) {
                      bestAudio = f;
                    }
                  }
                }
                if (bestAudio && bestAudio.url) {
                  return JSON.stringify({url: bestAudio.url});
                }
                for (const f of formats) {
                  if (f.url) {
                    return JSON.stringify({url: f.url});
                  }
                }
                if (sd.hlsManifestUrl) {
                  return JSON.stringify({url: sd.hlsManifestUrl});
                }
                return JSON.stringify({
                  err: 'no_url',
                  a: adaptive.length,
                  f: formats.length,
                  c: adaptive.filter(x => x.signatureCipher).length
                });
              })();
            """,
          );

          if (raw is String && raw.isNotEmpty) {
            final parsed = jsonDecode(raw) as Map<String, dynamic>;
            final foundUrl = parsed['url']?.toString();
            if (foundUrl != null && foundUrl.isNotEmpty) {
              directAudioUri = Uri.parse(foundUrl);
            } else {
              debugInfo = raw;
            }
            if (!completer.isCompleted) completer.complete();
          }
        } catch (e) {
          debugInfo = 'js_err:$e';
          if (!completer.isCompleted) completer.complete();
        }
      },
    );

    try {
      await headlessWebView.run();
      await completer.future.timeout(const Duration(seconds: 15));
    } catch (_) {
    } finally {
      await headlessWebView.dispose();
    }

    if (directAudioUri != null) return directAudioUri;

    throw Exception('PR sin URL ($debugInfo)');
  }

  static Future<Uri> getAudioStreamUri(String videoId) async {
    if (!_hasValidCache) {
      final directUri = await _extractFromWebView(videoId);
      if (directUri != null) {
        return directUri;
      }
    }

    final response = await http
        .post(
          Uri.parse(
            'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
          ),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': _mobileUserAgent,
            if (_cachedVisitorData != null && _cachedVisitorData!.isNotEmpty)
              'X-Goog-Visitor-Id': _cachedVisitorData!,
          },
          body: jsonEncode({
            'videoId': videoId,
            'context': {
              'client': {
                'clientName': 'MWEB',
                'clientVersion': '2.20250219.01.00',
                'hl': 'es',
                'gl': 'MX',
                if (_cachedVisitorData != null &&
                    _cachedVisitorData!.isNotEmpty)
                  'visitorData': _cachedVisitorData,
              },
            },
            'serviceIntegrityDimensions': {
              'poToken': _cachedPoToken,
            },
            'contentCheckOk': true,
            'racyCheckOk': true,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode} al pedir audio');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final playability = data['playabilityStatus'] as Map<String, dynamic>?;
    final status = playability?['status']?.toString() ?? 'UNKNOWN';
    if (status != 'OK') {
      final reason = playability?['reason']?.toString() ?? status;
      _cachedPoToken = null;
      throw Exception('YT $status: $reason');
    }

    final streamingData = data['streamingData'] as Map<String, dynamic>?;
    final adaptive =
        (streamingData?['adaptiveFormats'] as List<dynamic>?) ?? const [];

    Map<String, dynamic>? bestAudio;
    int bestBitrate = -1;

    for (final item in adaptive) {
      if (item is! Map<String, dynamic>) continue;
      final mime = item['mimeType']?.toString() ?? '';
      final url = item['url']?.toString();
      if (mime.startsWith('audio/') && url != null && url.isNotEmpty) {
        final bitrate = (item['bitrate'] as num?)?.toInt() ?? 0;
        if (bitrate > bestBitrate) {
          bestBitrate = bitrate;
          bestAudio = item;
        }
      }
    }

    if (bestAudio == null) {
      throw Exception('Sin stream de audio directo en streamingData');
    }

    final rawUrl = bestAudio['url'].toString();
    final uri = Uri.parse(rawUrl);
    if (!uri.queryParameters.containsKey('pot') && _cachedPoToken != null) {
      final params = Map<String, String>.from(uri.queryParameters);
      params['pot'] = _cachedPoToken!;
      return uri.replace(queryParameters: params);
    }
    return uri;
  }
}
