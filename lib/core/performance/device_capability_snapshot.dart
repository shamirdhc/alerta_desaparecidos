import 'package:flutter/foundation.dart';

/// Instantánea inmutable de las capacidades de hardware y estado térmico/energético del equipo.
@immutable
class DeviceHardwareSnapshot {
  final String platformKind; // 'android' | 'ios' | 'web' | 'desktop' | 'unknown'
  final String deviceLabel;
  final int? totalRamMb;
  final int? availRamMb;
  final bool isLowRamDevice;
  final int? cpuCores;
  final double? refreshRateHz;
  final int mediaPerformanceClass;
  final int sdkInt;
  final bool isPowerSaveMode;
  final int thermalStatus;
  final bool prefersReducedMotion;
  final bool isPhysicalDevice;
  final List<String> supportedAbis;

  const DeviceHardwareSnapshot({
    required this.platformKind,
    required this.deviceLabel,
    this.totalRamMb,
    this.availRamMb,
    this.isLowRamDevice = false,
    this.cpuCores,
    this.refreshRateHz,
    this.mediaPerformanceClass = 0,
    this.sdkInt = 0,
    this.isPowerSaveMode = false,
    this.thermalStatus = 0,
    this.prefersReducedMotion = false,
    this.isPhysicalDevice = true,
    this.supportedAbis = const [],
  });

  static const DeviceHardwareSnapshot unknown = DeviceHardwareSnapshot(
    platformKind: 'unknown',
    deviceLabel: 'Dispositivo Estándar',
  );

  bool get hasHighRefreshDisplay => (refreshRateHz ?? 60.0) >= 89.0;

  double? get totalRamGb =>
      (totalRamMb != null && totalRamMb! > 0) ? totalRamMb! / 1024.0 : null;

  String get hardwareSummaryLine {
    final parts = <String>[];
    if (totalRamGb != null) {
      final roundedGb = totalRamGb! >= 1.0
          ? '${totalRamGb!.toStringAsFixed(totalRamGb! >= 4 ? 0 : 1)} GB RAM'
          : '${totalRamMb!} MB RAM';
      parts.add(roundedGb);
    }
    if (cpuCores != null && cpuCores! > 0) {
      parts.add('$cpuCores núcleos');
    }
    if (refreshRateHz != null && refreshRateHz! >= 89.0) {
      parts.add('${refreshRateHz!.round()}Hz');
    }
    if (mediaPerformanceClass >= 31) {
      parts.add('PC$mediaPerformanceClass');
    }
    if (parts.isEmpty) {
      return deviceLabel;
    }
    return parts.join(' • ');
  }
}
