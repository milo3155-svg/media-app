import 'dart:convert';
import 'package:http/http.dart' as http;

class PoTokenService {
  static const String _apiBaseUrl = 'https://yt-audio-api-0pak.onrender.com/audio';

  static Future<Uri> getAudioStreamUri(String videoId) async {
    final uri = Uri.parse('$_apiBaseUrl/$videoId');

    // Damos 90 segundos de margen por si Render está "dormido" y tarda en despertar
    final response = await http.get(uri).timeout(const Duration(seconds: 90));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final url = data['url'] as String?;

      if (url != null && url.isNotEmpty) {
        return Uri.parse(url);
      }
      throw Exception('El servidor no devolvió ninguna URL de audio');
    }

    throw Exception('Error del servidor (${response.statusCode}): ${response.body}');
  }
}
