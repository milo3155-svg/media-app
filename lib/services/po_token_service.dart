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

  static Future<void> _ensurePoToken(String videoId) async {
    if (_hasValidCache) return;

    final completer = Completer<void>();
    String? foundPot;
    String? foundVisitor;
    String lastUrl = 'none';
    int reqCount = 0;
    int gvCount = 0;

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
        mediaPlaybackRequiresUserGesture: false,
        userAgent: _mobileUserAgent,
      ),
      shouldInterceptRequest: (controller, request) async {
        reqCount++;
        final uri = request.url;
        if (uri.host.contains('googlevideo.com')) {
          gvCount++;
          final pot = uri.queryParameters['pot'];
          if (pot != null && pot.isNotEmpty && foundPot == null) {
            foundPot = pot;
            try {
              final vd = await controller.evaluateJavascript(
                source:
                    "window.ytcfg ? (window.ytcfg.get('VISITOR_DATA') || '') : ''",
              );
              if (vd is String && vd.isNotEmpty) {
                foundVisitor = vd;
              }
            } catch (_) {}
            if (!completer.isCompleted) completer.complete();
          }
        }
        return null;
      },
      onLoadStop: (controller, url) async {
        lastUrl = url?.host ?? 'unknown';
        try {
          final vd = await controller.evaluateJavascript(
            source:
                "window.ytcfg ? (window.ytcfg.get('VISITOR_DATA') || '') : ''",
          );
          if (vd is String && vd.isNotEmpty) {
            foundVisitor = vd;
          }
          await controller.evaluateJavascript(
            source: """
              const btn = document.querySelector('button.ytp-large-play-button, button[aria-label*="Play"], button[aria-label*="Reproducir"], .ytp-play-button');
              if (btn) btn.click();
              const v = document.querySelector('video');
              if (v) { v.muted = true; v.play().catch(()=>{}); }
            """,
          );
        } catch (_) {}
      },
    );

    try {
      await headlessWebView.run();
      await completer.future.timeout(const Duration(seconds: 20));
    } catch (_) {
    } finally {
      await headlessWebView.dispose();
    }

    if (foundPot == null || foundPot!.isEmpty) {
      throw Exception('Sin POT (host=$lastUrl req=$reqCount gv=$gvCount)');
    }

    _cachedPoToken = foundPot;
    _cachedVisitorData = foundVisitor ?? '';
    _cacheTime = DateTime.now();
  }

  static Future<Uri> getAudioStreamUri(String videoId) async {
    await _ensurePoToken(videoId);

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
