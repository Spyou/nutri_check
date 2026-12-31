import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/env_config.dart';

class GroqException implements Exception {
  final int status;
  const GroqException(this.status);
}

/// The one place that talks to Groq, for meal photos and written tips.
class Groq {
  static const _base = 'https://api.groq.com/openai/v1';
  static const _textModel = 'openai/gpt-oss-20b';
  static String _imageModel = 'qwen/qwen3.8-27b';

  static bool get isSetUp => EnvConfig.groqApiKey.isNotEmpty;

  static Map<String, String> get _headers => {
    'Authorization': 'Bearer ${EnvConfig.groqApiKey}',
    'Content-Type': 'application/json',
  };

  /// A short written answer, or null when anything goes wrong.
  static Future<String?> write(String prompt) async {
    if (!isSetUp) return null;
    try {
      final text = await _send({
        'model': _textModel,
        'reasoning_effort': 'low',
        // Includes the model's own thinking.
        'max_tokens': 600,
        'temperature': 0.6,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }, const Duration(seconds: 20));
      return text.trim().isEmpty ? null : text.trim();
    } catch (e) {
      if (kDebugMode) print('Groq text failed: $e');
      return null;
    }
  }

  static Future<String> readImage(String prompt, Uint8List jpeg) async {
    Future<String> ask() => _send({
      'model': _imageModel,
      'max_tokens': 1500,
      'temperature': 0.2,
      if (_imageModel.startsWith('qwen/')) 'reasoning_effort': 'none',
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {
                'url': 'data:image/jpeg;base64,${base64Encode(jpeg)}',
              },
            },
          ],
        },
      ],
    }, const Duration(seconds: 45));

    try {
      return await ask();
    } on GroqException catch (e) {
      // Groq retires models now and then. Without this, scanning would stay
      // broken until the next app update.
      final other = e.status == 404 ? await _otherImageModel() : null;
      if (other == null) rethrow;
      _imageModel = other;
      return ask();
    }
  }

  static Future<String?> _otherImageModel() async {
    final res = await http
        .get(Uri.parse('$_base/models'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    return res.statusCode == 200 ? pickImageModel(res.body, _imageModel) : null;
  }

  @visibleForTesting
  static String? pickImageModel(String modelList, String retired) {
    for (final m in (jsonDecode(modelList) as Map)['data'] as List) {
      final reads = (m as Map)['input_modalities'];
      final writes = m['output_modalities'];
      if (m['id'] != retired &&
          reads is List &&
          reads.contains('image') &&
          writes is List &&
          writes.contains('text')) {
        return m['id'] as String;
      }
    }
    return null;
  }

  static Future<String> _send(
    Map<String, dynamic> body,
    Duration timeout,
  ) async {
    final res = await http
        .post(
          Uri.parse('$_base/chat/completions'),
          headers: _headers,
          body: jsonEncode(body),
        )
        .timeout(timeout);
    if (res.statusCode != 200) {
      if (kDebugMode) print('Groq ${res.statusCode}: ${res.body}');
      throw GroqException(res.statusCode);
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
    return json['choices'][0]['message']['content'] as String;
  }
}
