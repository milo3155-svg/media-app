import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class PoTokenService {
  static String? _visitorData;

  static Future<String?> _fetchVisitorData() async {
    if (_visitorData != null && _visitorData!.isNotEmpty) return _visitorData;
    try {
      final res = await http
          .get(
            Uri.parse('https://www.youtube.com/sw.js_data'),
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final cleaned = res.body.startsWith(")]}'")
            ? res.body.substring(4)
            : res.body;
        final decoded = jsonDecode(cleaned);
        if (decoded is List &&
            decoded.isNotEmpty &&
            decoded[0] is List &&
            decoded[0].length > 2 &&
            decoded[0][2] is List &&
            decoded[0][2].isNotEmpty) {
          final vd = decoded[0][2][0]?.toString();
          if (vd != null && vd.isNotEmpty) {
            _visitorData = vd;
            return _visitorData;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Uri> getAudioStreamUri(String videoId) async {
    final errors = <String>[];
    final vd = await _fetchVisitorData();

    final clients = [
      {
        'name': 'ANDROID_VR',
        'id': '28',
        'version': '1.60.19',
        'ua':
            'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
        'context': {
          'client': {
            'clientName': 'ANDROID_VR',
            'clientVersion': '1.60.19',
            'deviceMake': 'Oculus',
            'deviceModel': 'Quest 3',
            'osName': 'Android',
            'osVersion': '12L',
            'androidSdkVersion': 32,
            'hl': 'es',
            'gl': 'MX',
            if (vd != null) 'visitorData': vd,
          },
        },
      },
      {
        'name': 'TV_EMBED',
        'id': '85',
        'version': '2.0',
        'ua':
            'Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version',
        'context': {
          'client': {
            'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
            'clientVersion': '2.0',
            'hl': 'es',
            'gl': 'MX',
            if (vd != null) 'visitorData': vd,
          },
          'thirdParty': {
            'embedUrl': 'https://www.youtube.com/',
          },
        },
      },
      {
        'name': 'IOS',
        'id': '5',
        'version': '19.29.1',
        'ua':
            'com.google.ios.youtube/19.29.1 (iPhone16,2; U; CPU iOS 17_5_1 like Mac OS X;)',
        'context': {
          'client': {
            'clientName': 'IOS',
            'clientVersion': '19.29.1',
            'deviceMake': 'Apple',
            'deviceModel': 'iPhone16,2',
            'osName': 'iPhone',
            'osVersion': '17.5.1.21F90',
            'hl': 'es',
            'gl': 'MX',
            if (vd != null) 'visitorData': vd,
          },
        },
      },
    ];

    for (final c in clients) {
      final clientName = c['name'] as String;
      try {
        final response = await http
            .post(
              Uri.parse(
                'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
              ),
              headers: {
                'Content-Type': 'application/json',
                'User-Agent': c['ua'] as String,
                'X-YouTube-Client-Name': c['id'] as String,
                'X-YouTube-Client-Version': c['version'] as String,
                'Origin': 'https://www.youtube.com',
                if (vd != null) 'X-Goog-Visitor-Id': vd,
              },
              body: jsonEncode({
                'videoId': videoId,
                'context': c['context'],
                'contentCheckOk': true,
                'racyCheckOk': true,
              }),
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode != 200) {
          errors.add('$clientName:HTTP${response.statusCode}');
          continue;
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final playability = data['playabilityStatus'] as Map<String, dynamic>?;
        final status = playability?['status']?.toString() ?? 'UNKNOWN';
        if (status != 'OK') {
          errors.add('$clientName:$status');
          continue;
        }

        final streamingData = data['streamingData'] as Map<String, dynamic>?;
        final adaptive =
            (streamingData?['adaptiveFormats'] as List<dynamic>?) ?? const [];
        final formats =
            (streamingData?['formats'] as List<dynamic>?) ?? const [];

        String? bestM4aUrl;
        int bestM4aBitrate = -1;
        String? bestAnyAudioUrl;
        int bestAnyBitrate = -1;

        for (final item in adaptive) {
          if (item is! Map<String, dynamic>) continue;
          final url = item['url']?.toString();
          if (url == null || url.isEmpty) continue;
          final mime = item['mimeType']?.toString() ?? '';
          final bitrate = (item['bitrate'] as num?)?.toInt() ?? 0;

          if (mime.startsWith('audio/mp4') && bitrate > bestM4aBitrate) {
            bestM4aBitrate = bitrate;
            bestM4aUrl = url;
          } else if (mime.startsWith('audio/') && bitrate > bestAnyBitrate) {
            bestAnyBitrate = bitrate;
            bestAnyAudioUrl = url;
          }
        }

        if (bestM4aUrl != null) return Uri.parse(bestM4aUrl);
        if (bestAnyAudioUrl != null) return Uri.parse(bestAnyAudioUrl);

        for (final item in formats) {
          if (item is! Map<String, dynamic>) continue;
          final url = item['url']?.toString();
          if (url != null && url.isNotEmpty) return Uri.parse(url);
        }

        final hls = streamingData?['hlsManifestUrl']?.toString();
        if (hls != null && hls.isNotEmpty) return Uri.parse(hls);

        errors.add('$clientName:NO_URL');
      } catch (e) {
        errors.add('$clientName:ERR');
      }
    }

    throw Exception('Sin stream (${errors.join("|")})');
  }
}
