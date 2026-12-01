import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../architecture/smart_cache.dart';
import 'device_capability_probe.dart';
import 'device_capability_snapshot.dart';

/// Nivel gráfico y de consumo de recursos resuelto para el equipo actual.
enum PerformanceTier {
  /// Equipos de gama básica (≤ 3 GB RAM, Android Go, ≤ 4 núcleos, ahorro térmico/batería o jank severo).
  low,

  /// Equipos de gama media (4–6 GB RAM, 6–8 núcleos estándar).
  medium,

  /// Equipos de gama alta (≥ 8 GB RAM, ≥ 90Hz, Performance Class >= 31 o escritorio potente).
  high,
}

/// Preferencia configurable por el usuario (por defecto [auto]).
enum PerformanceOverrideMode {
  auto,
  highQuality,
  balanced,
  lite,
}

/// Configuración inmutable de renderizado y memoria por perfil.
@immutable
class AdaptiveRenderConfig {
  final PerformanceTier tier;
  final bool enableBlur;
  final double blurScale;
  final bool enableCardFiligree;
  final bool enableAmbientAnimations;
  final bool enableHeavyShadows;
  final FilterQuality imageFilterQuality;
  final double imageMemCacheScale;
  final int flutterImageCacheMaxMb;
  final int flutterImageCacheMaxCount;
  final int memoryCacheCapacity;
  final double animationDurationScale;

  const AdaptiveRenderConfig({
    required this.tier,
    required this.enableBlur,
    required this.blurScale,
    required this.enableCardFiligree,
    required this.enableAmbientAnimations,
    required this.enableHeavyShadows,
    required this.imageFilterQuality,
    required this.imageMemCacheScale,
    required this.flutterImageCacheMaxMb,
    required this.flutterImageCacheMaxCount,
    required this.memoryCacheCapacity,
    required this.animationDurationScale,
  });

  factory AdaptiveRenderConfig.forTier(PerformanceTier tier) {
    switch (tier) {
      case PerformanceTier.high:
        return const AdaptiveRenderConfig(
          tier: PerformanceTier.high,
          enableBlur: true,
          blurScale: 1.0,
          enableCardFiligree: true,
          enableAmbientAnimations: true,
          enableHeavyShadows: true,
          imageFilterQuality: FilterQuality.high,
          imageMemCacheScale: 1.0,
          flutterImageCacheMaxMb: 140,
          flutterImageCacheMaxCount: 240,
          memoryCacheCapacity: 650,
          animationDurationScale: 1.0,
        );
      case PerformanceTier.medium:
        return const AdaptiveRenderConfig(
          tier: PerformanceTier.medium,
          enableBlur: true,
          blurScale: 0.72,
          enableCardFiligree: true,
          enableAmbientAnimations: true,
          enableHeavyShadows: true,
          imageFilterQuality: FilterQuality.medium,
          imageMemCacheScale: 0.80,
          flutterImageCacheMaxMb: 90,
          flutterImageCacheMaxCount: 140,
          memoryCacheCapacity: 400,
          animationDurationScale: 0.85,
        );
      case PerformanceTier.low:
        return const AdaptiveRenderConfig(
          tier: PerformanceTier.low,
          enableBlur: false,
          blurScale: 0.0,
          enableCardFiligree: false,
          enableAmbientAnimations: false,
          enableHeavyShadows: false,
          imageFilterQuality: FilterQuality.low,
          imageMemCacheScale: 0.58,
          flutterImageCacheMaxMb: 44,
          flutterImageCacheMaxCount: 70,
          memoryCacheCapacity: 180,
          animationDurationScale: 0.55,
        );
    }
  }

  /// Escala dimensiones `memCacheWidth` / `memCacheHeight` proporcionalmente a la RAM del equipo.
  int scaleMemCacheDimension(int requestedPx) {
    if (imageMemCacheScale >= 0.99 || requestedPx <= 160) return requestedPx;
    return (requestedPx * imageMemCacheScale).round().clamp(160, requestedPx);
  }

  Duration scaleDuration(Duration duration) {
    if (animationDurationScale >= 0.99) return duration;
    return Duration(
      milliseconds: (duration.inMilliseconds * animationDurationScale)
          .round()
          .clamp(60, duration.inMilliseconds),
    );
  }

  String get tierLabel {
    switch (tier) {
      case PerformanceTier.high:
        return 'Máxima Calidad (Gama Alta)';
      case PerformanceTier.medium:
        return 'Balanceado (Gama Media)';
      case PerformanceTier.low:
        return 'Fluidez Máxima (Modo Ligero)';
    }
  }

  String get shortBadge {
    switch (tier) {
      case PerformanceTier.high:
        return 'ALTA';
      case PerformanceTier.medium:
        return 'MEDIA';
      case PerformanceTier.low:
        return 'LIGERO';
    }
  }
}

/// Motor adaptativo de rendimiento por hardware y telemetría de FPS en tiempo real.
///
/// Características:
/// 1. Detección multi-señal Android/iOS/Web (RAM total, `isLowRamDevice`, núcleos, Hz,
///    Android Media Performance Class, ahorro de batería y estado térmico).
/// 2. Guardián de FPS en vivo (`SchedulerBinding.addTimingsCallback`): si el equipo
///    sufre caídas sostenidas de fluidez tras el arranque, desciende de nivel automáticamente.
/// 3. Ajuste dinámico de caché de imágenes (`PaintingBinding.imageCache`), LRU en RAM
///    (`SmartMemoryCache`), blurs GPU, micro-texturas vectoriales y animaciones en bucle.
class AdaptivePerformanceService extends ChangeNotifier {
  AdaptivePerformanceService._();

  static final AdaptivePerformanceService instance =
      AdaptivePerformanceService._();

  static const String _overridePrefKey = 'adaptive_perf_override_mode';
  static const int _warmupFramesToIgnore = 12;
  static const int _jankWindowSize = 12;
  static const int _slowFrameThresholdMs = 36;

  PerformanceOverrideMode _overrideMode = PerformanceOverrideMode.auto;
  PerformanceTier _hardwareTier = PerformanceTier.medium;
  PerformanceTier _effectiveTier = PerformanceTier.medium;
  DeviceHardwareSnapshot _snapshot = DeviceHardwareSnapshot.unknown;
  AdaptiveRenderConfig _config =
      AdaptiveRenderConfig.forTier(PerformanceTier.medium);

  bool _initialized = false;
  bool _timingsHookAttached = false;
  bool _autoDowngradedForJank = false;
  int _observedFrames = 0;
  final ListQueue<double> _recentFrameMs = ListQueue<double>();
  double _lastAvgFrameMs = 16.6;

  PerformanceOverrideMode get overrideMode => _overrideMode;
  PerformanceTier get hardwareTier => _hardwareTier;
  PerformanceTier get effectiveTier => _effectiveTier;
  DeviceHardwareSnapshot get snapshot => _snapshot;
  AdaptiveRenderConfig get config => _config;
  bool get isInitialized => _initialized;
  bool get autoDowngradedForJank => _autoDowngradedForJank;
  double get lastAvgFrameMs => _lastAvgFrameMs;

  static AdaptiveRenderConfig get currentConfig => instance._config;

  /// Inicia un ciclo continuo solo si la gama actual permite animaciones ambientales.
  static void repeatIfAmbient(
    AnimationController controller, {
    bool reverse = false,
    double restValue = 0.0,
  }) {
    if (currentConfig.enableAmbientAnimations) {
      controller.repeat(reverse: reverse);
    } else {
      controller.value = restValue;
    }
  }

  /// Inicializa preferencias guardadas, sonda de hardware y monitor de FPS.
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_overridePrefKey);
      _overrideMode = PerformanceOverrideMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => PerformanceOverrideMode.auto,
      );
    } catch (_) {}

    _attachJankWatchdog();

    try {
      _snapshot = await probeDeviceHardware();
      _hardwareTier = classifyHardware(_snapshot);
    } catch (_) {
      _hardwareTier = PerformanceTier.medium;
    }

    _recomputeEffectiveTier(notify: true);
    _initialized = true;
  }

  /// Clasificador determinístico puro (100% testeable en unit tests).
  @visibleForTesting
  static PerformanceTier classifyHardware(DeviceHardwareSnapshot s) {
    // 1. Degradación inmediata ante flags de bajos recursos, ahorro de energía o estrés térmico.
    if (s.isLowRamDevice ||
        s.isPowerSaveMode ||
        s.prefersReducedMotion ||
        s.thermalStatus >= 3) {
      return PerformanceTier.low;
    }

    // 2. Equipos de escritorio nativos / web con >= 8 núcleos (y sin señal de poca RAM).
    if (s.platformKind == 'desktop') {
      final cores = s.cpuCores ?? 4;
      return cores >= 6 ? PerformanceTier.high : PerformanceTier.medium;
    }

    final int? ram = s.totalRamMb;
    final int cores = s.cpuCores ?? 0;

    // En Web donde `deviceMemory` no existe (Safari/Firefox), clasificar conservadoramente por núcleos.
    if (s.platformKind == 'web') {
      if (ram != null && ram <= 3300) return PerformanceTier.low;
      if (cores > 0 && cores <= 4) {
        return (ram != null && ram >= 6144)
            ? PerformanceTier.medium
            : PerformanceTier.low;
      }
      if ((ram != null && ram >= 7500) || cores >= 8) {
        return PerformanceTier.high;
      }
      return PerformanceTier.medium;
    }

    // Android / iOS nativo
    if (ram != null && ram > 0) {
      // Android reporta ~3,500–3,800 MB útiles en dispositivos de 4 GB y ≤ 2,900 MB en 3 GB.
      if (ram <= 3250) return PerformanceTier.low;
      if (cores > 0 && cores <= 4 && ram < 4500) return PerformanceTier.low;

      if (s.mediaPerformanceClass >= 31 ||
          ram >= 6500 ||
          (s.hasHighRefreshDisplay && ram >= 5400 && cores >= 8)) {
        return PerformanceTier.high;
      }
      return PerformanceTier.medium;
    }

    // Fallback cuando la plataforma no expone RAM total (ej. iOS por defecto moderno)
    if (s.platformKind == 'ios') {
      return PerformanceTier.high;
    }
    if (cores > 0 && cores <= 4) return PerformanceTier.low;
    if (s.mediaPerformanceClass >= 31 || s.hasHighRefreshDisplay) {
      return PerformanceTier.high;
    }
    return PerformanceTier.medium;
  }

  /// Permite al usuario cambiar manualmente el perfil de rendimiento (o volver a Automático).
  Future<void> setOverrideMode(PerformanceOverrideMode mode) async {
    if (_overrideMode == mode) return;
    _overrideMode = mode;
    if (mode != PerformanceOverrideMode.auto) {
      _autoDowngradedForJank = false;
    }
    _recomputeEffectiveTier(notify: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_overridePrefKey, mode.name);
    } catch (_) {}
  }

  void _recomputeEffectiveTier({bool notify = true}) {
    PerformanceTier resolved;
    switch (_overrideMode) {
      case PerformanceOverrideMode.auto:
        resolved = _hardwareTier;
        if (_autoDowngradedForJank) {
          resolved = resolved == PerformanceTier.high
              ? PerformanceTier.medium
              : PerformanceTier.low;
        }
        break;
      case PerformanceOverrideMode.highQuality:
        resolved = PerformanceTier.high;
        break;
      case PerformanceOverrideMode.balanced:
        resolved = PerformanceTier.medium;
        break;
      case PerformanceOverrideMode.lite:
        resolved = PerformanceTier.low;
        break;
    }

    final changed = resolved != _effectiveTier;
    _effectiveTier = resolved;
    _config = AdaptiveRenderConfig.forTier(resolved);
    _applyRuntimeMemoryBudgets();

    if (notify && changed) {
      notifyListeners();
    } else if (notify) {
      notifyListeners();
    }
  }

  void _applyRuntimeMemoryBudgets() {
    try {
      final cache = PaintingBinding.instance.imageCache;
      cache.maximumSizeBytes = _config.flutterImageCacheMaxMb * 1024 * 1024;
      cache.maximumSize = _config.flutterImageCacheMaxCount;
    } catch (_) {}

    SmartMemoryCache.shared.updateMaxCapacity(_config.memoryCacheCapacity);
  }

  void _attachJankWatchdog() {
    if (_timingsHookAttached) return;
    _timingsHookAttached = true;
    try {
      SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    } catch (_) {}
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _observedFrames++;
      if (_observedFrames <= _warmupFramesToIgnore) continue;

      final double frameMs = t.totalSpan.inMicroseconds / 1000.0;
      // Ignorar frames inactivos gigantes de pausa en segundo plano (> 400ms)
      if (frameMs > 400.0) continue;

      if (_recentFrameMs.length >= _jankWindowSize) {
        _recentFrameMs.removeFirst();
      }
      _recentFrameMs.addLast(frameMs);
    }

    if (_recentFrameMs.isEmpty) return;
    final avg =
        _recentFrameMs.reduce((a, b) => a + b) / _recentFrameMs.length;
    _lastAvgFrameMs = avg;

    // Auto-degradación inteligente de una sola vía por sesión si hay jank sostenido en modo Automático
    if (_overrideMode == PerformanceOverrideMode.auto &&
        !_autoDowngradedForJank &&
        _effectiveTier != PerformanceTier.low &&
        _recentFrameMs.length >= _jankWindowSize) {
      final slowFrames = _recentFrameMs
          .where((ms) => ms > _slowFrameThresholdMs)
          .length;
      if (slowFrames >= 6 || avg > 34.0) {
        _autoDowngradedForJank = true;
        _recentFrameMs.clear();
        _recomputeEffectiveTier(notify: true);
      }
    }
  }

  /// Permite probar o restaurar el estado en pruebas unitarias/widgets.
  @visibleForTesting
  void setTestTier(PerformanceTier tier) {
    _hardwareTier = tier;
    _overrideMode = PerformanceOverrideMode.auto;
    _autoDowngradedForJank = false;
    _effectiveTier = tier;
    _config = AdaptiveRenderConfig.forTier(tier);
    notifyListeners();
  }
}

/// Acceso ergonómico y reactivo al perfil gráfico actual desde cualquier Widget.
extension AdaptivePerformanceBuildContextX on BuildContext {
  AdaptiveRenderConfig get perf {
    try {
      return Provider.of<AdaptivePerformanceService>(this, listen: true).config;
    } catch (_) {
      return AdaptivePerformanceService.instance.config;
    }
  }
}
