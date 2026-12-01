import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Canal de distribución activo de la aplicación.
enum StoreChannel {
  directOta,
  playStore,
  appStore,
  web,
}

/// Detecta de forma determinista el canal de distribución (`playStore`,
/// `appStore`, `directOta`, `web`) para garantizar estricto cumplimiento
/// de las políticas de Google Play y Apple App Store (por ejemplo, desactivar
/// descargas o prompts de auto-actualización APK fuera del canal `directOta`).
class AppDistribution {
  AppDistribution._();

  static const MethodChannel _channel = MethodChannel(
    'com.shamirdhc.alerta_desaparecidos/device_capability',
  );

  static const String _envChannel = String.fromEnvironment('STORE_CHANNEL');

  static StoreChannel? _cachedChannel;
  static StoreChannel? _testOverride;
  static bool _initialized = false;

  static StoreChannel get current {
    if (_testOverride != null) return _testOverride!;
    if (_cachedChannel != null) return _cachedChannel!;
    if (kIsWeb) return StoreChannel.web;
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return StoreChannel.appStore;
    }
    final env = _parseEnvChannel(_envChannel);
    if (env != null) return env;
    return StoreChannel.directOta;
  }

  /// Verdadero cuando se ejecuta en Google Play Store o Apple App Store.
  static bool get isManagedStore =>
      current == StoreChannel.playStore || current == StoreChannel.appStore;

  /// Verdadero únicamente para el flavor Android de distribución directa (`directOta`).
  static bool get supportsInAppApkOta =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      current == StoreChannel.directOta;

  /// Inicializa el canal consultando la configuración nativa de recursos del flavor.
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (kIsWeb) {
      _cachedChannel = StoreChannel.web;
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      _cachedChannel = StoreChannel.appStore;
      return;
    }

    final env = _parseEnvChannel(_envChannel);
    if (env != null) {
      _cachedChannel = env;
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _channel
            .invokeMapMethod<String, dynamic>('getDistributionChannel')
            .timeout(const Duration(milliseconds: 120));
        if (raw != null && raw['isPlayStoreDistribution'] == true) {
          _cachedChannel = StoreChannel.playStore;
          return;
        }
      } catch (e) {
        debugPrint('ℹ️ [Distribution] Fallback canal nativo: $e');
      }
      _cachedChannel = StoreChannel.directOta;
    }
  }

  static StoreChannel? _parseEnvChannel(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'play_store':
      case 'playstore':
        return StoreChannel.playStore;
      case 'app_store':
      case 'appstore':
      case 'ios':
        return StoreChannel.appStore;
      case 'direct_ota':
      case 'directota':
        return StoreChannel.directOta;
      case 'web':
        return StoreChannel.web;
      default:
        return null;
    }
  }

  @visibleForTesting
  static void debugOverrideChannel(StoreChannel? channel) {
    _testOverride = channel;
  }
}
