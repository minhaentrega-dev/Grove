import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Encrypts habit JSON at rest via the Android Keystore
/// (see GroveCrypto.kt). Stored values look like
/// "v3:<base64 iv>:<base64 ciphertext>".
///
/// Web has no Keystore, so values stay plaintext there — the web build
/// is a demo; sensitive use should be the Android app.
class GroveStorageCrypto {
  GroveStorageCrypto._();

  static const _channel = MethodChannel('com.grove.app/crypto');
  static const String prefix = 'v3:';

  static bool isEncrypted(String value) => value.startsWith(prefix);

  /// Throws when encryption is unavailable on Android: silently falling
  /// back to plaintext would defeat the point.
  static Future<String> encrypt(String plain) async {
    if (kIsWeb) return plain;
    final result = await _channel.invokeMethod<String>('encrypt', {
      'text': plain,
    });
    if (result == null || !isEncrypted(result)) {
      throw StateError('Storage encryption unavailable');
    }
    return result;
  }

  /// Returns plaintext (legacy values pass through unchanged), or null
  /// when an encrypted value cannot be decrypted.
  static Future<String?> decrypt(String value) async {
    if (!isEncrypted(value)) return value;
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('decrypt', {'text': value});
    } catch (_) {
      return null;
    }
  }
}
