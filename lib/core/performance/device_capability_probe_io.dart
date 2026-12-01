import 'dart:io' show Platform;
import 'dart:ui' as ui;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'device_capability_snapshot.dart';

const MethodChannel _deviceCapabilityChannel = MethodChannel(
  'com.shamirdhc.alerta_desaparecidos/device_capability',
);

Future<DeviceHardwareSnapshot> platformProbeDeviceHardware() async {
  final accessibilityReduced =
      ui.PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;

  if (Platform.isAndroid) {
    int? totalRamMb;
    int? availRamMb;
    bool isLowRamDevice = false;
    int cpuCores = Platform.numberOfProcessors;
    double? refreshRateHz;
    int mediaPerformanceClass = 0;
    int sdkInt = 0;
    bool isPowerSaveMode = false;
    int thermalStatus = 0;
    bool isPhysicalDevice = true;
    List<String> supportedAbis = const [];
    String deviceLabel = 'Android';

    try {
      final raw = await _deviceCapabilityChannel
          .invokeMapMethod<String, dynamic>('getDeviceMetrics')
          .timeout(const Duration(milliseconds: 120));
      if (raw != null) {
        totalRamMb = (raw['totalRamMb'] as num?)?.toInt();
        availRamMb = (raw['availRamMb'] as num?)?.toInt();
        isLowRamDevice = raw['isLowRamDevice'] == true || raw['isLowMemoryNow'] == true;
        cpuCores = (raw['cpuCores'] as num?)?.toInt() ?? cpuCores;
        refreshRateHz = (raw['refreshRateHz'] as num?)?.toDouble();
        mediaPerformanceClass =
            (raw['mediaPerformanceClass'] as num?)?.toInt() ?? 0;
        sdkInt = (raw['sdkInt'] as num?)?.toInt() ?? 0;
        isPowerSaveMode = raw['isPowerSaveMode'] == true;
        thermalStatus = (raw['thermalStatus'] as num?)?.toInt() ?? 0;
        final model = raw['deviceModel']?.toString().trim() ?? '';
        if (model.isNotEmpty) deviceLabel = model;
        final abi = raw['primaryAbi']?.toString().trim() ?? '';
        if (abi.isNotEmpty) supportedAbis = [abi];
      }
    } catch (e) {
      debugPrint('ℹ️ [PerfProbe] Fallback sin MethodChannel Android: $e');
    }

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      isPhysicalDevice = androidInfo.isPhysicalDevice;
      if (supportedAbis.isEmpty && androidInfo.supportedAbis.isNotEmpty) {
        supportedAbis = androidInfo.supportedAbis;
      }
      if (sdkInt == 0) sdkInt = androidInfo.version.sdkInt;
      if (deviceLabel == 'Android') {
        final formatted = '${androidInfo.manufacturer} ${androidInfo.model}'.trim();
        if (formatted.isNotEmpty) deviceLabel = formatted;
      }
      if (totalRamMb == null || totalRamMb == 0) {
        isLowRamDevice = isLowRamDevice || androidInfo.isLowRamDevice;
      }
    } catch (_) {}

    return DeviceHardwareSnapshot(
      platformKind: 'android',
      deviceLabel: deviceLabel,
      totalRamMb: totalRamMb,
      availRamMb: availRamMb,
      isLowRamDevice: isLowRamDevice,
      cpuCores: cpuCores,
      refreshRateHz: refreshRateHz,
      mediaPerformanceClass: mediaPerformanceClass,
      sdkInt: sdkInt,
      isPowerSaveMode: isPowerSaveMode,
      thermalStatus: thermalStatus,
      prefersReducedMotion: accessibilityReduced,
      isPhysicalDevice: isPhysicalDevice,
      supportedAbis: supportedAbis,
    );
  }

  if (Platform.isIOS) {
    String label = 'iPhone / iPad';
    bool isPhysical = true;
    try {
      final iosInfo = await DeviceInfoPlugin().iosInfo;
      label = iosInfo.utsname.machine;
      isPhysical = iosInfo.isPhysicalDevice;
    } catch (_) {}
    return DeviceHardwareSnapshot(
      platformKind: 'ios',
      deviceLabel: label,
      cpuCores: Platform.numberOfProcessors,
      prefersReducedMotion: accessibilityReduced,
      isPhysicalDevice: isPhysical,
    );
  }

  // Escritorio nativo (Windows / macOS / Linux)
  return DeviceHardwareSnapshot(
    platformKind: 'desktop',
    deviceLabel: Platform.operatingSystem.toUpperCase(),
    cpuCores: Platform.numberOfProcessors,
    prefersReducedMotion: accessibilityReduced,
    isPhysicalDevice: true,
  );
}
