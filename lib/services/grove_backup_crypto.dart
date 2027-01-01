import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

/// Password-protected Grove backup envelope.
///
/// The plain backup is JSON with habit names, relapse reasons and notes,
/// so an exported file must not be readable by whoever finds it.
/// Format: AES-256-CBC (PKCS7) + HMAC-SHA256 over iv+ciphertext,
/// key stretched from the password with a random salt.
///
/// Envelope JSON:
/// {
///   "groveEncryptedBackup": 1,
///   "kdf": "sha256-iterated",
///   "iterations": 210000,
///   "salt": "<base64 16 bytes>",
///   "iv": "<base64 16 bytes>",
///   "mac": "<base64 HMAC-SHA256>",
///   "data": "<base64 ciphertext>"
/// }
class GroveBackupCrypto {
  GroveBackupCrypto._();

  static const int _iterations = 210000;
  static const String _marker = 'groveEncryptedBackup';

  static bool isEncryptedBackup(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> && decoded.containsKey(_marker);
    } catch (_) {
      return false;
    }
  }

  static String encryptBackup(String plainJson, String password) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final ivBytes = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final key = _deriveKey(password, salt, _iterations);
    final encrypter = enc.Encrypter(
      enc.AES(enc.Key(key), mode: enc.AESMode.cbc),
    );
    final encrypted = encrypter.encrypt(plainJson, iv: enc.IV(ivBytes));
    final mac = _mac(key, ivBytes, encrypted.bytes);
    return const JsonEncoder.withIndent('  ').convert({
      _marker: 1,
      'kdf': 'sha256-iterated',
      'iterations': _iterations,
      'salt': base64Encode(salt),
      'iv': base64Encode(ivBytes),
      'mac': base64Encode(mac),
      'data': encrypted.base64,
    });
  }

  /// Returns the plain backup JSON, or null when the password is wrong
  /// or the file was tampered with / is not an encrypted backup.
  static String? decryptBackup(String raw, String password) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          !decoded.containsKey(_marker)) {
        return null;
      }
      final iterations = decoded['iterations'] as int? ?? _iterations;
      final salt = base64Decode(decoded['salt'] as String);
      final ivBytes = base64Decode(decoded['iv'] as String);
      final expectedMac = base64Decode(decoded['mac'] as String);
      final cipherBytes = base64Decode(decoded['data'] as String);
      final key = _deriveKey(password, salt, iterations);
      final actualMac = _mac(key, ivBytes, cipherBytes);
      if (!_constantTimeEquals(expectedMac, actualMac)) return null;
      final encrypter = enc.Encrypter(
        enc.AES(enc.Key(key), mode: enc.AESMode.cbc),
      );
      return encrypter.decrypt(
        enc.Encrypted(cipherBytes),
        iv: enc.IV(Uint8List.fromList(ivBytes)),
      );
    } catch (_) {
      return null;
    }
  }

  static Uint8List _deriveKey(String password, List<int> salt, int iterations) {
    var hash = sha256.convert([...utf8.encode(password), ...salt]).bytes;
    for (var i = 1; i < iterations; i++) {
      hash = sha256.convert([...hash, ...salt]).bytes;
    }
    return Uint8List.fromList(hash);
  }

  static List<int> _mac(Uint8List key, List<int> iv, List<int> cipher) {
    final macKey = sha256.convert([...key, ...utf8.encode('grove-mac')]).bytes;
    return Hmac(sha256, macKey).convert([...iv, ...cipher]).bytes;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
