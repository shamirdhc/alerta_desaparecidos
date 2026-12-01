import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/notification_preferences_sheet.dart';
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
}
