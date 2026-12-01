import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_env.dart';
import '../../services/session_service.dart';

/// Cliente seguro para invocar el proxy Gemini en Firebase Cloud Functions.
/// Evita exponer claves Gemini en el cliente cuando el servidor tiene
/// configurada la variable de entorno `GEMINI_API_KEY`.
class GeminiProxyClient {
  static bool _serverProxyUnavailable = false;

  static Uri get _endpointUri => Uri.parse(
        '${AppEnv.cloudFunctionsBaseUrl}/geminiSecureProxy',
      );

  /// Llama a la Cloud Function `geminiSecureProxy` con Firebase ID Token.
  /// Retorna `null` si el proxy no está desplegado o no tiene clave configurada,
  /// permitiendo un fallback transparente.
  static Future<Map<String, dynamic>?> invoke({
    required String action,
    required Map<String, dynamic> payload,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (_serverProxyUnavailable) return null;

    try {
      final user = await SessionService.ensureFirebaseAuth();
      final idToken = await user?.getIdToken();
      if (idToken == null || idToken.isEmpty) return null;

      final response = await http
          .post(
            _endpointUri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'action': action,
              ...payload,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 501 || response.statusCode == 404) {
        _serverProxyUnavailable = true;
        return null;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('⚠️ [GeminiProxy] Fallback a modo local: $e');
    }
    return null;
  }

  /// Solicita moderación de comentario al proxy seguro.
  static Future<Map<String, dynamic>?> moderateComment(String text) {
    return invoke(
      action: 'moderate_comment',
      payload: {'text': text},
      timeout: const Duration(seconds: 12),
    );
  }

  /// Solicita extracción OCR/IA de Nota de Alerta PNP al proxy seguro.
  static Future<Map<String, dynamic>?> extractNotaAlerta(
    Uint8List imageBytes, {
    String mimeType = 'image/jpeg',
  }) {
    return invoke(
      action: 'extract_nota',
      payload: {
        'mimeType': mimeType,
        'imageBase64': base64Encode(imageBytes),
      },
      timeout: const Duration(seconds: 22),
    );
  }

  /// Solicita orientación IA al proxy seguro.
  static Future<String?> chatGuidance({
    required String prompt,
  }) async {
    final res = await invoke(
      action: 'chat_guidance',
      payload: {'prompt': prompt},
      timeout: const Duration(seconds: 16),
    );
    final text = res?['text']?.toString().trim();
    return (text != null && text.isNotEmpty) ? text : null;
  }

  /// Reinicia el cache de disponibilidad (útil en tests).
  @visibleForTesting
  static void resetAvailabilityCache() {
    _serverProxyUnavailable = false;
  }
}
