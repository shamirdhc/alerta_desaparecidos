import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/core/security/local_data_cipher.dart';

void main() {
  group('LocalDataCipher Security Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('encryptPayload + decryptPayload roundtrip restores original UTF-8 PII', () async {
      const sensitiveJson = '{"nombres":"Mateo Sebasti\u00e1n","dni":"71234567","sangre":"O+","alergias":"Penicilina"}';

      final encrypted = await LocalDataCipher.encryptPayload(sensitiveJson);
      expect(encrypted, startsWith('ENC_V1:'));
      expect(encrypted, isNot(contains('71234567')));
      expect(encrypted, isNot(contains('Mateo')));

      final decrypted = await LocalDataCipher.decryptPayload(encrypted);
      expect(decrypted, equals(sensitiveJson));
    });

    test('decryptPayload returns null for tampered ciphertext/HMAC', () async {
      const secret = 'AIzaSyFakeKeyForUnitTestOnly1234567890';
      final encrypted = await LocalDataCipher.encryptPayload(secret);
      const prefix = 'ENC_V1:';
      expect(encrypted, startsWith(prefix));

      final packed = jsonDecode(encrypted.substring(prefix.length)) as Map<String, dynamic>;
      final bytes = base64Decode(packed['c'] as String);
      bytes[0] = bytes[0] ^ 0xFF;
      packed['c'] = base64Encode(bytes);
      final tampered = '$prefix${jsonEncode(packed)}';

      final decrypted = await LocalDataCipher.decryptPayload(tampered);
      expect(decrypted, isNull);
    });

    test('decryptPayload supports backwards-compatible legacy plaintext payloads', () async {
      const legacyPlaintext = '[{"id":"demo_1","nombre":"Legacy"}]';
      final decoded = await LocalDataCipher.decryptPayload(legacyPlaintext);
      expect(decoded, equals(legacyPlaintext));
    });

    test('two consecutive encryptions of same payload use distinct nonces', () async {
      const payload = 'same-sensitive-data';
      final first = await LocalDataCipher.encryptPayload(payload);
      final second = await LocalDataCipher.encryptPayload(payload);

      expect(first, isNot(equals(second)));
      expect(await LocalDataCipher.decryptPayload(first), equals(payload));
      expect(await LocalDataCipher.decryptPayload(second), equals(payload));
    });
  });
}
