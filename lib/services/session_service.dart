import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/app_logger.dart';
import 'logout_service.dart';
/// ============================================================================
/// 🔐 SESSION SERVICE: GESTOR CENTRAL DE SESIÓN Y PERSISTENCIA OFFLINE-FIRST
/// ============================================================================
/// Este servicio es el núcleo de la gestión de identidades en la aplicación.
/// Funcionalidades Principales:
/// 1. Persistencia Local (SharedPreferences): Guarda rol ('police' | 'citizen'), datos personales,
///    número telefónico, y ubicación geográfica de alerta para acceso instantáneo sin internet.
/// 2. Integración con Firebase Auth: Sincroniza tokens y estado de sesión entre la nube y el dispositivo.
/// 3. Resiliencia Multiplataforma: Configura niveles de persistencia (LOCAL y SESSION) para Web, iOS (Safari)
///    y Android.
/// 4. Control de Onboarding: Recuerda si el ciudadano ya configuró su perfil inicial para evitar
///    solicitudes repetitivas en cada apertura.
class SessionService {
  static const String _superAdminEmail = 'shamirdhc2022@gmail.com';
  static User? pendingRedirectUser;

  /// Verifica si un correo coincide con la cuenta matriz superadmin (transición mientras propagan Custom Claims)
  static bool isKnownSuperAdminEmail(String? email) =>
      (email ?? '').trim().toLowerCase() == _superAdminEmail;

  /// Valida rol SuperAdmin verificando Custom Claims de Firebase Auth primero y respaldo controlado
  static Future<bool> isSuperAdminUser(User? user) async {
    if (user == null) return false;
    try {
      final tokenResult = await user.getIdTokenResult();
      final claims = tokenResult.claims;
      if (claims != null &&
          (claims['rol'] == 'superadmin' || claims['superadmin'] == true)) {
        return true;
      }
    } catch (_) {}
    return isKnownSuperAdminEmail(user.email);
  }

  static Future<User?>? _pendingAnonAuth;

  /// Garantiza sesión autenticada en Firebase Auth (anónima si aún no existe) antes de operaciones Firestore
  static Future<User?> ensureFirebaseAuth({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (CitizenLogoutService.isManualLogout() ||
        PoliceLogoutService.isManualLogout()) {
      return FirebaseAuth.instance.currentUser;
    }
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) return current;

    _pendingAnonAuth ??= _signInAnonymouslySafe(timeout);
    try {
      return await _pendingAnonAuth!;
    } finally {
      _pendingAnonAuth = null;
    }
  }

  static Future<User?> _signInAnonymouslySafe(Duration timeout) async {
    try {
      final cred = await FirebaseAuth.instance.signInAnonymously().timeout(timeout);
      return cred.user;
    } catch (e) {
      debugPrint('⚠️ [AUTH] No se pudo iniciar sesión anónima silenciosa: $e');
      return null;
    }
  }
  static const String _userRoleKey = 'userRole';
  static const String _userIdKey = 'userId';
  static const String _phoneNumberKey = 'phoneNumber';
  static const String _userNameKey = 'userName'; // Clave para el nombre
  static const String _nombresKey = 'user_nombres';
  static const String _apellidosKey = 'user_apellidos';
  static const String _distritoKey = 'user_distrito';
  static const String _onboardingCompletedKey = 'user_onboarding_completed';
  static const String _biometricEnabledKey = 'biometric_enabled';
  static const String _lastLoginKey = 'lastLogin';
  static const String _sessionValidKey = 'sessionValid';
  static const String _firebaseTokenKey = 'firebase_token';

  // Configurar persistencia de Firebase Auth
  static Future<void> initializeFirebaseAuth() async {
    try {
      if (kIsWeb) {
        try {
          await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
          AppLogger.debug('SessionService', '✅ [AUTH] Persistencia de Firebase configurada para Web (LOCAL)');
        } catch (_) {
          try {
            await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
            AppLogger.debug('SessionService', 'ℹ️ [AUTH] Fallback de persistencia configurado (SESSION) para Safari Privado');
          } catch (_) {}
        }
        try {
          final redirectCred = await FirebaseAuth.instance.getRedirectResult();
          if (redirectCred.user != null) {
            pendingRedirectUser = redirectCred.user;
            final u = redirectCred.user!;
            final isSuper = isKnownSuperAdminEmail(u.email);
            final prefs = await SharedPreferences.getInstance();
            final existingRole = prefs.getString(_userRoleKey);
            final roleToSet = isSuper ? 'police' : (existingRole ?? 'citizen');
            await prefs.setString(_userRoleKey, roleToSet);
            await prefs.setString(_userIdKey, u.uid);
            await prefs.setBool(_sessionValidKey, true);
            AppLogger.debug('SessionService', '✅ [AUTH iOS/Web] Usuario recuperado de getRedirectResult: ${u.uid} ($roleToSet)');
          }
        } catch (e) {
          debugPrint('[AUTH Web Redirect Result] $e');
        }
      } else {
        AppLogger.debug('SessionService', '✅ [AUTH] Persistencia de Firebase activa por defecto en móvil');
      }
    } catch (e) {
      AppLogger.error('SessionService', '❌ [AUTH] Error configurando persistencia: $e');
    }
  }

  static Future<void> saveUserSession({
    required String userRole,
    required String userId,
    required String phoneNumber,
    String? userName,
    String? nombres,
    String? apellidos,
    String? departamento,
    String? provincia,
    String? distrito,
    bool biometricEnabled = false,
    bool markOnboardingCompleted = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Obtener token de Firebase si está disponible
      String? firebaseToken;
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        try {
          firebaseToken = await currentUser.getIdToken();
        } catch (e) {
          AppLogger.warn('SessionService', '⚠️ [AUTH] No se pudo obtener token: $e');
        }
      }

      final effectiveFullName = (userName != null && userName.trim().isNotEmpty)
          ? userName.trim()
          : ((nombres != null && apellidos != null) ? '$nombres $apellidos'.trim() : '');

      await Future.wait([
        prefs.setString(_userRoleKey, userRole),
        prefs.setString('user_role', userRole),
        prefs.setString(_userIdKey, userId),
        prefs.setString(_phoneNumberKey, phoneNumber),
        prefs.setString('user_phone', phoneNumber),
        if (effectiveFullName.isNotEmpty) ...[
          prefs.setString(_userNameKey, effectiveFullName),
          prefs.setString('user_name', effectiveFullName),
        ],
        if (nombres != null && nombres.trim().isNotEmpty)
          prefs.setString(_nombresKey, nombres.trim()),
        if (apellidos != null && apellidos.trim().isNotEmpty)
          prefs.setString(_apellidosKey, apellidos.trim()),
        if (departamento != null && departamento.trim().isNotEmpty) ...[
          prefs.setString('user_departamento', departamento.trim().toUpperCase()),
          prefs.setString('user_department', departamento.trim().toUpperCase()),
        ],
        if (provincia != null && provincia.trim().isNotEmpty)
          prefs.setString('user_provincia', provincia.trim()),
        if (distrito != null && distrito.trim().isNotEmpty)
          prefs.setString(_distritoKey, distrito.trim()),
        if (markOnboardingCompleted)
          prefs.setBool(_onboardingCompletedKey, true),
        prefs.setBool(_biometricEnabledKey, biometricEnabled),
        prefs.setString(_lastLoginKey, DateTime.now().toIso8601String()),
        prefs.setBool(_sessionValidKey, true),
        if (firebaseToken != null) prefs.setString(_firebaseTokenKey, firebaseToken),
        if (userRole == 'citizen') ...[
          prefs.setBool('is_superadmin', false),
          prefs.remove('is_superadmin'),
        ],
      ]);
      
      AppLogger.debug('SessionService', '✅ [AUTH] Sesión guardada exitosamente con perfil completo (rol: $userRole)');
    } catch (e) {
      throw Exception('Error al guardar sesión: $e');
    }
  }

  /// Migración quirúrgica y transparente de usuarios existentes.
  /// Si el usuario ya inició sesión previamente (Google, correo, policía o perfil guardado en SharedPreferences),
  /// conserva el 100% de sus datos y marca el onboarding como completado para que NUNCA
  /// vuelva a ingresar sus datos.
  static Future<String?> checkAndMigrateExistingUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Si ya tiene el nuevo onboarding completado, retornar rol directamente
      final bool alreadyOnboarded = prefs.getBool(_onboardingCompletedKey) ?? false;
      final cachedRole = prefs.getString(_userRoleKey) ?? prefs.getString('user_role');
      if (alreadyOnboarded) {
        return cachedRole ?? 'citizen';
      }

      // 2. Revisar si hay un usuario autenticado en Firebase Auth (Google, correo, policía - NO anónimo)
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null && !currentUser.isAnonymous) {
        final isSuperadmin = isKnownSuperAdminEmail(currentUser.email);

        if (isSuperadmin) {
          await prefs.setString(_userRoleKey, 'police');
          await prefs.setString('user_role', 'police');
          await prefs.setBool('is_superadmin', true);
          await prefs.setBool(_onboardingCompletedKey, true);
          return 'police';
        }

        // Revisar si es policía en Firestore
        try {
          final policeDoc = await FirebaseFirestore.instance
              .collection('policias')
              .doc(currentUser.uid)
              .get()
              .timeout(const Duration(milliseconds: 1500));
          if (policeDoc.exists) {
            await prefs.setString(_userRoleKey, 'police');
            await prefs.setString('user_role', 'police');
            await prefs.setBool(_onboardingCompletedKey, true);
            return 'police';
          }
        } catch (_) {}

        // Es un ciudadano con cuenta Firebase previa: recuperar sus datos existentes
        String nombres = prefs.getString(_nombresKey) ?? '';
        String apellidos = prefs.getString(_apellidosKey) ?? '';
        String phone = currentUser.phoneNumber ?? prefs.getString(_phoneNumberKey) ?? prefs.getString('user_phone') ?? '';
        String dept = prefs.getString('user_departamento') ?? prefs.getString('user_department') ?? '';
        String prov = prefs.getString('user_provincia') ?? '';
        String dist = prefs.getString(_distritoKey) ?? '';

        try {
          final citizenDoc = await FirebaseFirestore.instance
              .collection('ciudadanos')
              .doc(currentUser.uid)
              .get()
              .timeout(const Duration(milliseconds: 1500));
          if (citizenDoc.exists && citizenDoc.data() != null) {
            final data = citizenDoc.data()!;
            if (nombres.isEmpty) nombres = data['nombres']?.toString() ?? '';
            if (apellidos.isEmpty) apellidos = data['apellidos']?.toString() ?? '';
            if (phone.isEmpty) phone = data['celular']?.toString() ?? data['telefono']?.toString() ?? '';
            if (dept.isEmpty) dept = data['departamento']?.toString() ?? '';
            if (prov.isEmpty) prov = data['provincia']?.toString() ?? '';
            if (dist.isEmpty) dist = data['distrito']?.toString() ?? '';
          }
        } catch (_) {}

        if (nombres.isEmpty && currentUser.displayName != null && currentUser.displayName!.isNotEmpty) {
          final parts = currentUser.displayName!.trim().split(' ');
          if (parts.length == 1) {
            nombres = parts[0];
          } else if (parts.length >= 2) {
            nombres = parts.sublist(0, parts.length - 1).join(' ');
            apellidos = parts.last;
          }
        }

        final fullName = '$nombres $apellidos'.trim().isNotEmpty
            ? '$nombres $apellidos'.trim()
            : (currentUser.displayName ?? 'Ciudadano');

        // Persistir migración sin alterar sus datos
        await Future.wait([
          prefs.setString(_userRoleKey, 'citizen'),
          prefs.setString('user_role', 'citizen'),
          prefs.setString(_userIdKey, currentUser.uid),
          prefs.setString(_userNameKey, fullName),
          prefs.setString('user_name', fullName),
          prefs.setString(_nombresKey, nombres),
          prefs.setString(_apellidosKey, apellidos),
          prefs.setString(_phoneNumberKey, phone),
          prefs.setString('user_phone', phone),
          if (dept.isNotEmpty) prefs.setString('user_departamento', dept),
          if (prov.isNotEmpty) prefs.setString('user_provincia', prov),
          if (dist.isNotEmpty) prefs.setString(_distritoKey, dist),
          prefs.setBool(_onboardingCompletedKey, true),
          prefs.setBool('is_spectator_mode', false),
        ]);

        AppLogger.debug('SessionService', '⭐ [MIGRATION] Usuario existente de Firebase Auth migrado con éxito: ${currentUser.uid}');
        return 'citizen';
      }

      // 3. Revisar si hay sesión previa guardada en SharedPreferences (incluso sin Firebase Auth activo)
      final savedName = prefs.getString(_userNameKey) ?? prefs.getString('user_name');
      final savedPhone = prefs.getString(_phoneNumberKey) ?? prefs.getString('user_phone');
      final bool isSpectator = prefs.getBool('is_spectator_mode') ?? false;

      if (savedName != null &&
          savedName.trim().isNotEmpty &&
          savedName != 'Modo Espectador' &&
          savedName != 'Modo Explorador' &&
          !isSpectator) {
        // Usuario que ya había registrado sus datos previamente
        await prefs.setBool(_onboardingCompletedKey, true);
        await prefs.setString(_userRoleKey, cachedRole ?? 'citizen');
        await prefs.setString('user_role', cachedRole ?? 'citizen');
        if (savedPhone != null && savedPhone.isNotEmpty) {
          await prefs.setString(_phoneNumberKey, savedPhone);
          await prefs.setString('user_phone', savedPhone);
        }

        // Autenticación anónima silenciosa en segundo plano si no hay usuario
        try {
          if (FirebaseAuth.instance.currentUser == null) {
            await FirebaseAuth.instance.signInAnonymously().timeout(const Duration(seconds: 3));
          }
        } catch (_) {}

        AppLogger.debug('SessionService', '⭐ [MIGRATION] Usuario con datos previos en SharedPreferences migrado: $savedName');
        return cachedRole ?? 'citizen';
      }

      // Si es un usuario nuevo (o solo tenía espectador sin datos reales), retorna null
      return null;
    } catch (e) {
      AppLogger.warn('SessionService', '⚠️ [MIGRATION] Aviso durante migración: $e');
      return null;
    }
  }

  // Verificar y sincronizar autenticación
  static Future<bool> ensureUserAuthenticated() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final session = await getUserSession();
      
      if (currentUser != null && session != null) {
        return true;
      }

      // Si el onboarding ya está completado, re-autenticar silenciosamente
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_onboardingCompletedKey) == true) {
        if (currentUser == null) {
          try {
            await FirebaseAuth.instance.signInAnonymously().timeout(const Duration(seconds: 4));
          } catch (_) {}
        }
        return true;
      }
      
      if (currentUser == null && session != null) {
        // Intentar re-autenticar usando el número de teléfono guardado
        AppLogger.debug('SessionService', '🔄 [AUTH] Intentando re-autenticación silenciosa');
        return await _attemptSilentReauth(session);
      }
      
      return false;
    } catch (e) {
      AppLogger.error('SessionService', '❌ [AUTH] Error verificando autenticación: $e');
      return false;
    }
  }

  static Future<bool> _attemptSilentReauth(Map<String, dynamic> session) async {
    try {
      // Verificar si el token guardado aún es válido
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_firebaseTokenKey);
      
      if (savedToken != null) {
        // Intentar validar el token
        try {
          // Verificar si el usuario existe en Firestore
          final isValid = await validateUserInDatabase(
            session['userId'],
            session['userRole'],
          );
          
          if (isValid) {
            AppLogger.debug('SessionService', '✅ [AUTH] Re-autenticación silenciosa exitosa');
            return true;
          }
        } catch (e) {
          AppLogger.error('SessionService', '❌ [AUTH] Token inválido: $e');
        }
      }
      
      return false;
    } catch (e) {
      AppLogger.error('SessionService', '❌ [AUTH] Error en re-autenticación silenciosa: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getUserSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final userRole = prefs.getString(_userRoleKey);
      final userId = prefs.getString(_userIdKey);
      final phoneNumber = prefs.getString(_phoneNumberKey);
      final userName = prefs.getString(_userNameKey); // Recuperar nombre
      final biometricEnabled = prefs.getBool(_biometricEnabledKey) ?? false;
      final lastLoginStr = prefs.getString(_lastLoginKey);
      final sessionValid = prefs.getBool(_sessionValidKey) ?? false;

      final currentUser = FirebaseAuth.instance.currentUser;

      // Si no hay rol o id pero Firebase Auth tiene un usuario activo, inferir id
      final effectiveUserId = userId ?? currentUser?.uid;
      

      if (effectiveUserId == null || (!sessionValid && currentUser == null)) {
        return null;
      }

      // Si Firebase Auth tiene un usuario activo, mantener la sesión siempre válida
      if (currentUser != null && currentUser.uid == effectiveUserId) {
        await prefs.setString(_lastLoginKey, DateTime.now().toIso8601String());
        await prefs.setBool(_sessionValidKey, true);
      } else if (lastLoginStr != null) {
        final lastLogin = DateTime.parse(lastLoginStr);
        final now = DateTime.now();
        // Solo expirar después de 30 días si no está en Firebase Auth
        if (now.difference(lastLogin).inDays > 30) {
          await clearUserSession();
          return null;
        }
      }

      String? resolvedRole = userRole;
      if (resolvedRole != 'citizen' && currentUser != null && isKnownSuperAdminEmail(currentUser.email)) {
        resolvedRole = 'police';
      }

      return {
        'userRole': resolvedRole,
        'userId': userId,
        'phoneNumber': phoneNumber,
        'name': userName, // Incluir nombre en la respuesta
        'nombres': prefs.getString(_nombresKey),
        'apellidos': prefs.getString(_apellidosKey),
        'departamento': prefs.getString('user_departamento') ?? prefs.getString('user_department'),
        'provincia': prefs.getString('user_provincia'),
        'distrito': prefs.getString(_distritoKey),
        'biometricEnabled': biometricEnabled,
        'lastLogin': lastLoginStr,
      };
    } catch (e) {
      return null;
    }
  }

  static Future<void> clearUserSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Limpiar todas las claves relacionadas con la sesión
      final keysToRemove = [
        _userRoleKey,
        _userIdKey,
        _phoneNumberKey,
        _userNameKey, // Incluir nombre en la limpieza
        _biometricEnabledKey,
        _lastLoginKey,
        _firebaseTokenKey,
        // Claves adicionales que podrían existir
        'user_role',
        'userRole',
        'last_phone_number',
        'biometric_enabled',
        'is_demo_session',
        'is_superadmin',
      ];

      await Future.wait([
        ...keysToRemove.map((key) => prefs.remove(key)),
        prefs.setBool(_sessionValidKey, false),
        prefs.setBool('is_superadmin', false),
      ]);

      AppLogger.debug('SessionService', '✅ [AUTH] Sesión limpiada exitosamente');
    } catch (e) {
      AppLogger.error('SessionService', '❌ [AUTH] Error al limpiar sesión: $e');
      throw Exception('Error al limpiar sesión: $e');
    }
  }

  static Future<bool> isSessionValid() async {
    try {
      final session = await getUserSession();
      return session != null;
    } catch (e) {
      return false;
    }
  }

  static Future<void> updateLastLogin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastLoginKey, DateTime.now().toIso8601String());
      
      // Actualizar token si es posible
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        try {
          final token = await currentUser.getIdToken(true); // Forzar refresh
          if (token != null) {
            await prefs.setString(_firebaseTokenKey, token);
          }
        } catch (e) {
          AppLogger.warn('SessionService', '⚠️ [AUTH] No se pudo actualizar token: $e');
        }
      }
    } catch (e) {
      // Ignorar errores de actualización
    }
  }

  static Future<bool> validateUserInDatabase(
    String userId,
    String userRole,
  ) async {
    try {
      final collection = userRole == 'police' ? 'policias' : 'ciudadanos';
      final doc = await FirebaseFirestore.instance
          .collection(collection)
          .doc(userId)
          .get()
          .timeout(const Duration(seconds: 10));

      if (!doc.exists) {
        return false;
      }

      // Para ciudadanos, verificar que no estén vetados
      if (userRole == 'citizen') {
        final data = doc.data();
        if (data != null && data['vetado'] == true) {
          return false;
        }
      }

      return true;
    } catch (e) {
      AppLogger.error('SessionService', '❌ [AUTH] Error validando usuario en base de datos: $e');
      return false;
    }
  }

  // --- MÓDULO DE ADVERTENCIA LEGAL ÚNICA (ART. 368 CÓDIGO PENAL) ---
  static const String _legalDisclaimerKey = 'legal_disclaimer_accepted';

  /// Verifica si el usuario ya aceptó la advertencia legal de responsabilidad
  static Future<bool> hasAcceptedLegalDisclaimer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_legalDisclaimerKey) ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Guarda que el usuario aceptó la advertencia legal para no volver a mostrársela
  static Future<void> setAcceptedLegalDisclaimer(bool accepted) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_legalDisclaimerKey, accepted);

      // Si el usuario tiene sesión activa, respaldarlo también en Firestore
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(currentUser.uid)
            .set({
              'has_accepted_disclaimer': accepted,
              'disclaimer_accepted_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      AppLogger.error('SessionService', '⚠️ [DISCLAIMER] Error guardando aceptación legal: $e');
    }
  }
}

