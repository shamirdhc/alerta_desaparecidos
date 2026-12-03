import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../common/styles/styles.dart';
import '../core/config/app_distribution.dart';
import '../core/utils/app_logger.dart';
import '../helpers/web_notification_helper.dart';
import '../main.dart' show navigatorKey;
import 'app_update_service.dart';
import 'notification_counter_service.dart';
import 'notification_history_service.dart';
import 'notification_preferences_service.dart';
import 'session_service.dart';

class ParsedNotificationPayload {
  final String caseId;
  final String type;
  final String? department;
  final int? buildNumber;
  final String? actionId;

  const ParsedNotificationPayload({
    required this.caseId,
    required this.type,
    this.department,
    this.buildNumber,
    this.actionId,
  });
}

class FCMNotificationService {
  static final FCMNotificationService _instance =
      FCMNotificationService._internal();
  factory FCMNotificationService() => _instance;
  FCMNotificationService._internal();

  static const String _subscribedTopicsKey = 'fcm_subscribed_topics_v1';
  static const String _webVapidKey =
      String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');
  static const int _maxRecentDedupKeys = 120;

  FirebaseMessaging? get _firebaseMessagingNullable {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  String? _currentToken;
  String? _currentUserRole;
  String? _currentUserId;
  Function(String)? _onPoliceNotificationTapped;
  Function(String)? _onCitizenNotificationTapped;
  void Function(String caseId, {bool openShareSheet})? _onCaseTappedWithAction;
  VoidCallback? _onAppUpdateTapped;
  void Function(String? department, String? fallbackCaseId)?
      _onDepartmentBatchTapped;

  NotificationHistoryService? _historyService;
  NotificationCounterService? _counterService;
  bool _servicesInitialized = false;
  bool _coreInitialized = false;
  bool _handlersAttached = false;
  bool _tokenRefreshAttached = false;

  final List<String> _recentDedupOrder = <String>[];
  final Set<String> _recentDedupKeys = <String>{};

  bool hasRecentlyProcessedKey(String key) => _recentDedupKeys.contains(key);

  void markKeyProcessed(String key) {
    final clean = key.trim();
    if (clean.isEmpty || _recentDedupKeys.contains(clean)) return;
    _recentDedupKeys.add(clean);
    _recentDedupOrder.add(clean);
    if (_recentDedupOrder.length > _maxRecentDedupKeys) {
      final oldest = _recentDedupOrder.removeAt(0);
      _recentDedupKeys.remove(oldest);
    }
  }

  /// Inicializa FCM con permiso diferido por defecto para cumplir las mejores
  /// prácticas de Android 13–16 y Play Store.
  Future<void> initialize({
    Function(String)? onPoliceNotificationTapped,
    Function(String)? onCitizenNotificationTapped,
    void Function(String caseId, {bool openShareSheet})?
        onCitizenCaseTapped,
    VoidCallback? onAppUpdateTapped,
    void Function(String? department, String? fallbackCaseId)?
        onDepartmentBatchTapped,
    bool requestPermissionIfNeeded = false,
  }) async {
    try {
      AppLogger.debug(
        'FcmNotificationService',
        '🚀 [FCM] Inicializando Firebase Cloud Messaging...',
      );

      _onPoliceNotificationTapped = onPoliceNotificationTapped;
      _onCitizenNotificationTapped = onCitizenNotificationTapped;
      _onCaseTappedWithAction = onCitizenCaseTapped;
      _onAppUpdateTapped = onAppUpdateTapped;
      _onDepartmentBatchTapped = onDepartmentBatchTapped;

      await NotificationPreferencesService.instance.ensureLoaded();
      await _initializeNotificationServices();

      if (!_coreInitialized) {
        await _initializeLocalNotifications();
        _setupMessageHandlers();
        _coreInitialized = true;
      }

      if (requestPermissionIfNeeded) {
        await requestPermissionAndActivate();
      } else {
        final status = await getCurrentPermissionStatus();
        final prefs = await SharedPreferences.getInstance();
        final onboardingDone = prefs.getBool('user_onboarding_completed') ?? false;
        if (status == AuthorizationStatus.authorized ||
            status == AuthorizationStatus.provisional ||
            (onboardingDone && !kIsWeb && status != AuthorizationStatus.denied)) {
          await syncCurrentSessionAndPreferences(ensureToken: true);
        }
      }

      AppLogger.debug(
        'FcmNotificationService',
        '✅ [FCM] Firebase Cloud Messaging inicializado',
      );
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al inicializar FCM: $e',
      );
    }
  }

  Future<AuthorizationStatus> getCurrentPermissionStatus() async {
    try {
      final messaging = _firebaseMessagingNullable;
      if (messaging == null) return AuthorizationStatus.notDetermined;
      final settings = await messaging.getNotificationSettings();
      return settings.authorizationStatus;
    } catch (_) {
      return AuthorizationStatus.notDetermined;
    }
  }

  /// Solicita permiso al sistema operativo cuando el usuario elige activarlo
  /// explícitamente y registra token, preferencias y suscripciones por Topic.
  Future<AuthorizationStatus> requestPermissionAndActivate() async {
    try {
      final messaging = _firebaseMessagingNullable;
      if (messaging == null) return AuthorizationStatus.notDetermined;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final androidPlugin = _localNotifications
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>();
          await androidPlugin?.requestNotificationsPermission();
        } catch (_) {}
      }

      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      await NotificationPreferencesService.instance.updatePreferences(
        notificationsEnabled: granted,
        prePromptCompleted: true,
      );

      AppLogger.debug(
        'FcmNotificationService',
        '🔐 [FCM] Permisos de notificación: ${settings.authorizationStatus}',
      );

      if (granted) {
        await syncCurrentSessionAndPreferences(ensureToken: true);
      } else {
        await _syncTopics(
          const <String>{},
        );
      }
      return settings.authorizationStatus;
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error solicitando permisos: $e',
      );
      return AuthorizationStatus.denied;
    }
  }

  Future<void> _initializeNotificationServices() async {
    try {
      final session = await SessionService.getUserSession();
      if (session != null) {
        _currentUserRole = session['userRole']?.toString();
        _currentUserId = session['userId']?.toString();
      }
      _historyService ??= NotificationHistoryService();
      await _historyService!.initialize();
      _counterService ??= NotificationCounterService();
      await _counterService!.initialize();
      _servicesInitialized = true;
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al inicializar servicios de historial: $e',
      );
      _servicesInitialized = false;
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (kIsWeb) return;

    const androidSettings = AndroidInitializationSettings(
      '@drawable/ic_stat_alerta',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        final parsed = parseLocalPayload(
          response.payload,
          actionId: response.actionId,
        );
        _dispatchParsedNotificationTap(parsed);
      },
    );

    // Capturar apertura en frío (Cold Start) desde notificación local Android/iOS
    try {
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails != null &&
          launchDetails.didNotificationLaunchApp &&
          launchDetails.notificationResponse != null) {
        final resp = launchDetails.notificationResponse!;
        final parsed = parseLocalPayload(
          resp.payload,
          actionId: resp.actionId,
        );
        Future.microtask(() => _dispatchParsedNotificationTap(parsed));
      }
    } catch (_) {}

    const amberChannel = AndroidNotificationChannel(
      'amber_critical_alerts',
      '🚨 Alertas AMBER Críticas',
      description:
          'Avisos prioritarios de menores y casos urgentes de alto riesgo',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      ledColor: AppColors.errorColor,
      showBadge: true,
    );

    const missingPersonChannel = AndroidNotificationChannel(
      'missing_person_alerts',
      '🆘 Alertas de Personas Desaparecidas',
      description:
          'Nuevos casos de búsqueda ciudadana según tu departamento o alcance elegido',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      ledColor: AppColors.goldAmber,
      showBadge: true,
    );

    const foundChannel = AndroidNotificationChannel(
      'case_found_updates',
      '💚 Personas Encontradas',
      description:
          'Actualizaciones positivas sobre personas localizadas o casos resueltos',
      importance: Importance.defaultImportance,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    const urgentModerationChannel = AndroidNotificationChannel(
      'police_notifications',
      '📋 Pistas y Moderación Urgente',
      description:
          'Alertas de nuevas pistas ciudadanas y aportes en revisión para gestores',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      ledColor: AppColors.errorColor,
      showBadge: true,
    );

    const generalChannel = AndroidNotificationChannel(
      'police_general',
      '📌 Avisos Generales',
      description: 'Resumen de alertas y comunicaciones generales de la app',
      importance: Importance.defaultImportance,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    const updatesChannel = AndroidNotificationChannel(
      'app_updates_channel',
      '🔄 Actualizaciones de la App',
      description: 'Avisos informativos cuando hay una nueva versión disponible',
      importance: Importance.defaultImportance,
      playSound: false,
      enableVibration: false,
      showBadge: true,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.createNotificationChannel(amberChannel);
    await androidPlugin?.createNotificationChannel(missingPersonChannel);
    await androidPlugin?.createNotificationChannel(foundChannel);
    await androidPlugin?.createNotificationChannel(urgentModerationChannel);
    await androidPlugin?.createNotificationChannel(generalChannel);
    await androidPlugin?.createNotificationChannel(updatesChannel);
  }

  /// Sincroniza el token FCM, las preferencias granulares y los Topics suscritos
  /// para la sesión actual (llamar tras login, onboarding o cambio de perfil/ajustes).
  Future<void> syncCurrentSessionAndPreferences({
    bool ensureToken = true,
  }) async {
    try {
      final prefsService = NotificationPreferencesService.instance;
      await prefsService.ensureLoaded();

      final status = await getCurrentPermissionStatus();
      final isAllowed =
          status == AuthorizationStatus.authorized ||
          status == AuthorizationStatus.provisional;

      if (ensureToken && isAllowed) {
        await _getAndSaveToken();
      } else {
        await _saveTokenToFirestore();
      }

      final session = await SessionService.getUserSession();
      final userDept = session?['departamento']?.toString();
      final desiredTopics = isAllowed
          ? prefsService.computeDesiredTopics(
              department: userDept,
              includeDirectOtaUpdateTopic: AppDistribution.supportsInAppApkOta,
            )
          : const <String>{};
      await _syncTopics(desiredTopics);
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error sincronizando sesión y preferencias: $e',
      );
    }
  }

  Future<void> _getAndSaveToken() async {
    try {
      final messaging = _firebaseMessagingNullable;
      if (messaging == null) return;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        // En iOS conviene esperar brevemente a que APNs registre el dispositivo.
        await messaging.getAPNSToken().catchError((_) => null);
      }

      _currentToken = kIsWeb && _webVapidKey.isNotEmpty
          ? await messaging.getToken(vapidKey: _webVapidKey)
          : await messaging.getToken();

      if (_currentToken != null) {
        AppLogger.debug(
          'FcmNotificationService',
          '📱 [FCM] Token obtenido (${_currentToken!.length} chars)',
        );
      }

      await _saveTokenToFirestore();

      if (!_tokenRefreshAttached) {
        _tokenRefreshAttached = true;
        messaging.onTokenRefresh.listen((newToken) {
          AppLogger.debug('FcmNotificationService', '🔄 [FCM] Token actualizado');
          _currentToken = newToken;
          _saveTokenToFirestore();
        });
      }
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al obtener token: $e',
      );
    }
  }

  Future<void> _saveTokenToFirestore() async {
    try {
      final session = await SessionService.getUserSession();
      if (session == null) return;

      _currentUserRole = session['userRole']?.toString();
      _currentUserId = session['userId']?.toString();

      final prefsService = NotificationPreferencesService.instance;
      await prefsService.ensureLoaded();
      final prefFields = prefsService.toFirestoreFields();
      final department = (session['departamento'] ?? '').toString().trim();

      final updateData = <String, dynamic>{
        ...prefFields,
        if (_currentToken != null) ...{
          'fcmToken': _currentToken,
          if (kIsWeb) 'fcmTokenWeb': _currentToken,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          'lastTokenUpdate': FieldValue.serverTimestamp(),
        },
      };

      if (_currentUserRole == 'police') {
        final policeDocId =
            FirebaseAuth.instance.currentUser?.uid ?? _currentUserId;
        if (policeDocId == null || policeDocId.isEmpty || _currentToken == null) {
          return;
        }
        await FirebaseFirestore.instance
            .collection('policias')
            .doc(policeDocId)
            .set({
              'fcmToken': _currentToken,
              if (kIsWeb) 'fcmTokenWeb': _currentToken,
              'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
              'lastTokenUpdate': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      } else {
        final authUser = FirebaseAuth.instance.currentUser;
        if (authUser == null) return;
        final targetDocId = authUser.uid;
        if (_currentToken == null && !prefsService.notificationsEnabled) {
          // Persistir estado silenciado aunque aún no haya token
        }
        if (department.isNotEmpty) {
          updateData['departamento'] = department.toUpperCase();
        }
        await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(targetDocId)
            .set(
              <String, dynamic>{
                'uid': targetDocId,
                ...updateData,
              },
              SetOptions(merge: true),
            );
      }
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al guardar token/preferencias: $e',
      );
    }
  }

  Future<void> _syncTopics(Set<String> desiredTopics) async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    try {
      final messaging = _firebaseMessagingNullable;
      if (messaging == null) return;
      final prefs = await SharedPreferences.getInstance();
      final previous = (prefs.getStringList(_subscribedTopicsKey) ?? const [])
          .toSet();

      final toUnsubscribe = previous.difference(desiredTopics);
      final toSubscribe = desiredTopics.difference(previous);

      for (final topic in toUnsubscribe) {
        try {
          await messaging.unsubscribeFromTopic(topic);
        } catch (e) {
          AppLogger.warn(
            'FcmNotificationService',
            '⚠️ Error desuscribiendo topic $topic: $e',
          );
        }
      }

      for (final topic in toSubscribe) {
        try {
          await messaging.subscribeToTopic(topic);
        } catch (e) {
          AppLogger.warn(
            'FcmNotificationService',
            '⚠️ Error suscribiendo topic $topic: $e',
          );
        }
      }

      await prefs.setStringList(
        _subscribedTopicsKey,
        desiredTopics.toList()..sort(),
      );
    } catch (e) {
      AppLogger.warn(
        'FcmNotificationService',
        '⚠️ [FCM] Error sincronizando topics: $e',
      );
    }
  }

  void _setupMessageHandlers() {
    if (_handlersAttached) return;
    final messaging = _firebaseMessagingNullable;
    if (messaging == null) return;
    _handlersAttached = true;

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      AppLogger.debug(
        'FcmNotificationService',
        '📨 [FCM] Mensaje en primer plano: ${message.notification?.title ?? message.data['title']}',
      );
      _showLocalNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      AppLogger.debug(
        'FcmNotificationService',
        '👆 [FCM] Notificación tocada desde segundo plano',
      );
      _handleNotificationTap(message);
    });

    messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        AppLogger.debug(
          'FcmNotificationService',
          '🚀 [FCM] App abierta desde estado terminado por notificación',
        );
        _handleNotificationTap(message);
      }
    });
  }

  @visibleForTesting
  static ParsedNotificationPayload parseLocalPayload(
    String? rawPayload, {
    String? actionId,
  }) {
    final clean = (rawPayload ?? '').trim();
    if (clean.isEmpty) {
      return ParsedNotificationPayload(
        caseId: '',
        type: 'generic',
        actionId: actionId,
      );
    }
    if (clean.startsWith('{')) {
      try {
        final decoded = jsonDecode(clean);
        if (decoded is Map<String, dynamic>) {
          final rawType = (decoded['type'] ?? 'generic').toString().trim();
          final rawDept = (decoded['departamento'] ?? decoded['department'] ?? '')
              .toString()
              .trim();
          final rawBuild = int.tryParse(
            (decoded['buildNumber'] ?? decoded['build_number'] ?? '')
                .toString()
                .trim(),
          );
          final rawCaseId = (decoded['caseId'] ??
                  decoded['missingPersonId'] ??
                  decoded['desaparecidoId'] ??
                  '')
              .toString()
              .trim();
          return ParsedNotificationPayload(
            caseId: rawCaseId,
            type: rawType.isEmpty ? 'generic' : rawType,
            department: rawDept.isEmpty ? null : rawDept,
            buildNumber: rawBuild,
            actionId: actionId,
          );
        }
      } catch (_) {}
    }
    return ParsedNotificationPayload(
      caseId: clean,
      type: 'generic',
      actionId: actionId,
    );
  }

  @visibleForTesting
  static bool shouldRouteToPoliceComments({
    required String? userRole,
    required String? notificationType,
  }) {
    if (userRole != 'police') return false;
    final cleanType = (notificationType ?? '').trim().toLowerCase();
    return cleanType == 'comment';
  }

  void _dispatchParsedNotificationTap(ParsedNotificationPayload parsed) {
    _handleNotificationTapFromPayload(
      parsed.caseId,
      actionId: parsed.actionId,
      notificationType: parsed.type,
      department: parsed.department,
    );
  }

  void _handleNotificationTapFromPayload(
    String missingPersonId, {
    String? actionId,
    String? notificationType,
    String? department,
  }) {
    final cleanType = (notificationType ?? '').trim().toLowerCase();
    final cleanId = missingPersonId.trim();

    if (cleanType == 'app_update') {
      AppLogger.debug(
        'FcmNotificationService',
        '🔄 [FCM] Tap en aviso de actualización disponible',
      );
      _onAppUpdateTapped?.call();
      return;
    }

    if (cleanType == 'batch_missing_summary') {
      AppLogger.debug(
        'FcmNotificationService',
        '📣 [FCM] Tap en resumen por departamento (dept=$department, fallback=$cleanId)',
      );
      if (_onDepartmentBatchTapped != null) {
        _onDepartmentBatchTapped!(department, cleanId.isEmpty ? null : cleanId);
        return;
      }
      if (cleanId.isNotEmpty) {
        _onCitizenNotificationTapped?.call(cleanId);
      }
      return;
    }

    if (cleanId.isEmpty) return;

    AppLogger.debug(
      'FcmNotificationService',
      '👆 [FCM] Tap notificación ($cleanId, type=$cleanType, action=$actionId, rol=$_currentUserRole)',
    );

    if (shouldRouteToPoliceComments(
      userRole: _currentUserRole,
      notificationType: cleanType,
    )) {
      _onPoliceNotificationTapped?.call(cleanId);
      return;
    }

    if (actionId == 'share_info' && _onCaseTappedWithAction != null) {
      _onCaseTappedWithAction!(cleanId, openShareSheet: true);
      return;
    }

    if (_onCaseTappedWithAction != null) {
      _onCaseTappedWithAction!(cleanId, openShareSheet: false);
      return;
    }

    _onCitizenNotificationTapped?.call(cleanId);
  }

  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final notificationType = (data['type'] ?? '').toString().trim();
    final missingPersonId =
        (data['missingPersonId'] ?? data['desaparecidoId'] ?? '')
            .toString()
            .trim();
    final department = (data['departamento'] ?? data['department'] ?? '')
        .toString()
        .trim();

    if (notificationType != 'app_update' &&
        notificationType != 'batch_missing_summary' &&
        missingPersonId.isEmpty) {
      AppLogger.warn(
        'FcmNotificationService',
        '⚠️ [FCM] Notificación sin ID de caso navegable (type=$notificationType)',
      );
      return;
    }

    _handleNotificationTapFromPayload(
      missingPersonId,
      notificationType: notificationType.isEmpty ? 'generic' : notificationType,
      department: department.isEmpty ? null : department,
    );
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;
    if (notification == null && data.isEmpty) return;

    final notificationType = (data['type'] ?? 'generic').toString().trim();
    final missingPersonId =
        (data['missingPersonId'] ?? data['desaparecidoId'] ?? '')
            .toString()
            .trim();
    final commentId = (data['commentId'] ?? '').toString().trim();
    final remoteBuild = int.tryParse(
          (data['buildNumber'] ?? data['build_number'] ?? '').toString().trim(),
        ) ??
        0;

    final dedupKey = commentId.isNotEmpty
        ? 'comment_$commentId'
        : (message.messageId ??
              '${notificationType}_${missingPersonId}_${remoteBuild > 0 ? remoteBuild : (notification?.title ?? data['title'] ?? '')}');
    if (hasRecentlyProcessedKey(dedupKey)) {
      AppLogger.debug(
        'FcmNotificationService',
        '⏭️ [FCM] Mensaje duplicado omitido ($dedupKey)',
      );
      return;
    }

    if (notificationType == 'app_update') {
      int currentBuild = 0;
      try {
        final pkg = await PackageInfo.fromPlatform();
        currentBuild = int.tryParse(pkg.buildNumber) ?? 0;
      } catch (_) {}
      if (!AppUpdateService.shouldNotifyForRemoteUpdate(
        currentBuild: currentBuild,
        remoteBuild: remoteBuild,
        supportsOta: AppDistribution.supportsInAppApkOta,
      )) {
        AppLogger.debug(
          'FcmNotificationService',
          '⏭️ [FCM] Aviso app_update omitido (build=$currentBuild vs remoto=$remoteBuild, canal=${AppDistribution.current.name})',
        );
        return;
      }
    }

    final isAmber =
        notificationType == 'amber_alert' ||
        (data['tipo_alerta'] ?? '').toString().toUpperCase() == 'AMBER' ||
        (data['isAmber'] ?? '').toString().toLowerCase() == 'true';

    final session = await SessionService.getUserSession();
    final userDept = session?['departamento']?.toString();
    final caseDept = (data['departamento'] ?? '').toString();

    final prefsService = NotificationPreferencesService.instance;
    await prefsService.ensureLoaded();
    if (!prefsService.shouldPresentForegroundAlert(
      type: notificationType,
      caseDepartment: caseDept,
      userDepartment: userDept,
      isAmber: isAmber,
      isPolice: _currentUserRole == 'police',
    )) {
      AppLogger.debug(
        'FcmNotificationService',
        '🔕 [FCM] Alerta filtrada según preferencias ($notificationType / $caseDept)',
      );
      return;
    }

    markKeyProcessed(dedupKey);

    final title = notification?.title ?? data['title'] ?? '🚨 ALERTA DESAPARECIDOS';
    final body =
        notification?.body ??
        data['body'] ??
        'Nueva información o alerta ciudadana registrada.';
    final nombreCompleto =
        data['nombreCompleto'] ?? data['desaparecidoNombre'] ?? 'Alerta de Búsqueda';

    if (notificationType != 'comment') {
      await _saveNotificationToHistory(
        desaparecidoId: missingPersonId,
        desaparecidoNombre: nombreCompleto.toString(),
        title: title,
        body: body,
        departamento: caseDept,
        commentId: commentId,
        type: notificationType,
      );
    }

    if (kIsWeb) {
      if (_currentUserRole == 'police' && notificationType == 'comment') {
        await _saveNotificationToHistory(
          desaparecidoId: missingPersonId,
          desaparecidoNombre: nombreCompleto.toString(),
          title: title,
          body: body,
          departamento: caseDept,
          commentId: commentId,
          type: 'comment',
        );
      }

      WebNotificationHelper.showDesktopNotification(
        title: title,
        body: body,
        iconUrl: data['photoUrl'] ??
            data['imageUrl'] ??
            notification?.android?.imageUrl ??
            '/icons/Icon-192.png',
        caseId: missingPersonId,
      );

      _showInAppWebBanner(
        title: title,
        body: body,
        missingPersonId: missingPersonId,
        notificationType: notificationType,
        department: caseDept,
      );
      return;
    }

    if (notificationType == 'app_update') {
      await _showAppUpdateNotification(message);
    } else if (notificationType == 'new_missing_person' ||
        notificationType == 'amber_alert') {
      await _showMissingPersonNotification(message, isAmber: isAmber);
    } else if (notificationType == 'comment') {
      await _showCommentNotification(message);
    } else {
      await _showGenericNotification(message);
    }
  }

  void _showInAppWebBanner({
    required String title,
    required String body,
    required String missingPersonId,
    String notificationType = 'generic',
    String? department,
  }) {
    try {
      final context = navigatorKey.currentContext;
      if (context == null) return;
      final canTap = missingPersonId.isNotEmpty ||
          notificationType == 'app_update' ||
          notificationType == 'batch_missing_summary';

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 7),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(AppSpacing.md),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          backgroundColor: AppColors.sidebarTop,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.heroRadius,
            side: const BorderSide(
              color: AppColors.goldSoftBorder,
              width: AppBorders.hairline,
            ),
          ),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.goldLight.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active,
                  color: AppColors.goldLight,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: const TextStyle(
                        color: AppColors.sidebarMutedFg,
                        fontSize: 11,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (canTap) ...[
                const SizedBox(width: AppSpacing.xs),
                ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    _handleNotificationTapFromPayload(
                      missingPersonId,
                      notificationType: notificationType,
                      department: department,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.goldBrass,
                    foregroundColor: AppColors.obsidianNavy,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.badgeRadius,
                    ),
                  ),
                  child: const Text(
                    'VER',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '⚠️ Error mostrando banner web: $e',
      );
    }
  }

  Future<bool> _saveNotificationToHistory({
    required String desaparecidoId,
    required String desaparecidoNombre,
    required String title,
    required String body,
    required String departamento,
    String? commentId,
    String type = 'comment',
  }) async {
    try {
      if (!_servicesInitialized || _historyService == null) {
        await _initializeNotificationServices();
      }
      if (_historyService != null) {
        final added = await _historyService!.addNotification(
          desaparecidoId: desaparecidoId,
          desaparecidoNombre: desaparecidoNombre,
          title: title,
          body: body,
          departamento: departamento,
          commentId:
              (commentId != null && commentId.trim().isNotEmpty)
                  ? commentId.trim()
                  : '',
          type: type,
        );

        final shouldIncrementBadge =
            added &&
            _counterService != null &&
            !_counterService!.isDisposed &&
            ((_currentUserRole == 'police' && type == 'comment') ||
                _currentUserRole != 'police');
        if (shouldIncrementBadge) {
          await _counterService!.incrementUnreadCount();
        }
        return added;
      }
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al guardar notificación en historial: $e',
      );
    }
    return false;
  }

  Future<Uint8List?> _downloadImageBytes(String? rawUrl) async {
    final clean = (rawUrl ?? '').trim();
    if (clean.isEmpty || !clean.startsWith('http')) return null;
    try {
      final response = await http
          .get(Uri.parse(clean))
          .timeout(const Duration(milliseconds: 2400));
      if (response.statusCode == 200 &&
          response.bodyBytes.isNotEmpty &&
          response.bodyBytes.length <= 2 * 1024 * 1024) {
        return response.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _showMissingPersonNotification(
    RemoteMessage message, {
    required bool isAmber,
  }) async {
    final data = message.data;
    final nombreCompleto = data['nombreCompleto'] ?? 'Persona desaparecida';
    final edad = (data['edad'] ?? '').toString().trim();
    final genero = (data['genero'] ?? '').toString().trim();
    final ubicacion = data['ubicacion'] ?? 'Ubicación en consulta';
    final fechaDesaparicion = (data['fechaDesaparicion'] ?? '').toString().trim();
    final descripcion = (data['descripcion'] ?? '').toString().trim();
    final circunstancias = (data['circunstancias'] ?? '').toString().trim();
    final fechaNotificacion = (data['fechaNotificacion'] ?? '').toString().trim();
    final missingPersonId =
        (data['missingPersonId'] ?? data['desaparecidoId'] ?? '')
            .toString()
            .trim();

    final departamento = (data['departamento'] ?? '').toString().trim();
    final deptSuffix = departamento.isNotEmpty ? departamento : 'Perú';
    final title = isAmber
        ? '🚨 ALERTA AMBER · $deptSuffix'
        : '🆘 Desaparecido en $deptSuffix';
    final body =
        '👤 $nombreCompleto${edad.isNotEmpty && edad != 'Edad no especificada' ? ' ($edad años)' : ''}\n📍 $ubicacion\nToca para abrir su ficha completa y difundir.';

    final bigText = '''
$title

👤 NOMBRE: $nombreCompleto
${edad.isNotEmpty && edad != 'Edad no especificada' ? '🎂 EDAD: $edad años\n' : ''}${genero.isNotEmpty ? '⚧ GÉNERO: $genero\n' : ''}📍 UBICACIÓN: $ubicacion
${fechaDesaparicion.isNotEmpty ? '📅 FECHA: $fechaDesaparicion\n' : ''}${descripcion.isNotEmpty ? '\n📝 DETALLES: $descripcion\n' : ''}${circunstancias.isNotEmpty ? '⚠️ CIRCUNSTANCIAS: $circunstancias\n' : ''}
🚨 Si tienes información verificable, aporta una pista en la app o llama gratis:
📞 Línea Desaparecidos: 114 | Central Policial: 105
${fechaNotificacion.isNotEmpty ? '\n🕐 $fechaNotificacion' : ''}
'''
        .trim();

    final photoBytes = await _downloadImageBytes(
      data['photoUrl'] ?? data['imageUrl'] ?? message.notification?.android?.imageUrl,
    );

    final channelId = isAmber ? 'amber_critical_alerts' : 'missing_person_alerts';
    final channelName = isAmber
        ? '🚨 Alertas AMBER Críticas'
        : '🆘 Alertas de Personas Desaparecidas';

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription:
          'Alertas de búsqueda ciudadana de personas desaparecidas',
      importance: isAmber ? Importance.max : Importance.high,
      priority: isAmber ? Priority.max : Priority.high,
      icon: '@drawable/ic_stat_alerta',
      largeIcon: photoBytes != null
          ? ByteArrayAndroidBitmap(photoBytes)
          : const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
      color: isAmber ? AppColors.errorColor : AppColors.goldAmber,
      autoCancel: true,
      showWhen: true,
      when: DateTime.now().millisecondsSinceEpoch,
      enableVibration: true,
      vibrationPattern: Int64List.fromList(
        isAmber ? [0, 450, 200, 450, 200, 450] : [0, 350, 200, 350],
      ),
      ticker: '$title: $nombreCompleto',
      styleInformation: BigTextStyleInformation(
        bigText,
        htmlFormatBigText: false,
        contentTitle: title,
        htmlFormatContentTitle: false,
        summaryText: '📍 $ubicacion',
        htmlFormatSummaryText: false,
      ),
      category: AndroidNotificationCategory.recommendation,
      visibility: NotificationVisibility.public,
      actions: const [
        AndroidNotificationAction(
          'view_details',
          '👁️ Ver Ficha',
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          'share_info',
          '📢 Difundir',
          showsUserInterface: true,
        ),
      ],
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      subtitle: 'Alerta de Búsqueda Ciudadana',
      threadIdentifier: 'missing_person_alerts',
      categoryIdentifier: 'MISSING_PERSON_CATEGORY',
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    await _localNotifications.show(
      missingPersonId.isNotEmpty
          ? missingPersonId.hashCode
          : message.hashCode,
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode({
        'caseId': missingPersonId,
        'type': isAmber ? 'amber_alert' : 'new_missing_person',
      }),
    );
  }

  Future<void> _showCommentNotification(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;

    final nombreCompleto = data['nombreCompleto'] ?? 'Caso Activo';
    final maskedPhone = data['maskedPhone'] ?? data['phoneNumber'] ?? 'Ciudadano';
    final comentarioCompleto =
        data['comentarioCompleto'] ?? notification?.body ?? 'Nueva pista registrada';
    final ubicacion = data['ubicacion'] ?? 'Ubicación no especificada';
    final departamento = data['departamento'] ?? '';
    final missingPersonId =
        (data['missingPersonId'] ?? data['desaparecidoId'] ?? '')
            .toString()
            .trim();
    final commentId = (data['commentId'] ?? '').toString().trim();

    final title = '💬 NUEVA PISTA / COMENTARIO';
    final preview = comentarioCompleto.length > 70
        ? '${comentarioCompleto.substring(0, 70)}...'
        : comentarioCompleto;
    final body = '👤 $nombreCompleto\n📱 $maskedPhone\n💬 $preview';

    await _saveNotificationToHistory(
      desaparecidoId: missingPersonId,
      desaparecidoNombre: nombreCompleto,
      title: title,
      body: body,
      departamento: departamento,
      commentId: commentId,
    );

    final bigText = '''
📋 CASO: $nombreCompleto
📱 REMITENTE: $maskedPhone
📍 UBICACIÓN: $ubicacion
💬 APORTE: $comentarioCompleto
'''
        .trim();

    final androidDetails = AndroidNotificationDetails(
      'police_notifications',
      '📋 Pistas y Moderación Urgente',
      channelDescription: 'Avisos de nuevas pistas ciudadanas para revisión',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/ic_stat_alerta',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
      color: AppColors.errorColor,
      autoCancel: true,
      showWhen: true,
      when: DateTime.now().millisecondsSinceEpoch,
      styleInformation: BigTextStyleInformation(
        bigText,
        htmlFormatBigText: false,
        contentTitle: title,
        htmlFormatContentTitle: false,
        summaryText: '🏢 $departamento',
        htmlFormatSummaryText: false,
      ),
      category: AndroidNotificationCategory.social,
      visibility: NotificationVisibility.public,
      actions: const [
        AndroidNotificationAction(
          'view_case',
          '👁️ Revisar Pista',
          showsUserInterface: true,
        ),
      ],
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      subtitle: 'Nueva Pista Ciudadana',
      threadIdentifier: 'police_notifications',
      categoryIdentifier: 'COMMENT_CATEGORY',
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    await _localNotifications.show(
      commentId.isNotEmpty ? commentId.hashCode : message.hashCode,
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode({
        'caseId': missingPersonId,
        'type': 'comment',
      }),
    );

    await _showSummaryNotificationIfNeeded();
  }

  Future<void> _showAppUpdateNotification(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;
    final version = (data['version'] ?? '').toString().trim();
    final buildNumber =
        int.tryParse((data['buildNumber'] ?? '').toString().trim()) ?? 0;
    final title = notification?.title ??
        (version.isNotEmpty
            ? '🔄 Nueva actualización disponible (v$version)'
            : '🔄 Nueva actualización disponible');
    final body = notification?.body ??
        data['body'] ??
        'Hay mejoras listas para instalar sin perder tus datos.';

    final androidDetails = AndroidNotificationDetails(
      'app_updates_channel',
      '🔄 Actualizaciones de la App',
      channelDescription:
          'Avisos informativos cuando hay una nueva versión disponible',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@drawable/ic_stat_alerta',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
      color: AppColors.goldAmber,
      playSound: false,
      enableVibration: false,
      autoCancel: true,
      styleInformation: BigTextStyleInformation(body),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: false,
    );

    await _localNotifications.show(
      'app_update'.hashCode,
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode({
        'type': 'app_update',
        'version': version,
        'buildNumber': buildNumber,
      }),
    );
  }

  Future<void> _showGenericNotification(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;
    final title = notification?.title ?? data['title'] ?? 'Alerta Desaparecidos Perú';
    final body = notification?.body ?? data['body'] ?? '';
    final missingPersonId =
        (data['missingPersonId'] ?? data['desaparecidoId'] ?? '')
            .toString()
            .trim();
    final departamento = (data['departamento'] ?? '').toString().trim();
    final msgType = (data['type'] ?? 'generic').toString().trim();
    final isFound = msgType == 'case_found';

    final androidDetails = AndroidNotificationDetails(
      isFound ? 'case_found_updates' : 'police_general',
      isFound ? '💚 Personas Encontradas' : '📌 Avisos Generales',
      channelDescription: isFound
          ? 'Actualizaciones positivas de personas localizadas'
          : 'Avisos generales de la aplicación',
      importance: isFound ? Importance.defaultImportance : Importance.high,
      priority: isFound ? Priority.defaultPriority : Priority.high,
      icon: '@drawable/ic_stat_alerta',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
      color: isFound ? AppColors.successColor : AppColors.goldAmber,
      styleInformation: BigTextStyleInformation(body),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final notificationId = missingPersonId.isNotEmpty
        ? missingPersonId.hashCode
        : (departamento.isNotEmpty
              ? '${msgType}_$departamento'.hashCode
              : message.hashCode);

    await _localNotifications.show(
      notificationId,
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode({
        'caseId': missingPersonId,
        'type': msgType,
        if (departamento.isNotEmpty) 'departamento': departamento,
      }),
    );
  }

  Future<void> _showSummaryNotificationIfNeeded() async {
    try {
      final activeNotifications =
          await _localNotifications.getActiveNotifications();
      final modNotifications = activeNotifications
          .where((n) => n.channelId == 'police_notifications')
          .toList();

      if (modNotifications.length >= 3) {
        final summaryDetails = AndroidNotificationDetails(
          'police_general',
          '📌 Avisos Generales',
          channelDescription: 'Resumen de pistas activas',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: '@drawable/ic_stat_alerta',
          color: AppColors.sidebarTop,
          styleInformation: InboxStyleInformation(
            const [],
            contentTitle: '📊 RESUMEN DE PISTAS PENDIENTES',
            summaryText:
                'Tienes ${modNotifications.length} pistas nuevas por revisar',
          ),
          groupKey: 'police_notifications_group',
          setAsGroupSummary: true,
        );

        await _localNotifications.show(
          999999,
          '📊 PISTAS ACTIVAS',
          'Tienes ${modNotifications.length} pistas pendientes de revisión',
          NotificationDetails(android: summaryDetails),
        );
      }
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '⚠️ [FCM] Error al mostrar resumen: $e',
      );
    }
  }

  Future<void> updateUserRole(String newRole, String userId) async {
    _currentUserRole = newRole;
    _currentUserId = userId;

    if (!_servicesInitialized) {
      await _initializeNotificationServices();
    }

    if (newRole == 'police' || newRole == 'citizen') {
      await syncCurrentSessionAndPreferences(ensureToken: true);
    } else {
      await _removeTokenFromFirestore();
    }
  }

  Future<void> _removeTokenFromFirestore() async {
    try {
      if (_currentUserId != null && _currentUserId!.isNotEmpty) {
        final collection =
            _currentUserRole == 'police' ? 'policias' : 'ciudadanos';
        await FirebaseFirestore.instance
            .collection(collection)
            .doc(_currentUserId)
            .update({'fcmToken': FieldValue.delete()});
      }
    } catch (e) {
      AppLogger.error(
        'FcmNotificationService',
        '❌ [FCM] Error al remover token: $e',
      );
    }
  }

  /// Limpia estado en memoria al cerrar sesión sin provocar login anónimo espurio.
  Future<void> clearOnLogout({bool unsubscribeAllTopics = false}) async {
    if (unsubscribeAllTopics) {
      await _syncTopics(const <String>{});
    }
    _currentUserRole = null;
    _currentUserId = null;
    _historyService = null;
    _counterService = null;
    _servicesInitialized = false;
  }

  void dispose() {
    _currentToken = null;
    _currentUserRole = null;
    _currentUserId = null;
    _onPoliceNotificationTapped = null;
    _onCitizenNotificationTapped = null;
    _onCaseTappedWithAction = null;
    _onAppUpdateTapped = null;
    _onDepartmentBatchTapped = null;
    _historyService = null;
    _counterService = null;
    _servicesInitialized = false;
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  AppLogger.debug(
    'FcmNotificationService',
    '📨 [FCM] Mensaje en segundo plano: ${message.notification?.title ?? message.messageId}',
  );
}
