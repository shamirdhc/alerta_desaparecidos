import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ============================================================================
/// 🔐 LOCAL DATA CIPHER: PROTECCIÓN DE PII LOCAL EN DISPOSITIVO
/// ============================================================================
/// Cifra datos personales y médicos almacenados localmente (DNI, alergias,
/// teléfonos de emergencia, perfiles de menores/adultos mayores y llaves locales)
/// mediante flujo derivado HMAC-SHA256 CTR + etiqueta de integridad MAC,
/// manteniendo compatibilidad transparente con registros heredados.
class LocalDataCipher {
  static const String _deviceSecretKey = '_alerta_pnp_device_key_v1';
  static const String _encPrefix = 'ENC_V1:';

  static Future<Uint8List> _getOrCreateDeviceKey(SharedPreferences prefs) async {
    final existing = prefs.getString(_deviceSecretKey);
    if (existing != null && existing.isNotEmpty) {
      try {
        final decoded = base64Decode(existing);
        if (decoded.length == 32) return decoded;
      } catch (_) {}
    }

    final random = Random.secure();
    final keyBytes = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await prefs.setString(_deviceSecretKey, base64Encode(keyBytes));
    return keyBytes;
  }

  /// Deriva el bloque de flujo clave usando HMAC-SHA256(key, nonce || counter)
  static Uint8List _xorStream(Uint8List key, Uint8List nonce, Uint8List input) {
    final out = Uint8List(input.length);
    int offset = 0;
    int blockIndex = 0;

    while (offset < input.length) {
      final hmac = Hmac(sha256, key);
      final blockInput = Uint8List(nonce.length + 4);
      blockInput.setAll(0, nonce);
      blockInput[nonce.length] = (blockIndex >> 24) & 0xFF;
      blockInput[nonce.length + 1] = (blockIndex >> 16) & 0xFF;
      blockInput[nonce.length + 2] = (blockIndex >> 8) & 0xFF;
      blockInput[nonce.length + 3] = blockIndex & 0xFF;

      final digest = hmac.convert(blockInput).bytes;
      for (int i = 0; i < digest.length && offset < input.length; i++, offset++) {
        out[offset] = input[offset] ^ digest[i];
      }
      blockIndex++;
    }
    return out;
  }

  /// Cifra y autentica un texto plano para persistencia segura
  static Future<String> encryptPayload(
    String plaintext, {
    SharedPreferences? prefsOverride,
  }) async {
    if (plaintext.isEmpty) return '';
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    final key = await _getOrCreateDeviceKey(prefs);

    final random = Random.secure();
    final nonce = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final plainBytes = Uint8List.fromList(utf8.encode(plaintext));
    final cipherBytes = _xorStream(key, nonce, plainBytes);

    final macInput = Uint8List(nonce.length + cipherBytes.length);
    macInput.setAll(0, nonce);
    macInput.setAll(nonce.length, cipherBytes);
    final mac = Hmac(sha256, key).convert(macInput).bytes;

    final packed = <String, dynamic>{
      'n': base64Encode(nonce),
      'c': base64Encode(cipherBytes),
      'm': base64Encode(mac),
    };
    return '$_encPrefix${jsonEncode(packed)}';
  }

  /// Descifra y verifica integridad. Si el texto era heredado (texto plano), lo devuelve
  /// para permitir migración sin pérdida de datos.
  static Future<String?> decryptPayload(
    String? stored, {
    SharedPreferences? prefsOverride,
  }) async {
    if (stored == null || stored.isEmpty) return null;
    if (!stored.startsWith(_encPrefix)) {
      return stored; // Dato legado sin cifrar; será re-cifrado al guardar
    }

    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      final key = await _getOrCreateDeviceKey(prefs);

      final jsonStr = stored.substring(_encPrefix.length);
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final nonce = base64Decode(map['n'] as String);
      final cipherBytes = base64Decode(map['c'] as String);
      final expectedMac = base64Decode(map['m'] as String);

      final macInput = Uint8List(nonce.length + cipherBytes.length);
      macInput.setAll(0, nonce);
      macInput.setAll(nonce.length, cipherBytes);
      final actualMac = Hmac(sha256, key).convert(macInput).bytes;

      if (!_constantTimeEquals(actualMac, expectedMac)) {
        return null; // Integridad comprometida
      }

      final plainBytes = _xorStream(
        key,
        Uint8List.fromList(nonce),
        Uint8List.fromList(cipherBytes),
      );
      return utf8.decode(plainBytes);
    } catch (_) {
      return null;
    }
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
