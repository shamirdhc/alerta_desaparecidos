import '../core/utils/app_logger.dart';
// Servicio de logout para POLICÍA (mantiene el comportamiento actual)
class PoliceLogoutService {
  static bool _isManualLogout = false;
  static DateTime? _lastResetTime;
  
  static void markManualLogout() {
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] ========== MARCANDO LOGOUT MANUAL ==========');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Estado anterior: $_isManualLogout');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Timestamp: ${DateTime.now()}');
    
    _isManualLogout = true;
    
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Estado nuevo: $_isManualLogout');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] ✅ Logout manual marcado exitosamente');
    
    // Stack trace para ver desde dónde se llama
    final stackTrace = StackTrace.current;
    final lines = stackTrace.toString().split('\n');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Llamado desde:');
    for (int i = 1; i < lines.length && i < 4; i++) {
      AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT]   $i: ${lines[i].trim()}');
    }
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] ========================================');
  }
  
  static bool isManualLogout() {
    final result = _isManualLogout;
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] Consultando estado: $result');
    return result;
  }
  
  static void resetLogoutFlag() {
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] ========== RESETEANDO FLAG ==========');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Estado anterior: $_isManualLogout');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Timestamp: ${DateTime.now()}');
    
    _isManualLogout = false;
    _lastResetTime = DateTime.now();
    
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Estado nuevo: $_isManualLogout');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] Último reseteo: $_lastResetTime');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] ✅ Flag reseteado exitosamente');
    
    // Stack trace detallado para debug
    final stackTrace = StackTrace.current;
    final lines = stackTrace.toString().split('\n');
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] STACK TRACE COMPLETO:');
    for (int i = 1; i < lines.length && i < 8; i++) {
      AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT]   $i: ${lines[i].trim()}');
    }
    AppLogger.debug('LogoutService', '👮 [POLICE-LOGOUT] =====================================');
  }
  
  static bool wasRecentlyReset({int secondsThreshold = 60}) {
    if (_lastResetTime == null) return false;
    
    final now = DateTime.now();
    final difference = now.difference(_lastResetTime!).inSeconds;
    final wasRecent = difference <= secondsThreshold;
    
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] Verificando reseteo reciente:');
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] Último reseteo: $_lastResetTime');
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] Tiempo actual: $now');
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] Diferencia: ${difference}s');
    AppLogger.debug('LogoutService', '🔍 [POLICE-LOGOUT] ¿Fue reciente? $wasRecent (umbral: ${secondsThreshold}s)');
    
    return wasRecent;
  }
}

// Servicio de logout para CIUDADANO (completamente separado)
class CitizenLogoutService {
  static bool _isManualLogout = false;
  static DateTime? _lastResetTime;
  
  static void markManualLogout() {
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] ========== MARCANDO LOGOUT MANUAL ==========');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Estado anterior: $_isManualLogout');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Timestamp: ${DateTime.now()}');
    
    _isManualLogout = true;
    
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Estado nuevo: $_isManualLogout');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] ✅ Logout manual marcado exitosamente');
    
    // Stack trace para ver desde dónde se llama
    final stackTrace = StackTrace.current;
    final lines = stackTrace.toString().split('\n');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Llamado desde:');
    for (int i = 1; i < lines.length && i < 4; i++) {
      AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT]   $i: ${lines[i].trim()}');
    }
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] ========================================');
  }
  
  static bool isManualLogout() {
    final result = _isManualLogout;
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] Consultando estado: $result');
    return result;
  }
  
  static void resetLogoutFlag() {
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] ========== RESETEANDO FLAG ==========');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Estado anterior: $_isManualLogout');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Timestamp: ${DateTime.now()}');
    
    _isManualLogout = false;
    _lastResetTime = DateTime.now();
    
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Estado nuevo: $_isManualLogout');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] Último reseteo: $_lastResetTime');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] ✅ Flag reseteado exitosamente');
    
    // Stack trace detallado para debug
    final stackTrace = StackTrace.current;
    final lines = stackTrace.toString().split('\n');
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] STACK TRACE COMPLETO:');
    for (int i = 1; i < lines.length && i < 8; i++) {
      AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT]   $i: ${lines[i].trim()}');
    }
    AppLogger.debug('LogoutService', '👤 [CITIZEN-LOGOUT] =====================================');
  }
  
  static bool wasRecentlyReset({int secondsThreshold = 60}) {
    if (_lastResetTime == null) return false;
    
    final now = DateTime.now();
    final difference = now.difference(_lastResetTime!).inSeconds;
    final wasRecent = difference <= secondsThreshold;
    
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] Verificando reseteo reciente:');
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] Último reseteo: $_lastResetTime');
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] Tiempo actual: $now');
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] Diferencia: ${difference}s');
    AppLogger.debug('LogoutService', '🔍 [CITIZEN-LOGOUT] ¿Fue reciente? $wasRecent (umbral: ${secondsThreshold}s)');
    
    return wasRecent;
  }
}

// Mantener compatibilidad hacia atrás (alias para policía)
class LogoutService extends PoliceLogoutService {}