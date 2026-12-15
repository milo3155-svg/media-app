import 'package:flutter/services.dart';

class PoTokenService {
  static const _channel = MethodChannel('com.example.media_app/newpipe');

  static Future<Uri> getAudioStreamUri(String videoId) async {
    final String? url = await _channel.invokeMethod<String>(
      'getAudioUrl',
      {'videoId': videoId},
    );

    if (url == null || url.isEmpty) {
      throw Exception('NewPipe no devolvió ninguna URL de audio');
    }

    return Uri.parse(url);
  }
}
