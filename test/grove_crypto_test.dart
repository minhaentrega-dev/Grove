import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/services/grove_backup_crypto.dart';
import 'package:grove/services/grove_storage_crypto.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GroveBackupCrypto', () {
    const plain = '{"trees":[{"name":"Álcool","relapses":[]}]}';
    const password = 'senha-forte-123';

    test('roundtrip encrypt/decrypt', () {
      final encrypted = GroveBackupCrypto.encryptBackup(plain, password);
      expect(GroveBackupCrypto.isEncryptedBackup(encrypted), isTrue);
      expect(encrypted.contains('Álcool'), isFalse);
      expect(GroveBackupCrypto.decryptBackup(encrypted, password), plain);
    });

    test('wrong password is rejected', () {
      final encrypted = GroveBackupCrypto.encryptBackup(plain, password);
      expect(GroveBackupCrypto.decryptBackup(encrypted, 'errada'), isNull);
    });

    test('tampered ciphertext is rejected', () {
      final encrypted = GroveBackupCrypto.encryptBackup(plain, password);
      final envelope = jsonDecode(encrypted) as Map<String, dynamic>;
      final data = envelope['data'] as String;
      envelope['data'] = (data[0] == 'A' ? 'B' : 'A') + data.substring(1);
      expect(
        GroveBackupCrypto.decryptBackup(jsonEncode(envelope), password),
        isNull,
      );
    });

    test('plain backup is not detected as encrypted', () {
      expect(GroveBackupCrypto.isEncryptedBackup(plain), isFalse);
      expect(GroveBackupCrypto.decryptBackup(plain, password), isNull);
    });
  });

  group('GroveStorageCrypto', () {
    const channel = MethodChannel('com.grove.app/crypto');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('legacy plaintext passes through decrypt', () async {
      expect(await GroveStorageCrypto.decrypt('{"name":"x"}'), '{"name":"x"}');
      expect(GroveStorageCrypto.isEncrypted('{"name":"x"}'), isFalse);
      expect(GroveStorageCrypto.isEncrypted('v3:aa:bb'), isTrue);
    });

    test('encrypt/decrypt go through the platform channel', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final text = (call.arguments as Map)['text'] as String;
            return switch (call.method) {
              'encrypt' => 'v3:iv:$text',
              'decrypt' => text.replaceFirst('v3:iv:', ''),
              _ => null,
            };
          });
      final encrypted = await GroveStorageCrypto.encrypt('{"name":"x"}');
      expect(encrypted, 'v3:iv:{"name":"x"}');
      expect(await GroveStorageCrypto.decrypt(encrypted), '{"name":"x"}');
    });

    test('encrypt throws instead of falling back to plaintext', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => null);
      expect(
        () => GroveStorageCrypto.encrypt('{"name":"x"}'),
        throwsStateError,
      );
    });
  });
}
