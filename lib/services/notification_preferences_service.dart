import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Alcance de notificaciones push que desea recibir el usuario.
enum AlertScope {
  myDepartment('my_department'),
  allPeru('all_peru'),
  amberOnly('amber_only'),
  muted('muted');

  const AlertScope(this.storageValue);
  final String storageValue;

  static AlertScope fromStorage(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    for (final value in AlertScope.values) {
      if (value.storageValue == clean) return value;
    }
    return AlertScope.myDepartment;
  }

  String displayLabel({required bool isQuechua, String? department}) {
    final cleanDept = (department ?? '').trim();
    final hasDept =
        cleanDept.isNotEmpty &&
        cleanDept.toUpperCase() != 'TODOS' &&
        cleanDept.toUpperCase() != 'TODAS';
    if (isQuechua) {
      switch (this) {
        case AlertScope.myDepartment:
          return hasDept
              ? 'Suyuylla ($cleanDept)'
              : 'Llaqtaypa suyullan';
        case AlertScope.allPeru:
          return 'Llapa Perú';
        case AlertScope.amberOnly:
          return 'AMBER utqay willakuqlla';
        case AlertScope.muted:
          return 'Ch\'inyachisqa';
      }
    }
    switch (this) {
      case AlertScope.myDepartment:
        return hasDept
            ? 'Solo mi departamento ($cleanDept)'
            : 'Solo mi departamento';
      case AlertScope.allPeru:
        return 'Todo el Perú';
      case AlertScope.amberOnly:
        return 'Solo Alertas AMBER críticas';
      case AlertScope.muted:
        return 'Pausadas';
    }
  }
}

/// Preferencias granulares sobre qué notificaciones recibir y cuándo mostrarlas.
/// Persiste localmente en `SharedPreferences` y se sincroniza hacia `ciudadanos/{uid}`
/// y Topics FCM en dispositivos nativos.
class NotificationPreferencesService extends ChangeNotifier {
  NotificationPreferencesService._();

  static final NotificationPreferencesService instance =
      NotificationPreferencesService._();

  static const String _kEnabledKey = 'notif_pref_enabled_v1';
  static const String _kScopeKey = 'notif_pref_scope_v1';
  static const String _kAmberCriticalKey = 'notif_pref_amber_v1';
  static const String _kFoundUpdatesKey = 'notif_pref_found_v1';
  static const String _kQuietHoursKey = 'notif_pref_quiet_hours_v1';
  static const String _kAppUpdatesKey = 'notif_pref_app_updates_v1';
  static const String _kPrePromptDoneKey = 'notif_pre_prompt_completed_v1';

  static const int defaultQuietStartHour = 22;
  static const int defaultQuietEndHour = 7;

  bool _loaded = false;
  bool _notificationsEnabled = true;
  AlertScope _scope = AlertScope.myDepartment;
  bool _amberCriticalEnabled = true;
  bool _foundUpdatesEnabled = true;
  bool _quietHoursEnabled = false;
  bool _appUpdatesEnabled = true;
  bool _prePromptCompleted = false;

  bool get isLoaded => _loaded;
  bool get notificationsEnabled => _notificationsEnabled;
  AlertScope get scope => _scope;
  bool get amberCriticalEnabled => _amberCriticalEnabled;
  bool get foundUpdatesEnabled => _foundUpdatesEnabled;
  bool get quietHoursEnabled => _quietHoursEnabled;
  bool get appUpdatesEnabled => _appUpdatesEnabled;
  bool get prePromptCompleted => _prePromptCompleted;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _notificationsEnabled = prefs.getBool(_kEnabledKey) ?? true;
      _scope = AlertScope.fromStorage(prefs.getString(_kScopeKey));
      _amberCriticalEnabled = prefs.getBool(_kAmberCriticalKey) ?? true;
      _foundUpdatesEnabled = prefs.getBool(_kFoundUpdatesKey) ?? true;
      _quietHoursEnabled = prefs.getBool(_kQuietHoursKey) ?? false;
      _appUpdatesEnabled = prefs.getBool(_kAppUpdatesKey) ?? true;
      _prePromptCompleted = prefs.getBool(_kPrePromptDoneKey) ?? false;
    } catch (e) {
      debugPrint('⚠️ [NotifPrefs] Error cargando preferencias: $e');
    }
    notifyListeners();
  }

  Future<void> updatePreferences({
    bool? notificationsEnabled,
    AlertScope? scope,
    bool? amberCriticalEnabled,
    bool? foundUpdatesEnabled,
    bool? quietHoursEnabled,
    bool? appUpdatesEnabled,
    bool? prePromptCompleted,
  }) async {
    await ensureLoaded();
    if (notificationsEnabled != null) {
      _notificationsEnabled = notificationsEnabled;
    }
    if (scope != null) {
      _scope = scope;
      if (scope != AlertScope.muted && notificationsEnabled == null) {
        _notificationsEnabled = true;
      }
    }
    if (amberCriticalEnabled != null) {
      _amberCriticalEnabled = amberCriticalEnabled;
    }
    if (foundUpdatesEnabled != null) {
      _foundUpdatesEnabled = foundUpdatesEnabled;
    }
    if (quietHoursEnabled != null) {
      _quietHoursEnabled = quietHoursEnabled;
    }
    if (appUpdatesEnabled != null) {
      _appUpdatesEnabled = appUpdatesEnabled;
    }
    if (prePromptCompleted != null) {
      _prePromptCompleted = prePromptCompleted;
    }

    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setBool(_kEnabledKey, _notificationsEnabled),
        prefs.setString(_kScopeKey, _scope.storageValue),
        prefs.setBool(_kAmberCriticalKey, _amberCriticalEnabled),
        prefs.setBool(_kFoundUpdatesKey, _foundUpdatesEnabled),
        prefs.setBool(_kQuietHoursKey, _quietHoursEnabled),
        prefs.setBool(_kAppUpdatesKey, _appUpdatesEnabled),
        prefs.setBool(_kPrePromptDoneKey, _prePromptCompleted),
      ]);
    } catch (e) {
      debugPrint('⚠️ [NotifPrefs] Error guardando preferencias: $e');
    }
  }

  Future<void> markPrePromptCompleted() async {
    await updatePreferences(prePromptCompleted: true);
  }

  Future<void> clearLocalPreferences() async {
    _notificationsEnabled = true;
    _scope = AlertScope.myDepartment;
    _amberCriticalEnabled = true;
    _foundUpdatesEnabled = true;
    _quietHoursEnabled = false;
    _appUpdatesEnabled = true;
    _prePromptCompleted = false;
    _loaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_kEnabledKey),
        prefs.remove(_kScopeKey),
        prefs.remove(_kAmberCriticalKey),
        prefs.remove(_kFoundUpdatesKey),
        prefs.remove(_kQuietHoursKey),
        prefs.remove(_kAppUpdatesKey),
        prefs.remove(_kPrePromptDoneKey),
      ]);
    } catch (_) {}
  }

  /// Normaliza un nombre de departamento peruano a identificador seguro para Topic FCM.
  static String normalizeTopicDepartment(String raw) {
    final upper = raw
        .trim()
        .toUpperCase()
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll('Ñ', 'N');
    final clean = upper
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (clean == 'CUZCO') return 'CUSCO';
    if (clean == 'LIMA_METROPOLITANA' ||
        clean == 'LIMA_PROVINCIAS' ||
        clean == 'REGPOL_LIMA') {
      return 'LIMA';
    }
    if (clean == 'PROVINCIA_CONSTITUCIONAL_DEL_CALLAO' ||
        clean == 'PROV_CONST_DEL_CALLAO') {
      return 'CALLAO';
    }
    return clean;
  }

  /// Calcula la lista determinista de Topics FCM activos según las preferencias actuales.
  Set<String> computeDesiredTopics({
    String? department,
    bool includeDirectOtaUpdateTopic = false,
  }) {
    if (!_notificationsEnabled || _scope == AlertScope.muted) {
      return const <String>{};
    }

    final topics = <String>{};
    if (_amberCriticalEnabled || _scope == AlertScope.amberOnly) {
      topics.add('alerts_amber');
    }

    if (_foundUpdatesEnabled) {
      topics.add('alerts_found');
    }

    if (includeDirectOtaUpdateTopic &&
        _appUpdatesEnabled &&
        _scope != AlertScope.amberOnly) {
      topics.add('updates_direct_ota');
    }

    switch (_scope) {
      case AlertScope.allPeru:
        topics.add('alerts_all');
        break;
      case AlertScope.myDepartment:
        final cleanDept = normalizeTopicDepartment(department ?? '');
        if (cleanDept.isNotEmpty &&
            cleanDept != 'TODOS' &&
            cleanDept != 'TODAS') {
          topics.add('alerts_dept_$cleanDept');
        } else {
          topics.add('alerts_all');
        }
        break;
      case AlertScope.amberOnly:
      case AlertScope.muted:
        break;
    }
    return topics;
  }

  /// Evalúa si el reloj actual está dentro de horario de descanso (22:00 - 07:00).
  bool isCurrentlyInQuietHours([DateTime? now]) {
    if (!_quietHoursEnabled) return false;
    final hour = (now ?? DateTime.now()).hour;
    return hour >= defaultQuietStartHour || hour < defaultQuietEndHour;
  }

  /// Filtro cliente-lado cuando llega una notificación en primer plano.
  bool shouldPresentForegroundAlert({
    required String type,
    String? caseDepartment,
    String? userDepartment,
    bool isAmber = false,
    bool isPolice = false,
    DateTime? now,
  }) {
    // Los gestores/policías siempre ven pistas nuevas (`comment`) de su jurisdicción.
    if (isPolice && type == 'comment') {
      return true;
    }

    if (!_notificationsEnabled || _scope == AlertScope.muted) {
      return false;
    }

    if (type == 'app_update') {
      if (!_appUpdatesEnabled || _scope == AlertScope.amberOnly) {
        return false;
      }
      if (isCurrentlyInQuietHours(now)) return false;
      return true;
    }

    if (type == 'case_found') {
      if (!_foundUpdatesEnabled) return false;
      if (isCurrentlyInQuietHours(now)) return false;
      return _matchesDepartmentScope(
        caseDepartment: caseDepartment,
        userDepartment: userDepartment,
        isAmber: isAmber,
      );
    }

    final effectiveAmber = isAmber || type == 'amber_alert';
    if (effectiveAmber) {
      if (!_amberCriticalEnabled && _scope != AlertScope.amberOnly) {
        return false;
      }
      // Las alertas AMBER críticas atraviesan el descanso nocturno por seguridad vital.
      return true;
    }

    if (_scope == AlertScope.amberOnly) {
      return false;
    }

    if (isCurrentlyInQuietHours(now)) {
      return false;
    }

    return _matchesDepartmentScope(
      caseDepartment: caseDepartment,
      userDepartment: userDepartment,
      isAmber: false,
    );
  }

  bool _matchesDepartmentScope({
    String? caseDepartment,
    String? userDepartment,
    required bool isAmber,
  }) {
    if (_scope == AlertScope.allPeru || isAmber) return true;
    if (_scope == AlertScope.myDepartment) {
      final normUser = normalizeTopicDepartment(userDepartment ?? '');
      final normCase = normalizeTopicDepartment(caseDepartment ?? '');
      if (normUser.isEmpty ||
          normUser == 'TODOS' ||
          normUser == 'TODAS' ||
          normCase.isEmpty) {
        return true;
      }
      return normUser == normCase;
    }
    return false;
  }

  Map<String, dynamic> toFirestoreFields() {
    return <String, dynamic>{
      'notif_enabled': _notificationsEnabled,
      'notif_scope': _scope.storageValue,
      'notif_amber': _amberCriticalEnabled,
      'notif_found': _foundUpdatesEnabled,
      'notif_quiet_hours': _quietHoursEnabled,
    };
  }

  @visibleForTesting
  void debugSetState({
    bool? notificationsEnabled,
    AlertScope? scope,
    bool? amberCriticalEnabled,
    bool? foundUpdatesEnabled,
    bool? quietHoursEnabled,
    bool? appUpdatesEnabled,
    bool? prePromptCompleted,
  }) {
    _loaded = true;
    if (notificationsEnabled != null) {
      _notificationsEnabled = notificationsEnabled;
    }
    if (scope != null) _scope = scope;
    if (amberCriticalEnabled != null) {
      _amberCriticalEnabled = amberCriticalEnabled;
    }
    if (foundUpdatesEnabled != null) {
      _foundUpdatesEnabled = foundUpdatesEnabled;
    }
    if (quietHoursEnabled != null) {
      _quietHoursEnabled = quietHoursEnabled;
    }
    if (appUpdatesEnabled != null) {
      _appUpdatesEnabled = appUpdatesEnabled;
    }
    if (prePromptCompleted != null) {
      _prePromptCompleted = prePromptCompleted;
    }
    notifyListeners();
  }
}
