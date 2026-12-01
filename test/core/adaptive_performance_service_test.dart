import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/core/architecture/smart_cache.dart';
import 'package:alerta_desaparecidos/core/performance/adaptive_performance_service.dart';
import 'package:alerta_desaparecidos/core/performance/device_capability_snapshot.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/glass_container.dart';

void main() {
  group('AdaptivePerformanceService Hardware Classification & Tuning', () {
    test('classifies Android Go / <= 3GB RAM / power save / thermal stress as low tier', () {
      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Entry Phone',
            totalRamMb: 2800,
            cpuCores: 4,
            isLowRamDevice: true,
          ),
        ),
        equals(PerformanceTier.low),
      );

      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Warm Mid Phone',
            totalRamMb: 6000,
            cpuCores: 8,
            isPowerSaveMode: true,
          ),
        ),
        equals(PerformanceTier.low),
      );

      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Hot Flagship',
            totalRamMb: 12000,
            cpuCores: 8,
            thermalStatus: 3,
          ),
        ),
        equals(PerformanceTier.low),
      );
    });

    test('classifies 4-6GB 8-core Android device as medium tier', () {
      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Redmi Mid',
            totalRamMb: 5600,
            cpuCores: 8,
            refreshRateHz: 60.0,
          ),
        ),
        equals(PerformanceTier.medium),
      );
    });

    test('classifies >= 8GB RAM, high refresh 120Hz, or Android Performance Class >= 31 as high tier', () {
      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Xiaomi Flagship',
            totalRamMb: 8192,
            cpuCores: 8,
            refreshRateHz: 120.0,
          ),
        ),
        equals(PerformanceTier.high),
      );

      expect(
        AdaptivePerformanceService.classifyHardware(
          const DeviceHardwareSnapshot(
            platformKind: 'android',
            deviceLabel: 'Pixel PC33',
            totalRamMb: 5600,
            cpuCores: 8,
            mediaPerformanceClass: 33,
          ),
        ),
        equals(PerformanceTier.high),
      );
    });

    test('AdaptiveRenderConfig scales memCache dimensions safely and disables blurs/filigree in low tier', () {
      final low = AdaptiveRenderConfig.forTier(PerformanceTier.low);
      final high = AdaptiveRenderConfig.forTier(PerformanceTier.high);

      expect(low.enableBlur, isFalse);
      expect(low.enableCardFiligree, isFalse);
      expect(low.enableAmbientAnimations, isFalse);
      expect(low.scaleMemCacheDimension(500), equals(290));
      expect(low.scaleMemCacheDimension(200), equals(160));

      expect(high.enableBlur, isTrue);
      expect(high.enableCardFiligree, isTrue);
      expect(high.enableAmbientAnimations, isTrue);
      expect(high.scaleMemCacheDimension(500), equals(500));
    });

    test('SmartMemoryCache dynamically shrinks LRU entries when maxCapacity drops', () {
      final cache = SmartMemoryCache<String, int>(maxCapacity: 10);
      for (int i = 0; i < 6; i++) {
        cache.set('k$i', i);
      }
      expect(cache.size, equals(6));
      cache.updateMaxCapacity(3);
      expect(cache.maxCapacity, equals(3));
      expect(cache.size, equals(3));
    });

    testWidgets('AdaptiveBackdropFilter omits BackdropFilter when tier is low and restores it on high', (tester) async {
      final svc = AdaptivePerformanceService.instance;
      svc.setTestTier(PerformanceTier.low);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdaptiveBackdropFilter(
            sigmaX: 12,
            sigmaY: 12,
            child: Text('ADAPTIVE_CHILD'),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('ADAPTIVE_CHILD'), findsOneWidget);

      svc.setTestTier(PerformanceTier.high);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdaptiveBackdropFilter(
            sigmaX: 12,
            sigmaY: 12,
            child: Text('ADAPTIVE_CHILD'),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsOneWidget);
      svc.setTestTier(PerformanceTier.medium);
    });
  });
}
