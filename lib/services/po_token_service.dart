import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class PoTokenService {
  static Future<Uri> getAudioStreamUri(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.safari,
              YoutubeApiClient.androidVr,
              YoutubeApiClient.ios,
            ],
          )
          .timeout(const Duration(seconds: 15));

      if (manifest.audioOnly.isNotEmpty) {
        return manifest.audioOnly.withHighestBitrate().url;
      }
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.withHighestBitrate().url;
      }
      if (manifest.hls.isNotEmpty) {
        return manifest.hls.first.url;
      }

      throw Exception('Manifest vacío (sin audio/muxed/hls)');
    } finally {
      yt.close();
    }
  }
}
