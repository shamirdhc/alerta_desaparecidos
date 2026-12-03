import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/notification_preferences_sheet.dart';
import 'package:alerta_desaparecidos/services/app_update_service.dart';
import 'package:alerta_desaparecidos/services/fcm_notification_service.dart';
import 'package:alerta_desaparecidos/services/language_service.dart';
import 'package:alerta_desaparecidos/services/notification_history_service.dart';
import 'package:alerta_desaparecidos/services/notification_preferences_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await NotificationPreferencesService.instance.clearLocalPreferences();
    await NotificationHistoryService().clearHistory();
  });

  group('NotificationPreferencesService Granular Filtering & Topics', () {
    test('normalizes Peruvian department names for valid FCM topics', () {
      expect(
        NotificationPreferencesService.normalizeTopicDepartment('Áncash'),
        equals('ANCASH'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment('San Martín'),
        equals('SAN_MARTIN'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment('La Libertad'),
        equals('LA_LIBERTAD'),
      );
    });

    test('computes deterministic FCM topics for each scope and muted state', () {
      final prefs = NotificationPreferencesService.instance;

      prefs.debugSetState(
        notificationsEnabled: true,
        scope: AlertScope.myDepartment,
        amberCriticalEnabled: true,
        foundUpdatesEnabled: true,
      );
      expect(
        prefs.computeDesiredTopics(department: 'Apurímac'),
        equals({'alerts_amber', 'alerts_found', 'alerts_dept_APURIMAC'}),
      );

      prefs.debugSetState(scope: AlertScope.amberOnly, foundUpdatesEnabled: false);
      expect(
        prefs.computeDesiredTopics(department: 'Lima'),
        equals({'alerts_amber'}),
      );

      prefs.debugSetState(notificationsEnabled: false);
      expect(prefs.computeDesiredTopics(department: 'Lima'), isEmpty);
    });

    test('respects department filter, found updates, and quiet hours while preserving AMBER', () {
      final prefs = NotificationPreferencesService.instance;
      prefs.debugSetState(
        notificationsEnabled: true,
        scope: AlertScope.myDepartment,
        amberCriticalEnabled: true,
        foundUpdatesEnabled: false,
        quietHoursEnabled: true,
      );

      final night = DateTime(2026, 11, 27, 23, 30);
      final day = DateTime(2026, 11, 27, 14, 0);

      expect(prefs.isCurrentlyInQuietHours(night), isTrue);
      expect(prefs.isCurrentlyInQuietHours(DateTime(2026, 11, 27, 6, 45)), isTrue);
      expect(prefs.isCurrentlyInQuietHours(day), isFalse);

      // Mismo departamento en horario diurno -> sí muestra
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'new_missing_person',
          caseDepartment: 'APURÍMAC',
          userDepartment: 'Apurimac',
          now: day,
        ),
        isTrue,
      );

      // Otro departamento -> filtrado
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'new_missing_person',
          caseDepartment: 'PIURA',
          userDepartment: 'APURIMAC',
          now: day,
        ),
        isFalse,
      );

      // En horario nocturno pausa casos regulares pero permite AMBER crítico
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'new_missing_person',
          caseDepartment: 'APURIMAC',
          userDepartment: 'APURIMAC',
          now: night,
        ),
        isFalse,
      );
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'amber_alert',
          caseDepartment: 'AREQUIPA',
          userDepartment: 'APURIMAC',
          isAmber: true,
          now: night,
        ),
        isTrue,
      );

      // Aviso de persona encontrada deshabilitado -> filtrado
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'case_found',
          caseDepartment: 'APURIMAC',
          userDepartment: 'APURIMAC',
          now: day,
        ),
        isFalse,
      );

      // Gestores / policías reciben pistas en cualquier hora
      expect(
        prefs.shouldPresentForegroundAlert(
          type: 'comment',
          caseDepartment: 'APURIMAC',
          userDepartment: 'APURIMAC',
          isPolice: true,
          now: night,
        ),
        isTrue,
      );
    });

    test('NotificationHistoryService deduplicates repeated comment notifications', () async {
      final history = NotificationHistoryService();
      await history.initialize();

      final firstAdded = await history.addNotification(
        desaparecidoId: 'case_1',
        desaparecidoNombre: 'Lucía Quispe',
        title: '💬 Nueva pista',
        body: 'Vista cerca al terminal',
        departamento: 'CUSCO',
        commentId: 'cmt_999',
      );
      final duplicateAdded = await history.addNotification(
        desaparecidoId: 'case_1',
        desaparecidoNombre: 'Lucía Quispe',
        title: '💬 Nueva pista',
        body: 'Vista cerca al terminal',
        departamento: 'CUSCO',
        commentId: 'cmt_999',
      );

      expect(firstAdded, isTrue);
      expect(duplicateAdded, isFalse);
      expect(history.history.length, equals(1));
      expect(
        history.hasRecentNotification(
          desaparecidoId: 'case_1',
          commentId: 'cmt_999',
        ),
        isTrue,
      );
    });
  });

  group('NotificationPreferencesSheet Widget Interaction', () {
    testWidgets('updates scope and quiet hours interactively', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LanguageService(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: NotificationPreferencesSheet(
                departmentOverride: 'CUSCO',
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Alertas y Notificaciones'), findsOneWidget);
      expect(find.text('Solo mi departamento (CUSCO)'), findsOneWidget);
      expect(find.text('Solo Alertas AMBER críticas'), findsOneWidget);

      await tester.tap(find.text('Solo Alertas AMBER críticas'));
      await tester.pumpAndSettle();
      expect(
        NotificationPreferencesService.instance.scope,
        equals(AlertScope.amberOnly),
      );

      await tester.scrollUntilVisible(
        find.text('Horario de descanso (22:00 – 07:00)'),
        200,
      );
      await tester.tap(find.text('Horario de descanso (22:00 – 07:00)'));
      await tester.pumpAndSettle();
      expect(NotificationPreferencesService.instance.quietHoursEnabled, isTrue);
    });
  });

  group('Peruvian Aliases, Direct OTA Topics & Foreground Update Rules', () {
    test('normalizes regional Peruvian aliases to canonical department keys', () {
      expect(
        NotificationPreferencesService.normalizeTopicDepartment('Cuzco'),
        equals('CUSCO'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment(
          'Lima Metropolitana',
        ),
        equals('LIMA'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment(
          'Lima Provincias',
        ),
        equals('LIMA'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment('REGPOL LIMA'),
        equals('LIMA'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment(
          'Provincia Constitucional del Callao',
        ),
        equals('CALLAO'),
      );
      expect(
        NotificationPreferencesService.normalizeTopicDepartment(
          'Prov. Const. del Callao',
        ),
        equals('CALLAO'),
      );
    });

    test('manages updates_direct_ota topic based on channel and preferences', () {
      final prefs = NotificationPreferencesService.instance;

      prefs.debugSetState(
        notificationsEnabled: true,
        scope: AlertScope.myDepartment,
        amberCriticalEnabled: true,
        foundUpdatesEnabled: true,
        appUpdatesEnabled: true,
      );
      expect(
        prefs.computeDesiredTopics(
          department: 'Lima Metropolitana',
          includeDirectOtaUpdateTopic: true,
        ),
        equals({
          'alerts_amber',
          'alerts_found',
          'alerts_dept_LIMA',
          'updates_direct_ota',
        }),
      );

      prefs.debugSetState(appUpdatesEnabled: false);
      expect(
        prefs.computeDesiredTopics(
          department: 'Lima Metropolitana',
          includeDirectOtaUpdateTopic: true,
        ),
        equals({'alerts_amber', 'alerts_found', 'alerts_dept_LIMA'}),
      );

      prefs.debugSetState(appUpdatesEnabled: true, scope: AlertScope.amberOnly);
      expect(
        prefs.computeDesiredTopics(
          department: 'Lima',
          includeDirectOtaUpdateTopic: true,
        ),
        equals({'alerts_amber', 'alerts_found'}),
      );
    });

    test('filters foreground app_update notifications cleanly', () {
      final prefs = NotificationPreferencesService.instance;
      final daytime = DateTime(2026, 6, 1, 14, 0);
      final night = DateTime(2026, 6, 1, 23, 30);

      prefs.debugSetState(
        notificationsEnabled: true,
        scope: AlertScope.myDepartment,
        appUpdatesEnabled: true,
        quietHoursEnabled: true,
      );
      expect(
        prefs.shouldPresentForegroundAlert(type: 'app_update', now: daytime),
        isTrue,
      );
      expect(
        prefs.shouldPresentForegroundAlert(type: 'app_update', now: night),
        isFalse,
      );

      prefs.debugSetState(appUpdatesEnabled: false, quietHoursEnabled: false);
      expect(
        prefs.shouldPresentForegroundAlert(type: 'app_update', now: daytime),
        isFalse,
      );

      prefs.debugSetState(appUpdatesEnabled: true, scope: AlertScope.amberOnly);
      expect(
        prefs.shouldPresentForegroundAlert(type: 'app_update', now: daytime),
        isFalse,
      );
    });
  });

  group('FCM Payload Parsing, Role Routing & OTA Snooze', () {
    test('parses JSON and plain-text notification payloads reliably', () {
      final parsedCase = FCMNotificationService.parseLocalPayload(
        '{"caseId":"case_123","type":"new_missing_person","departamento":"CUSCO"}',
        actionId: 'share_info',
      );
      expect(parsedCase.caseId, equals('case_123'));
      expect(parsedCase.type, equals('new_missing_person'));
      expect(parsedCase.department, equals('CUSCO'));
      expect(parsedCase.actionId, equals('share_info'));

      final parsedUpdate = FCMNotificationService.parseLocalPayload(
        '{"type":"app_update","buildNumber":20}',
      );
      expect(parsedUpdate.type, equals('app_update'));
      expect(parsedUpdate.buildNumber, equals(20));
      expect(parsedUpdate.caseId, isEmpty);

      final parsedLegacy = FCMNotificationService.parseLocalPayload('case_999');
      expect(parsedLegacy.caseId, equals('case_999'));

      final parsedEmpty = FCMNotificationService.parseLocalPayload(null);
      expect(parsedEmpty.caseId, isEmpty);
    });

    test('routes police taps to comments only when type is comment', () {
      expect(
        FCMNotificationService.shouldRouteToPoliceComments(
          userRole: 'police',
          notificationType: 'comment',
        ),
        isTrue,
      );
      expect(
        FCMNotificationService.shouldRouteToPoliceComments(
          userRole: 'police',
          notificationType: 'new_missing_person',
        ),
        isFalse,
      );
      expect(
        FCMNotificationService.shouldRouteToPoliceComments(
          userRole: 'police',
          notificationType: 'amber_alert',
        ),
        isFalse,
      );
      expect(
        FCMNotificationService.shouldRouteToPoliceComments(
          userRole: 'police',
          notificationType: null,
        ),
        isFalse,
      );
      expect(
        FCMNotificationService.shouldRouteToPoliceComments(
          userRole: 'citizen',
          notificationType: 'comment',
        ),
        isFalse,
      );
    });

    test('enforces 24h snooze window per build and OTA notification gating', () {
      final now = DateTime(2026, 12, 2, 12, 0);
      final futureMs = now.add(const Duration(hours: 6)).millisecondsSinceEpoch;
      final pastMs = now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch;

      expect(
        AppUpdateService.isSnoozedForBuild(
          20,
          snoozedBuild: 20,
          snoozedUntilMs: futureMs,
          now: now,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isSnoozedForBuild(
          21,
          snoozedBuild: 20,
          snoozedUntilMs: futureMs,
          now: now,
        ),
        isFalse,
      );
      expect(
        AppUpdateService.isSnoozedForBuild(
          20,
          snoozedBuild: 20,
          snoozedUntilMs: pastMs,
          now: now,
        ),
        isFalse,
      );
      expect(
        AppUpdateService.isSnoozedForBuild(
          20,
          snoozedBuild: null,
          snoozedUntilMs: null,
          now: now,
        ),
        isFalse,
      );

      expect(
        AppUpdateService.shouldNotifyForRemoteUpdate(
          currentBuild: 19,
          remoteBuild: 20,
          supportsOta: true,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.shouldNotifyForRemoteUpdate(
          currentBuild: 20,
          remoteBuild: 20,
          supportsOta: true,
        ),
        isFalse,
      );
      expect(
        AppUpdateService.shouldNotifyForRemoteUpdate(
          currentBuild: 19,
          remoteBuild: 20,
          supportsOta: false,
        ),
        isFalse,
      );
    });
  });
}
