// ============================================================================
// 🇵🇪 ALERTA DESAPARECIDOS PNP - PUNTO DE ENTRADA PRINCIPAL (MAIN)
// ============================================================================
// Arquitectura del Sistema:
// - Framework: Flutter 3.x con Dart Sound Null Safety
// - Patrón de diseño: Clean Architecture (Domain, Data, Presentation) + BLoC/Provider
// - Backend: Google Firebase (Auth, Firestore, Cloud Storage, Cloud Messaging, Crashlytics)
// - Inteligencia Artificial: Google Gemini API (Moderación heurística y extracción forense)
//
// Flujo de Inicialización en main():
// 1. WidgetsFlutterBinding.ensureInitialized(): Vinculación con el motor nativo (Android/iOS/Web).
// 2. Inyección de dependencias (di.init()): Contenedor de servicios y repositorios (GetIt).
// 3. Firebase.initializeApp(): Conexión a la nube con configuración multiplataforma.
// 4. Telemetría y Crashlytics: Captura de errores no controlados sin congelar la interfaz.
// 5. ErrorBoundary Visual: Pantalla de contingencia bilingüe (Español/Quechua) con Línea 114 PNP.
// 6. Firebase Cloud Messaging (FCM): Recepción y ruteo de alertas tempranas e inmediatas.
// 7. runApp(const MyApp()): Despliegue del árbol de widgets principal.
// ============================================================================

import 'dart:async';
import 'package:alerta_desaparecidos/presentation/citizen/screens/citizen_home_screen.dart';
import 'package:alerta_desaparecidos/presentation/citizen/screens/missing_person_details_screen.dart';
import 'package:alerta_desaparecidos/presentation/citizen/screens/view_missing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'firebase_options.dart';
import 'injection.dart' as di;
import 'my_app.dart';
import 'services/app_update_service.dart';
import 'services/session_service.dart';
import 'services/agenda_policial_service.dart';
import 'services/cem_service.dart';
import 'services/police_notification_service.dart';
import 'services/fcm_notification_service.dart';
import 'helpers/web_notification_helper.dart';
import 'presentation/police/screens/police_comments_management_screen.dart';
import 'domain/entities/desaparecido.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'core/services/error_telemetry_service.dart';
import 'core/services/analytics_telemetry_service.dart';

import 'core/utils/app_logger.dart';
import 'core/utils/deep_link_helper.dart';
import 'core/config/app_distribution.dart';
import 'core/performance/adaptive_performance_service.dart';
import 'common/styles/styles.dart';
/// Llave global de navegación para redirigir directamente al presionar notificaciones push
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Controladores globales de mensajería y notificaciones push en tiempo real
PoliceNotificationService? _currentNotificationService;
FCMNotificationService? _fcmService;
StreamSubscription<User?>? _mainAuthSubscription;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Inicializar inyección de dependencias
    di.init();
    AppLogger.debug('Main', '✅ Inyección de dependencias inicializada');

    // Inicializar Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    AppLogger.debug('Main', '✅ Firebase inicializado');

    // Inicializar servicio de telemetría de errores en segundo plano (no bloquea UI)
    try {
      final telemetry = ErrorTelemetryService();
      unawaited(telemetry.init());

      // Interceptar errores del framework Flutter (UI y widgets)
      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        telemetry.recordError(
          exception: details.exception,
          stackTrace: details.stack,
          reason: details.context?.toString() ?? 'Flutter Framework Error',
          isFatal: false,
        );
      };

      // Interceptar errores de la plataforma y tareas asíncronas no controladas
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        telemetry.recordError(
          exception: error,
          stackTrace: stack,
          reason: 'Platform Uncaught Asynchronous Error',
          isFatal: true,
        );
        return true; // Marcado como manejado para evitar caída abrupta
      };
      AppLogger.debug('Main', '✅ Telemetría de errores global activada');
    } catch (telemetryErr) {
      AppLogger.warn('Main', '⚠️ Aviso al inicializar telemetría de errores: $telemetryErr');
    }

    // Error Boundary visual amigable y bilingüe (Español / Quechua) con Línea 114 PNP
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Material(
        color: AppColors.obsidianNavy,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.shield_outlined, color: AppColors.goldLight, size: 56),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'Se produjo una interrupción temporal en esta vista',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Allinllachu: conexión inestable o dato en actualización. Si tienes una emergencia inmediata, comunícate gratis a la Línea 114 PNP (24/7).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    };

    // Detectar canal de distribución y perfil de rendimiento ANTES de fijar límites de caché Firestore
    try {
      await Future.wait([
        AppDistribution.initialize(),
        AdaptivePerformanceService.instance.initialize(),
      ]).timeout(const Duration(milliseconds: 180), onTimeout: () => <void>[]);
    } catch (_) {}

    // Configurar persistencia offline y caché acotada según RAM/gama del equipo
    try {
      final int firestoreCacheMb = switch (AdaptivePerformanceService.instance.effectiveTier) {
        PerformanceTier.low => 25,
        PerformanceTier.medium => 60,
        PerformanceTier.high => 120,
      };
      FirebaseFirestore.instance.settings = Settings(
        persistenceEnabled: true,
        cacheSizeBytes: firestoreCacheMb * 1024 * 1024,
      );
      AppLogger.debug('Main', '✅ Firestore caché configurada: ${firestoreCacheMb}MB (${AdaptivePerformanceService.instance.effectiveTier.name})');
    } catch (e) {
      AppLogger.warn('Main', '⚠️ [Firestore Cache] Aviso al configurar caché: $e');
    }

    // Renderizar la aplicación inmediatamente para que la UI aparezca al instante sin esperas
    runApp(const MyApp());

    // Configurar persistencia de Auth y servicios secundarios de fondo (paralelo, sin demoras)
    unawaited(SessionService.initializeFirebaseAuth());
    _initializeBackgroundServices();
  } catch (e, stack) {
    AppLogger.error('Main', '❌ Error durante la inicialización: $e');
    try {
      ErrorTelemetryService().recordError(
        exception: e,
        stackTrace: stack,
        reason: 'Error crítico en main()',
        isFatal: true,
      );
    } catch (_) {}
    runApp(MyApp());
  }
}

// Inicialización asíncrona de servicios en segundo plano sin congelar la interfaz
void _initializeBackgroundServices() {
  // Inicializar analítica y telemetría de instalaciones de forma silenciosa
  try {
    AnalyticsTelemetryService().init();
  } catch (e) {
    AppLogger.error('Main', '⚠️ [Analytics] Error al arrancar telemetría de uso: $e');
  }

  // Configurar Firebase App Check (no bloqueante, sin llaves ficticias en Web)
  try {
    const String webRecaptchaEnterpriseKey =
        String.fromEnvironment('RECAPTCHA_ENTERPRISE_SITE_KEY');
    const String webRecaptchaV3Key =
        String.fromEnvironment('RECAPTCHA_V3_SITE_KEY');
    final bool hasWebAppCheckKey =
        webRecaptchaEnterpriseKey.isNotEmpty || webRecaptchaV3Key.isNotEmpty;
    if (kIsWeb && !hasWebAppCheckKey) {
      debugPrint(
          'ℹ️ [AppCheck Web] RECAPTCHA_ENTERPRISE_SITE_KEY / RECAPTCHA_V3_SITE_KEY no definida; activación web omitida en este entorno.');
    } else {
      FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
        appleProvider:
            kDebugMode ? AppleProvider.debug : AppleProvider.appAttest,
        webProvider: webRecaptchaEnterpriseKey.isNotEmpty
            ? ReCaptchaEnterpriseProvider(webRecaptchaEnterpriseKey)
            : (webRecaptchaV3Key.isNotEmpty
                ? ReCaptchaV3Provider(webRecaptchaV3Key)
                : null),
      ).then((_) {
        debugPrint('✅ Firebase App Check configurado en segundo plano');
      }).catchError((e) {
        debugPrint('⚠️ [AppCheck] App Check en segundo plano (modo tolerante): $e');
      });
    }
  } catch (e) {
    debugPrint('⚠️ [AppCheck] Error activando App Check: $e');
  }

  // Configurar manejador de mensajes en segundo plano (solo en plataformas nativas)
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  // Inicializar FCM con permiso diferido (se solicita de forma contextual dentro de la app)
  _fcmService = FCMNotificationService();
  WebNotificationHelper.registerNotificationClickListener(
    _navigateToMissingPersonDetails,
  );
  _fcmService!.initialize(
    onPoliceNotificationTapped: _navigateToCommentsManagement,
    onCitizenNotificationTapped: _navigateToMissingPersonDetails,
    onCitizenCaseTapped: (caseId, {bool openShareSheet = false}) =>
        _navigateToMissingPersonDetails(caseId, openShareSheet: openShareSheet),
    onAppUpdateTapped: _navigateToAppUpdatePrompt,
    onDepartmentBatchTapped: _navigateToDepartmentCases,
    requestPermissionIfNeeded: false,
  ).then((_) {
    AppLogger.debug('Main', '✅ FCM inicializado en segundo plano');
  }).catchError((e) {
    AppLogger.error('Main', '⚠️ Error al inicializar FCM en segundo plano: $e');
  });

  // Configurar listener único de cambios de autenticación con protección de concurrencia
  _mainAuthSubscription?.cancel();
  _mainAuthSubscription = FirebaseAuth.instance.authStateChanges().listen((User? user) async {
    AppLogger.debug('Main', '🔄 [AUTH] Estado de autenticación cambió: ${user?.uid ?? 'null'}');

    if (user != null) {
      // En Web damos un margen de 2.5s para que la pantalla de login termine
      // de verificar el perfil y navegar antes de abrir streams de notificaciones
      if (kIsWeb) {
        Future.delayed(const Duration(milliseconds: 2500), () async {
          if (FirebaseAuth.instance.currentUser != null) {
            await _checkAndConfigureNotifications();
          }
        });
      } else {
        await _checkAndConfigureNotifications();
      }
    } else {
      AppLogger.debug('Main', '🛑 [AUTH] Usuario no autenticado, deteniendo notificaciones');
      await _safeDisposeNotificationService();
    }
  });

  // Inicializar servicio de agenda policial
  AgendaPolicialService.inicializarSincronizacion()
      .then((_) {
        AppLogger.debug('Main', '✅ Servicio de agenda policial inicializado');
      })
      .catchError((e) {
        AppLogger.error('Main', '⚠️ Error al inicializar agenda policial: $e');
      });

  // Inicializar servicio del directorio CEM nacional (MIMP)
  CemService.inicializar()
      .then((_) {
        AppLogger.debug('Main', '✅ Directorio CEM nacional inicializado (240 sedes)');
      })
      .catchError((e) {
        AppLogger.error('Main', '⚠️ Error al inicializar directorio CEM: $e');
      });
}

// Función segura para disponer servicios
Future<void> _safeDisposeNotificationService({
  bool preserveRemoteToken = true,
}) async {
  try {
    if (_currentNotificationService != null) {
      _currentNotificationService!.dispose();
      _currentNotificationService = null;
    }

    // Nunca provocar login anónimo al cerrar sesión; solo limpiar estado local en memoria.
    if (_fcmService != null) {
      await _fcmService!.clearOnLogout(
        unsubscribeAllTopics: !preserveRemoteToken,
      );
    }
  } catch (e) {
    AppLogger.error('Main', '⚠️ [AUTH] Error al disponer servicios: $e');
    _currentNotificationService = null;
  }
}

// Verificar tipo de usuario y configurar notificaciones
Future<void> _checkAndConfigureNotifications() async {
  try {
    AppLogger.debug('Main', '🔍 [NOTIFICATIONS] Verificando tipo de usuario...');

    await _safeDisposeNotificationService();

    final session = await SessionService.getUserSession();
    if (session == null) {
      AppLogger.error('Main', '❌ [NOTIFICATIONS] No hay sesión activa');
      return;
    }

    final userRole = session['userRole'];
    final userId = session['userId'];
    final userName = session['name'] ?? 'Usuario';

    AppLogger.debug('Main', '👤 [NOTIFICATIONS] Usuario: $userName');
    AppLogger.debug('Main', '🏷️ [NOTIFICATIONS] Rol: $userRole');

    // Actualizar FCM con el nuevo rol
    if (_fcmService != null) {
      await _fcmService!.updateUserRole(userRole, userId);
    }

    if (userRole == 'police') {
      AppLogger.debug('Main', '👮 [NOTIFICATIONS] Usuario POLICÍA - Inicializando notificaciones locales',);
      await _initializePoliceNotifications();
    } else {
      AppLogger.debug('Main', '👤 [NOTIFICATIONS] Usuario CIUDADANO - Solo FCM activo');
    }
  } catch (e) {
    AppLogger.error('Main', '❌ [NOTIFICATIONS] Error verificando tipo de usuario: $e');
    await _safeDisposeNotificationService();
  }
}

// Inicializar notificaciones locales para policías
Future<void> _initializePoliceNotifications() async {
  try {
    AppLogger.debug('Main', '🚀 [POLICE-NOTIFICATIONS] Inicializando servicio local...');

    _currentNotificationService = PoliceNotificationService();

    await _currentNotificationService!.initialize(
      onNotificationTapped: _navigateToCommentsManagement,
    );

    AppLogger.debug('Main', '✅ [POLICE-NOTIFICATIONS] Servicio local inicializado');
  } catch (e) {
    AppLogger.error('Main', '❌ [POLICE-NOTIFICATIONS] Error: $e');
    _currentNotificationService = null;
  }
}

// Buffer de navegación pendiente cuando una notificación abre la app en frío antes de montar Home
bool _authUiReadyForNotificationNav = false;
String? _pendingNotificationCaseId;
bool _pendingNotificationIsPolice = false;
bool _pendingNotificationShareSheet = false;
bool _pendingAppUpdateTap = false;
bool _pendingDepartmentBatchTap = false;
String? _pendingBatchDepartment;
String? _pendingBatchFallbackCaseId;

String? _lastNavigatedCaseId;
DateTime? _lastNavigatedCaseAt;

void markAuthUiReadyForNotifications() {
  if (_authUiReadyForNotificationNav) return;
  _authUiReadyForNotificationNav = true;
  final pendingId = _pendingNotificationCaseId;
  final pendingPolice = _pendingNotificationIsPolice;
  final pendingShare = _pendingNotificationShareSheet;
  final pendingUpdate = _pendingAppUpdateTap;
  final pendingBatch = _pendingDepartmentBatchTap;
  final batchDept = _pendingBatchDepartment;
  final batchFallback = _pendingBatchFallbackCaseId;

  if (pendingId != null && pendingId.isNotEmpty) {
    _pendingNotificationCaseId = null;
    _pendingNotificationShareSheet = false;
    Future.delayed(const Duration(milliseconds: 220), () {
      if (pendingPolice) {
        _navigateToCommentsManagement(pendingId);
      } else {
        _navigateToMissingPersonDetails(pendingId, openShareSheet: pendingShare);
      }
    });
  } else if (pendingUpdate) {
    _pendingAppUpdateTap = false;
    Future.delayed(const Duration(milliseconds: 250), _navigateToAppUpdatePrompt);
  } else if (pendingBatch) {
    _pendingDepartmentBatchTap = false;
    _pendingBatchDepartment = null;
    _pendingBatchFallbackCaseId = null;
    Future.delayed(
      const Duration(milliseconds: 220),
      () => _navigateToDepartmentCases(batchDept, batchFallback),
    );
  }
}

void _showNavigationFeedback(String message, {bool isError = false}) {
  final ctx = navigatorKey.currentContext;
  if (ctx == null) return;
  final sem = ctx.semantic;
  ScaffoldMessenger.of(ctx).hideCurrentSnackBar();
  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? sem.emergencyCrimson : sem.brandNavy,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
    ),
  );
}

Future<void> _navigateToAppUpdatePrompt() async {
  if (!_authUiReadyForNotificationNav || navigatorKey.currentContext == null) {
    _pendingAppUpdateTap = true;
    return;
  }
  await AppUpdateService.checkAndPromptIfAvailable(
    navigatorKey.currentContext!,
    fromNotification: true,
  );
}

Future<void> _navigateToDepartmentCases(
  String? department,
  String? fallbackCaseId,
) async {
  if (!_authUiReadyForNotificationNav || navigatorKey.currentState == null) {
    _pendingDepartmentBatchTap = true;
    _pendingBatchDepartment = department;
    _pendingBatchFallbackCaseId = fallbackCaseId;
    return;
  }

  navigatorKey.currentState?.push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/casos_departamento'),
      builder: (_) => const CitizenHomeScreen(
        initialIndex: 1,
        initialMissingFilter: MissingQuickFilter.miDepartamento,
      ),
    ),
  );
}

// Función para navegar a gestión de comentarios (POLICÍAS)
Future<void> _navigateToCommentsManagement(String desaparecidoId) async {
  if (!_authUiReadyForNotificationNav || navigatorKey.currentState == null) {
    _pendingNotificationCaseId = desaparecidoId;
    _pendingNotificationIsPolice = true;
    return;
  }
  try {
    AppLogger.debug('Main', '🧭 [NAVIGATION] Navegando POLICÍA a gestión de comentarios para caso: $desaparecidoId',);

    // Obtener datos del desaparecido
    final doc =
        await FirebaseFirestore.instance
            .collection('desaparecidos')
            .doc(desaparecidoId)
            .get();

    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      final desaparecido = Desaparecido.fromMap(data, doc.id);

      AppLogger.debug('Main', '✅ [NAVIGATION] Caso encontrado: ${desaparecido.nombres} ${desaparecido.apellidos}',);

      // Navegar a la pantalla de gestión de comentarios
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          settings: RouteSettings(name: '/police_comments/$desaparecidoId'),
          builder:
              (context) =>
                  PoliceCommentsManagementScreen(desaparecido: desaparecido),
        ),
      );

      AppLogger.debug('Main', '📱 [NAVIGATION] Navegación exitosa a gestión de comentarios');
    } else {
      AppLogger.error('Main', '❌ [NAVIGATION] Caso no encontrado: $desaparecidoId');
      _showNavigationFeedback('No se encontró la ficha solicitada.', isError: true);
    }
  } catch (e) {
    AppLogger.error('Main', '❌ [NAVIGATION] Error al navegar a gestión de comentarios: $e');
  }
}

bool _handledInitialDeepLink = false;

/// Resuelve enlaces profundos Web (/caso/:id, /?caso=, /?id=) o App Links Android al iniciar.
Future<void> checkAndOpenInitialCaseDeepLink() async {
  if (_handledInitialDeepLink) return;
  try {
    final caseId = DeepLinkHelper.extractCaseId(
      baseUri: Uri.base,
      routeName: WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
    if (caseId == null) return;
    _handledInitialDeepLink = true;

    if (navigatorKey.currentState == null) {
      await Future.delayed(const Duration(milliseconds: 500));
    }
    await SessionService.ensureFirebaseAuth(
      timeout: const Duration(seconds: 4),
    );
    await _navigateToMissingPersonDetails(caseId);
  } catch (e) {
    AppLogger.warn('Main', '⚠️ [DEEP-LINK] No se pudo abrir enlace inicial: $e');
  }
}

// Función para navegar directo a la ficha de la persona desaparecida
Future<void> _navigateToMissingPersonDetails(
  String desaparecidoId, {
  bool openShareSheet = false,
}) async {
  final cleanId = desaparecidoId.trim();
  if (cleanId.isEmpty) return;

  if (!_authUiReadyForNotificationNav || navigatorKey.currentState == null) {
    _pendingNotificationCaseId = cleanId;
    _pendingNotificationIsPolice = false;
    _pendingNotificationShareSheet = openShareSheet;
    return;
  }

  final now = DateTime.now();
  if (_lastNavigatedCaseId == cleanId &&
      _lastNavigatedCaseAt != null &&
      now.difference(_lastNavigatedCaseAt!) < const Duration(seconds: 2)) {
    return;
  }
  _lastNavigatedCaseId = cleanId;
  _lastNavigatedCaseAt = now;

  try {
    AppLogger.debug('Main', '🧭 [NAVIGATION] Navegando directo a ficha de persona desaparecida: $cleanId',);

    await SessionService.ensureFirebaseAuth(
      timeout: const Duration(seconds: 4),
    );

    final doc =
        await FirebaseFirestore.instance
            .collection('desaparecidos')
            .doc(cleanId)
            .get();

    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      final desaparecido = Desaparecido.fromMap(data, doc.id);

      AppLogger.debug('Main', '✅ [NAVIGATION] Caso encontrado: ${desaparecido.nombres} ${desaparecido.apellidos}',);

      navigatorKey.currentState?.push(
        MaterialPageRoute(
          settings: RouteSettings(name: '/caso/$cleanId'),
          builder:
              (context) => MissingPersonDetailsScreen(
                desaparecido: desaparecido,
                autoOpenShare: openShareSheet,
              ),
        ),
      );

      AppLogger.debug('Main', '📱 [NAVIGATION] Navegación exitosa a ficha del desaparecido',);
    } else {
      AppLogger.error('Main', '❌ [NAVIGATION] Caso no encontrado: $cleanId');
      _showNavigationFeedback(
        'La ficha solicitada ya no se encuentra disponible.',
        isError: true,
      );
    }
  } catch (e) {
    AppLogger.error('Main', '❌ [NAVIGATION] Error al navegar a detalles de persona desaparecida: $e',);
    _showNavigationFeedback(
      'No se pudo abrir la ficha por conexión inestable. Reintenta en unos segundos.',
      isError: true,
    );
  }
}
