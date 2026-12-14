import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class PoTokenService {
  static Future<Uri> getAudioStreamUri(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streamsClient
          .getManifest(videoId)
          .timeout(const Duration(seconds: 15));

      final audioStreams = manifest.audioOnly;
      if (audioStreams.isEmpty) {
        throw Exception('Sin audioOnly en manifest');
      }

      final best = audioStreams.withHighestBitrate();
      return best.url;
    } finally {
      yt.close();
    }
  }
}
