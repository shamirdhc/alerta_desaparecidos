import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/core/utils/app_logger.dart';
import 'package:alerta_desaparecidos/domain/entities/desaparecido.dart';
import 'package:alerta_desaparecidos/services/app_update_service.dart';
import 'package:alerta_desaparecidos/services/gemini_comment_moderator_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('GeminiCommentModeratorService Local Guardrails', () {
    test('rejects empty comments', () async {
      final result = await GeminiCommentModeratorService.moderateComment('   ');
      expect(result.aprobado, isFalse);
    });

    test('rejects victim-blaming and revictimization phrases immediately', () async {
      final res1 = await GeminiCommentModeratorService.moderateComment(
        'Seguro se fue con el novio de juerga',
      );
      expect(res1.aprobado, isFalse);
      expect(res1.motivo, isNotEmpty);

      final res2 = await GeminiCommentModeratorService.moderateComment(
        'Puuuuta madre dejen de buscar ya fue',
      );
      expect(res2.aprobado, isFalse);
    });

    test('accepts respectful clue messages in Spanish and Quechua', () async {
      final res = await GeminiCommentModeratorService.moderateComment(
        'Lo vi ayer cerca del mercado central con casaca azul',
      );
      expect(res.aprobado, isTrue);

      final resQu = await GeminiCommentModeratorService.moderateComment(
        'Qayna rikurqani llaqta plazapi, tayta mamanta yanapachun',
      );
      expect(resQu.aprobado, isTrue);
    });
  });

  group('AppUpdateService Version & SHA-256 Evaluation', () {
    test('detects newer semver or build number and parses sha256', () {
      const validSha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final info = AppUpdateService.evaluateRemoteConfig(
        {
          'version': '1.0.9',
          'build_number': 9,
          'force_update': true,
          'sha256': '  $validSha  ',
          'apk_url': 'https://example.com/app.apk',
        },
        currentVersion: '1.0.8',
        currentBuild: 8,
      );

      expect(info.hasUpdate, isTrue);
      expect(info.forceUpdate, isTrue);
      expect(info.sha256, equals(validSha));
      expect(info.latestBuild, equals(9));
    });

    test('returns noUpdate when installed version and build match latest', () {
      final info = AppUpdateService.evaluateRemoteConfig(
        {
          'version': '1.0.8',
          'build_number': 8,
        },
        currentVersion: '1.0.8',
        currentBuild: 8,
      );

      expect(info.hasUpdate, isFalse);
    });

    test('selects per-ABI lightweight APK and SHA-256 matching device ABIs', () {
      const arm64Sha =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const armv7Sha =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      final remote = {
        'version': '1.1.0',
        'build_number': 10,
        'apk_url': 'https://example.com/universal.apk',
        'sha256': 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
        'abi_artifacts': {
          'arm64-v8a': {
            'url': 'https://example.com/arm64-v8a.apk',
            'sha256': arm64Sha,
          },
          'armeabi-v7a': {
            'url': 'https://example.com/armeabi-v7a.apk',
            'sha256': armv7Sha,
          },
        },
      };

      final arm64Info = AppUpdateService.evaluateRemoteConfig(
        remote,
        currentVersion: '1.0.9',
        currentBuild: 9,
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(arm64Info.apkUrl, equals('https://example.com/arm64-v8a.apk'));
      expect(arm64Info.sha256, equals(arm64Sha));

      final armv7Info = AppUpdateService.evaluateRemoteConfig(
        remote,
        currentVersion: '1.0.9',
        currentBuild: 9,
        supportedAbis: const ['armeabi-v7a'],
      );
      expect(armv7Info.apkUrl, equals('https://example.com/armeabi-v7a.apk'));
      expect(armv7Info.sha256, equals(armv7Sha));

      final fallbackInfo = AppUpdateService.evaluateRemoteConfig(
        remote,
        currentVersion: '1.0.9',
        currentBuild: 9,
        supportedAbis: const ['mips'],
      );
      expect(fallbackInfo.apkUrl, equals('https://example.com/universal.apk'));
    });

    test('builds cache-busted OTA URL and versioned destination filename', () {
      expect(
        AppUpdateService.buildCacheBustedApkUrl(
          'https://storage.googleapis.com/bucket/alerta_desaparecidos_arm64-v8a.apk',
          version: '1.1.6',
          build: 16,
        ),
        equals(
          'https://storage.googleapis.com/bucket/alerta_desaparecidos_arm64-v8a.apk?v=16_1.1.6',
        ),
      );
      expect(
        AppUpdateService.buildDestinationFilename(version: '1.1.6', build: 16),
        equals('alerta_desaparecidos_v1.1.6_b16.apk'),
      );
    });
  });

  group('AppLogger PII Redaction & Desaparecido Schema', () {
    test('AppLogger.redactPii masks emails and Peruvian phone numbers', () {
      final masked = AppLogger.redactPii(
        'Usuario shamirdhc2022@gmail.com tel +51948269740 reportó pista 987654321',
      );
      expect(masked, contains('***@gmail.com'));
      expect(masked, isNot(contains('shamirdhc2022')));
      expect(masked, isNot(contains('948269740')));
      expect(masked, isNot(contains('987654321')));
      expect(masked, contains('9740'));
      expect(masked, contains('4321'));
    });

    test('Desaparecido maps commentsCount cleanly between map and entity', () {
      final caso = Desaparecido.fromMap(
        {
          'nombres': 'JUAN',
          'apellidos': 'PEREZ',
          'estado': 'activo',
          'commentsCount': 14,
        },
        'doc_123',
      );

      expect(caso.commentsCount, equals(14));
      expect(caso.toMap()['commentsCount'], equals(14));
      expect(caso.copyWith(commentsCount: 15).commentsCount, equals(15));
    });
  });
}
