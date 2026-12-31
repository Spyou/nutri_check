import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  /// Reading before a .env file is loaded throws, so check first.
  static String? _read(String key, {String? fallback}) =>
      dotenv.isInitialized ? dotenv.maybeGet(key, fallback: fallback) : fallback;

  /// Groq API key, for meal photos and written tips. Get one at
  /// https://console.groq.com/keys.
  static String get groqApiKey {
    final fromDotenv = _read('GROQ_API_KEY') ?? '';
    if (fromDotenv.isNotEmpty) return fromDotenv;
    return const String.fromEnvironment('GROQ_API_KEY', defaultValue: '');
  }

  /// Cloudinary cloud name (from the Cloudinary dashboard, e.g. `dxyz123`).
  static String get cloudinaryCloudName =>
      _read('CLOUDINARY_CLOUD_NAME') ?? '';

  /// Name of an UNSIGNED upload preset configured in the Cloudinary
  /// console (Settings → Upload → Add upload preset → Signing: Unsigned).
  static String get cloudinaryUploadPreset =>
      _read('CLOUDINARY_UPLOAD_PRESET') ?? '';

  static bool get hasCloudinary =>
      cloudinaryCloudName.isNotEmpty && cloudinaryUploadPreset.isNotEmpty;
}
