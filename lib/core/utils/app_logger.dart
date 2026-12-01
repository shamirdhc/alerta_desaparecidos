import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

/// Logger estructurado por entorno (`debug` / `info` / `warn` / `error`).
/// En builds de producción (`kReleaseMode`), suprime trazas verbosas de debug
/// y enmascara PII accidental antes de emitir salida de diagnóstico.
class AppLogger {
  AppLogger._();

  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@([a-zA-Z0-9.-]+\.[a-zA-Z]{2,})',
  );
  static final RegExp _phoneRegex = RegExp(r'(?<!\d)(\+?\d{7,15})(?!\d)');

  /// Enmascara correos y números telefónicos en mensajes de registro.
  static String redactPii(String input) {
    var safe = input.replaceAllMapped(_emailRegex, (m) => '***@${m.group(1)}');
    safe = safe.replaceAllMapped(_phoneRegex, (m) {
      final raw = m.group(1)!;
      if (raw.length <= 4) return '****';
      return '${'*' * (raw.length - 4)}${raw.substring(raw.length - 4)}';
    });
    return safe;
  }

  static void debug(String tag, String message) {
    if (!kReleaseMode) {
      debugPrint('[$tag] ${redactPii(message)}');
    }
  }

  static void info(String tag, String message) {
    if (!kReleaseMode) {
      debugPrint('ℹ️ [$tag] ${redactPii(message)}');
    } else {
      developer.log(redactPii(message), name: tag, level: 800);
    }
  }

  static void warn(String tag, String message) {
    developer.log(redactPii(message), name: tag, level: 900);
    if (!kReleaseMode) {
      debugPrint('⚠️ [$tag] ${redactPii(message)}');
    }
  }

  static void error(
    String tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    developer.log(
      redactPii(message),
      name: tag,
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
    if (!kReleaseMode) {
      debugPrint('❌ [$tag] ${redactPii(message)}${error != null ? ' -> $error' : ''}');
    }
  }
}
