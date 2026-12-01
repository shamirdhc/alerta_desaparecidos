import 'dart:js_interop';
import 'dart:ui' as ui;
import 'device_capability_snapshot.dart';

@JS('navigator.hardwareConcurrency')
external JSNumber? get _hwConcurrency;

@JS('navigator.deviceMemory')
external JSNumber? get _deviceMemoryGb;

@JS('navigator.userAgent')
external JSString? get _userAgent;

@JS('window.screen.width')
external JSNumber? get _screenWidth;

@JS('window.matchMedia')
external _JSMediaQueryList? _matchMedia(JSString query);

extension type _JSMediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

Future<DeviceHardwareSnapshot> platformProbeDeviceHardware() async {
  bool reducedMotion =
      ui.PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
  try {
    final mql = _matchMedia('(prefers-reduced-motion: reduce)'.toJS);
    if (mql != null && mql.matches) {
      reducedMotion = true;
    }
  } catch (_) {}

  int? cpuCores;
  try {
    cpuCores = _hwConcurrency?.toDartInt;
  } catch (_) {}

  int? totalRamMb;
  try {
    final gb = _deviceMemoryGb?.toDartDouble;
    if (gb != null && gb > 0) {
      totalRamMb = (gb * 1024).round();
    }
  } catch (_) {}

  bool isMobileBrowser = false;
  try {
    final ua = (_userAgent?.toDart ?? '').toLowerCase();
    final sw = _screenWidth?.toDartInt ?? 1280;
    isMobileBrowser =
        ua.contains('android') || ua.contains('iphone') || ua.contains('mobile') || sw < 768;
  } catch (_) {}

  return DeviceHardwareSnapshot(
    platformKind: 'web',
    deviceLabel: isMobileBrowser ? 'Navegador Móvil PWA' : 'Navegador Web Escritorio',
    totalRamMb: totalRamMb,
    isLowRamDevice: totalRamMb != null && totalRamMb <= 3072,
    cpuCores: cpuCores,
    refreshRateHz: 60.0,
    prefersReducedMotion: reducedMotion,
    isPhysicalDevice: true,
  );
}
