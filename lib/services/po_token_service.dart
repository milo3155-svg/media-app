import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class PoTokenService {
  static Future<Uri> getAudioStreamUri(String videoId) async {
    final errors = <String>[];

    final clients = [
      {
        'name': 'VR',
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
          },
        },
      },
      {
        'name': 'IOS',
        'id': '5',
        'version': '19.45.4',
        'ua':
            'com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)',
        'context': {
          'client': {
            'clientName': 'IOS',
            'clientVersion': '19.45.4',
            'deviceMake': 'Apple',
            'deviceModel': 'iPhone16,2',
            'osName': 'iPhone',
            'osVersion': '18.1.0.22B83',
            'hl': 'es',
            'gl': 'MX',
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
              },
              body: jsonEncode({
                'videoId': videoId,
                'context': c['context'],
                'contentCheckOk': true,
                'racyCheckOk': true,
              }),
            )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode != 200) {
          errors.add('$clientName:${response.statusCode}');
          continue;
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final status =
            (data['playabilityStatus'] as Map<String, dynamic>?)?['status']
                ?.toString() ??
            'UNK';
        if (status != 'OK') {
          errors.add('$clientName:$status');
          continue;
        }

        final streamingData = data['streamingData'] as Map<String, dynamic>?;
        final adaptive =
            (streamingData?['adaptiveFormats'] as List<dynamic>?) ?? const [];

        String? bestUrl;
        int bestBitrate = -1;
        for (final item in adaptive) {
          if (item is! Map<String, dynamic>) continue;
          final url = item['url']?.toString();
          final mime = item['mimeType']?.toString() ?? '';
          if (url != null && url.isNotEmpty && mime.startsWith('audio/')) {
            final bitrate = (item['bitrate'] as num?)?.toInt() ?? 0;
            if (bitrate > bestBitrate) {
              bestBitrate = bitrate;
              bestUrl = url;
            }
          }
        }
        if (bestUrl != null) return Uri.parse(bestUrl);

        final hls = streamingData?['hlsManifestUrl']?.toString();
        if (hls != null && hls.isNotEmpty) return Uri.parse(hls);

        errors.add('$clientName:NO_URL');
      } catch (_) {
        errors.add('$clientName:ERR');
      }
    }

    // Respaldo vía instancias públicas de Piped
    final pipedHosts = [
      'https://pipedapi.kavin.rocks',
      'https://pipedapi.adminforge.de',
      'https://api.piped.private.coffee',
    ];

    for (var i = 0; i < pipedHosts.length; i++) {
      try {
        final res = await http
            .get(Uri.parse('${pipedHosts[i]}/streams/$videoId'))
            .timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) {
          errors.add('P${i + 1}:${res.statusCode}');
          continue;
        }
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final streams = (data['audioStreams'] as List<dynamic>?) ?? const [];
        String? bestUrl;
        int bestBitrate = -1;
        for (final s in streams) {
          if (s is! Map<String, dynamic>) continue;
          final url = s['url']?.toString();
          final bitrate = (s['bitrate'] as num?)?.toInt() ?? 0;
          if (url != null && url.isNotEmpty && bitrate > bestBitrate) {
            bestBitrate = bitrate;
            bestUrl = url;
          }
        }
        if (bestUrl != null) return Uri.parse(bestUrl);
        errors.add('P${i + 1}:NO_URL');
      } catch (_) {
        errors.add('P${i + 1}:ERR');
      }
    }

    throw Exception('Sin stream (${errors.join("|")})');
  }
}
