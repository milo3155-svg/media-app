import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class PoTokenService {
  static Future<Uri> getAudioStreamUri(String videoId) async {
    final completer = Completer<Uri>();
    HeadlessInAppWebView? webView;
    String lastUrl = 'sin cargar';
    String lastGvInfo = 'ninguno';
    int gvCount = 0;

    try {
      webView = HeadlessInAppWebView(
        initialSize: const Size(360, 640),
        initialUrlRequest: URLRequest(
          url: WebUri('https://m.youtube.com/watch?v=$videoId'),
        ),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          mediaPlaybackRequiresUserGesture: false,
          useShouldInterceptRequest: true,
          userAgent:
              'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
        ),
        onLoadStop: (controller, url) async {
          lastUrl = url?.toString() ?? lastUrl;
          await controller.evaluateJavascript(source: '''
            (function() {
              const tryPlay = () => {
                const btn = document.querySelector('.ytp-large-play-button, button[aria-label="Play"], button[aria-label="Reproducir"]');
                if (btn) btn.click();
                document.querySelectorAll('video, audio').forEach(el => {
                  el.muted = true;
                  el.volume = 0;
                  if (el.paused) el.play().catch(() => {});
                });
              };
              tryPlay();
              setTimeout(tryPlay, 1500);
              setTimeout(tryPlay, 3500);
            })();
          ''');
        },
        shouldInterceptRequest: (controller, request) async {
          final url = request.url.toString();
          if (url.contains('googlevideo.com/videoplayback')) {
            gvCount++;
            final parsed = Uri.parse(url);
            final itag = parsed.queryParameters['itag'] ?? 'none';
            final mime = parsed.queryParameters['mime'] ?? 'none';
            lastGvInfo = 'itag=$itag,mime=$mime';

            final isVideoOnly =
                mime.startsWith('video') && itag != '18' && itag != '22';

            if (!isVideoOnly) {
              if (!completer.isCompleted) {
                final cleanParams =
                    Map<String, String>.from(parsed.queryParameters)
                      ..remove('range')
                      ..remove('rn')
                      ..remove('rbuf');
                completer.complete(parsed.replace(queryParameters: cleanParams));
              }
              return WebResourceResponse(data: Uint8List(0));
            }
          }
          return null;
        },
      );

      await webView.run();
      return await completer.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw Exception(
          'Timeout (gv:$gvCount | $lastGvInfo | $lastUrl)',
        ),
      );
    } finally {
      await webView?.dispose();
    }
  }
}
