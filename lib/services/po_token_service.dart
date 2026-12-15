import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class PoTokenService {
  static Future<Uri> getAudioStreamUri(String videoId) async {
    final yt = YoutubeExplode();
    try {
    final manifest = await yt.videos.streamsClient
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.androidVr,
              YoutubeApiClient.safari,
            ],
          )
          .timeout(const Duration(seconds: 15));

      if (manifest.audioOnly.isEmpty) {
        throw Exception('No se encontraron pistas de audio disponibles');
      }

      return manifest.audioOnly.withHighestBitrate().url;
    } finally {
      yt.close();
    }
  }
}
