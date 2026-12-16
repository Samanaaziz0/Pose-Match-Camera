import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_preferences/shared_preferences.dart';

import '../pose/pose_models.dart';
import 'pose_text.dart';

typedef AiResult = ({Uint8List bytes, String ext});

/// Reshapes a photo so the person takes a target pose.
/// 1) If an AI server link is saved (Colab, free), that is used.
/// 2) Otherwise Gemini is used, if a key is in firebase.env.json.
class AiPhotoService {
  static const _key = String.fromEnvironment('GEMINI_API_KEY');
  static const _model = String.fromEnvironment('GEMINI_MODEL',
      defaultValue: 'gemini-3.1-flash-image');

  static String serverUrl = '';
  static String serverToken = '';

  static bool get available => serverUrl.isNotEmpty || _key.isNotEmpty;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      serverUrl = prefs.getString('ai_server_url') ?? '';
      serverToken = prefs.getString('ai_server_token') ?? '';
    } catch (_) {}
  }

  static Future<void> saveServer(String url, String token) async {
    serverUrl = url.trim();
    serverToken = token.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ai_server_url', serverUrl);
      await prefs.setString('ai_server_token', serverToken);
    } catch (_) {}
  }

  static String _base() =>
      serverUrl.endsWith('/') ? serverUrl.substring(0, serverUrl.length - 1) : serverUrl;

  /// Returns null when the server answers, or a friendly problem message.
  static Future<String?> ping() async {
    if (serverUrl.isEmpty) return 'Enter the server link first.';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse('${_base()}/ping'));
      final res = await req.close().timeout(const Duration(seconds: 15));
      await res.drain<void>();
      return res.statusCode == 200
          ? null
          : 'The server answered ${res.statusCode}. Is the Colab notebook still running?';
    } catch (_) {
      return 'Could not reach the server. Check the link, and that Step 6 in Colab is still running.';
    } finally {
      client.close();
    }
  }

  static String _prompt(String description, bool hasReference, int skeletonNo) {
    final pose = description.isEmpty
        ? 'the pose shown in the stick figure'
        : 'this pose: $description';
    return 'Edit Image 1. Put the person in Image 1 into $pose '
        'Image $skeletonNo is a stick figure of the target pose: blue lines are '
        "the person's left arm and leg, red lines are the right arm and leg, "
        'green is the torso. Follow it closely. '
        '${hasReference ? 'Image 2 is the original pose photo, for reference only. ' : ''}'
        'Change only the position of the arms, legs, torso and head. Keep the '
        'person from Image 1 exactly the same in every other way: face, '
        'identity, skin tone, hair, clothing, body size and proportions. Keep '
        'the background, lighting and camera framing of Image 1 unchanged. Do '
        'not copy the person, face, clothing or background from the other '
        'images. Do not add text, makeup, filters or other people. Return '
        'only the edited image.';
  }

  /// Shrinks a photo so the request stays small and fast.
  static Future<Uint8List> _small(File f) async {
    final bytes = await f.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1024);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) throw Exception('Could not prepare the photo');
    return data.buffer.asUint8List();
  }

  static Map<String, dynamic> _img(Uint8List bytes) => {
    'inline_data': {'mime_type': 'image/png', 'data': base64Encode(bytes)},
  };

  static Future<AiResult> reshape({
    required File person,
    File? reference,
    File? inspirationFile,
    bool mirror = false,
    required PoseData targetPose,
  }) async {
    if (serverUrl.isNotEmpty) {
      final ref = inspirationFile ?? reference;
      if (ref == null) throw Exception('No inspiration photo was found.');
      return _reshapeOnServer(person, ref, mirror);
    }
    return _reshapeWithGemini(person, reference, targetPose);
  }

  // ---------- Free Colab server ----------
  static Future<AiResult> _reshapeOnServer(File person, File reference, bool mirror) async {
    final boundary = '----posematch${DateTime.now().microsecondsSinceEpoch}';
    final out = BytesBuilder();
    void addFile(String name, Uint8List bytes) {
      out.add(utf8.encode('--$boundary\r\n'
          'Content-Disposition: form-data; name="$name"; filename="$name.png"\r\n'
          'Content-Type: image/png\r\n\r\n'));
      out.add(bytes);
      out.add(utf8.encode('\r\n'));
    }

    addFile('person', await _small(person));
    addFile('reference', await _small(reference));
    out.add(utf8.encode('--$boundary\r\n'
        'Content-Disposition: form-data; name="mirror"\r\n\r\n'
        '${mirror ? '1' : '0'}\r\n'
        '--$boundary--\r\n'));
    final data = out.takeBytes();

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.postUrl(Uri.parse('${_base()}/reshape'));
      req.headers.set('X-Token', serverToken);
      req.headers.set('Content-Type', 'multipart/form-data; boundary=$boundary');
      req.contentLength = data.length;
      req.add(data);
      final res = await req.close().timeout(const Duration(seconds: 150));
      final body = await res.expand((c) => c).toList().timeout(const Duration(seconds: 150));
      if (res.statusCode != 200) {
        var message = utf8.decode(body, allowMalformed: true);
        try {
          final j = jsonDecode(message);
          if (j is Map && j['error'] != null) message = '${j['error']}';
        } catch (_) {}
        if (message.length > 160) message = message.substring(0, 160);
        throw Exception('AI server ${res.statusCode}: $message');
      }
      return (bytes: Uint8List.fromList(body), ext: 'png');
    } finally {
      client.close();
    }
  }

  // ---------- Gemini (needs billing) ----------
  static Future<AiResult> _reshapeWithGemini(
      File person, File? reference, PoseData targetPose) async {
    if (_key.isEmpty) throw Exception('No AI server link or Gemini key is set.');
    final skeleton = await skeletonPng(targetPose);
    final skeletonNo = reference == null ? 2 : 3;
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': _prompt(describePose(targetPose), reference != null, skeletonNo)},
            {'text': 'Image 1 (the person to edit):'},
            _img(await _small(person)),
            if (reference != null) ...[
              {'text': 'Image 2 (original pose photo, reference only):'},
              _img(await _small(reference)),
            ],
            {'text': 'Image $skeletonNo (stick figure of the target pose):'},
            _img(skeleton),
          ],
        },
      ],
      'generationConfig': {
        'responseModalities': ['TEXT', 'IMAGE'],
      },
    });

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.postUrl(Uri.parse(
          'https://generativelanguage.googleapis.com/v1/models/$_model:generateContent'));
      req.headers.set('x-goog-api-key', _key);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(body));
      final res = await req.close().timeout(const Duration(seconds: 90));
      final text = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 90));

      Map<String, dynamic> json = {};
      try {
        json = jsonDecode(text) as Map<String, dynamic>;
      } catch (_) {}

      if (res.statusCode != 200) {
        final error = json['error'];
        final message = error is Map ? '${error['message']}' : text;
        throw Exception('Gemini ${res.statusCode}: $message');
      }

      final candidates = json['candidates'];
      final first = candidates is List && candidates.isNotEmpty ? candidates.first : null;
      final content = first is Map ? first['content'] : null;
      final parts = content is Map && content['parts'] is List
          ? content['parts'] as List
          : const [];

      var note = '';
      for (final part in parts) {
        if (part is! Map) continue;
        final inline = part['inlineData'] ?? part['inline_data'];
        if (inline is Map && inline['data'] is String) {
          final mime = '${inline['mimeType'] ?? inline['mime_type'] ?? 'image/png'}';
          return (
          bytes: base64Decode(inline['data'] as String),
          ext: mime.contains('jpeg') ? 'jpg' : 'png',
          );
        }
        if (part['text'] is String) note = part['text'] as String;
      }
      throw Exception('Gemini did not return an image. $note');
    } finally {
      client.close();
    }
  }
}