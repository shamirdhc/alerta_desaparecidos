import 'dart:async';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'common/styles/app_theme.dart';
import 'presentation/screens/welcome_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/screens/modern_login_screen.dart';
import 'presentation/citizen/screens/citizen_home_screen.dart';
import 'presentation/citizen/screens/about_screen.dart';
import 'presentation/police/screens/police_home_screen.dart';
import 'presentation/superadmin/screens/superadmin_sync_monitor_screen.dart';
import 'presentation/superadmin/screens/superadmin_analytics_screen.dart';
import 'services/session_service.dart';
import 'services/logout_service.dart';
import 'main.dart'; // Para acceder al navigatorKey
import 'package:alerta_desaparecidos/injection.dart' as di;
import 'package:alerta_desaparecidos/presentation/police/view_models/police_manage_missing_view_model.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_missing_view_model.dart';
import 'package:alerta_desaparecidos/presentation/citizen/view_models/view_found_view_model.dart';
import 'services/theme_service.dart';
import 'services/language_service.dart';
import 'core/performance/adaptive_performance_service.dart';

import 'core/utils/app_logger.dart';
/// Permite el arrastre táctil y con mouse/trackpad en toda la app en Web y Escritorio
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}

/// ============================================================================
/// 🏛️ MYAPP: RAÍZ Y CONFIGURACIÓN GLOBAL DE LA APLICACIÓN
/// ============================================================================
/// Configura:
/// 1. Proveedores de estado reactivo (Theme, Idioma Quechua/Español, ViewModels)
/// 2. Soporte multiplataforma con scroll universal táctil/ratón
/// 3. Temas Dinámicos Claro / Oscuro con alto contraste WCAG AAA
/// 4. Rutas principales de navegación del ecosistema PNP / Ciudadanía
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Motor adaptativo de rendimiento gráfico y memoria por hardware
        ChangeNotifierProvider.value(
          value: AdaptivePerformanceService.instance,
        ),
        // Gestor de modo Claro / Oscuro reactivo
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
        ),
        // Gestor de localización bilingüe (Español / Runasimi Quechua)
        ChangeNotifierProvider(
          create: (_) => LanguageService(),
        ),
        // ViewModel: Gestión de Desaparecidos para Efectivos Policiales
        ChangeNotifierProvider(
          create: (_) => di.locator<PoliceManageMissingViewModel>(),
        ),
        // ViewModel: Consulta y Búsqueda de Personas Desaparecidas (Ciudadano)
        ChangeNotifierProvider(
          create: (_) => di.locator<ViewMissingViewModel>(),
        ),
        // ViewModel: Personas Ubicadas / Reencuentros Felices
        ChangeNotifierProvider(create: (_) => di.locator<ViewFoundViewModel>()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Alerta Desaparecidos Perú',
            scrollBehavior: const AppScrollBehavior(),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            locale: const Locale('es', 'ES'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('es', 'ES'), Locale('en', 'US')],
            // AuthWrapper evalúa la sesión offline/online y enruta dinámicamente
            home: const AuthWrapper(),
            routes: {
              '/splash': (context) => const SplashScreen(),
              '/welcome': (context) => const WelcomeScreen(),
              '/modern_login': (context) => const ModernLoginScreen(),
              '/citizen_home': (context) => const CitizenHomeScreen(),
              '/police_home': (context) => const PoliceHomeScreen(),
              '/sync_monitor': (context) => const SuperAdminSyncMonitorScreen(),
              '/superadmin_analytics': (context) => const SuperAdminAnalyticsScreen(),
              '/about': (context) => const AboutScreen(),
            },
          );
        },
      ),
    );
  }
}

/// ============================================================================
/// 🛡️ AUTH WRAPPER: ENRUTAMIENTO INTELIGENTE Y RESOLUCIÓN DE SESIÓN
/// ============================================================================
/// Responsabilidad:
/// - Detecta si el usuario ya realizó el onboarding ciudadano (Offline-First).
/// - Verifica si existe sesión policial activa o credenciales superadmin.
/// - Controla transiciones suaves evitando pantallas en blanco o parpadeos.
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoading = true;
  Widget _homeWidget = const WelcomeScreen();
  bool _hasNavigated = false;
  bool _isCheckingAuth = false;
  bool _markedUiReady = false;
  StreamSubscription<User?>? _authSubscription;

  bool _isManualLogoutActive() {
    return CitizenLogoutService.isManualLogout() || PoliceLogoutService.isManualLogout();
  }

  @override
  void initState() {
    super.initState();
    _checkAuthState();
    Future.delayed(
      const Duration(milliseconds: 700),
      checkAndOpenInitialCaseDeepLink,
    );

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((User? user) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted || _isCheckingAuth) return;
        // En iPhone (Safari iOS), authStateChanges puede emitir el usuario autenticado
        // unos milisegundos después de que _checkAuthState mostró WelcomeScreen.
        // Si seguimos en WelcomeScreen y ya hay un usuario válido, redirigir al Home:
        if (!_hasNavigated || (user != null && _homeWidget is WelcomeScreen && !_isManualLogoutActive())) {
          _hasNavigated = false;
          _handleAuthStateChange(user);
        }
      });
    });
  }

  Future<String> _resolveUserRole(String uid) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (await SessionService.isSuperAdminUser(user)) {
        AppLogger.debug('MyApp', '⭐ [AUTH] _resolveUserRole asignando rol police a Superadmin');
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userRole', 'police');
        await prefs.setString('user_role', 'police');
        await prefs.setBool('is_superadmin', true);
        return 'police';
      }

      final prefs = await SharedPreferences.getInstance();
      final cachedRole = prefs.getString('userRole') ?? prefs.getString('user_role');
      if (cachedRole == 'citizen') {
        return 'citizen';
      }
      final session = await SessionService.getUserSession();
      if (session != null && session['userRole'] != null) {
        return session['userRole'].toString();
      }
      if (cachedRole != null && cachedRole.isNotEmpty) {
        return cachedRole;
      }
      final policeDoc = await FirebaseFirestore.instance
          .collection('policias')
          .doc(uid)
          .get()
          .timeout(const Duration(milliseconds: 1200));
      if (policeDoc.exists) {
        await prefs.setString('userRole', 'police');
        return 'police';
      }
      await prefs.setString('userRole', 'citizen');
      return 'citizen';
    } catch (_) {
      return 'citizen';
    }
  }

  Future<void> _handleAuthStateChange(User? user) async {
    if (_isManualLogoutActive()) {
      AppLogger.debug('MyApp', '🚫 [AUTH] Logout manual detectado - manejando navegación');
      if (user == null && mounted && !_hasNavigated) {
        await SessionService.clearUserSession();
        setState(() {
          _homeWidget = const WelcomeScreen();
          _isLoading = false;
          _hasNavigated = true;
        });
        AppLogger.debug('MyApp', '✅ [AUTH] Navegación a WelcomeScreen completada por logout manual');
      }
      return;
    }

    if (_isCheckingAuth || _hasNavigated) return;
    
    setState(() {
      _isCheckingAuth = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final bool alreadyOnboarded = prefs.getBool('user_onboarding_completed') ?? false;

      if (user == null) {
        if (alreadyOnboarded) {
          // El ciudadano ya está configurado con sus datos; no mandarlo al login, mantenerlo en CitizenHomeScreen
          if (mounted && !_hasNavigated) {
            setState(() {
              _homeWidget = const CitizenHomeScreen();
              _isLoading = false;
              _hasNavigated = true;
            });
          }
        } else {
          // Revisar si califica para migración automática de datos existentes
          final migratedRole = await SessionService.checkAndMigrateExistingUser();
          if (migratedRole != null && mounted && !_hasNavigated) {
            setState(() {
              _homeWidget = migratedRole == 'police' ? const PoliceHomeScreen() : const CitizenHomeScreen();
              _isLoading = false;
              _hasNavigated = true;
            });
          } else if (mounted && !_hasNavigated) {
            setState(() {
              _homeWidget = const WelcomeScreen();
              _isLoading = false;
              _hasNavigated = true;
            });
          }
        }
      } else {
        AppLogger.debug('MyApp', '🔍 [AUTH] Usuario detectado: ${user.uid} (anónimo: ${user.isAnonymous})');
        final hasAdminEmail = user.email != null && user.email!.trim().isNotEmpty;
        final bool isSpectator = prefs.getBool('is_spectator_mode') ?? false;

        // Si es usuario anónimo o modo explorador sin registro completado:
        if ((user.isAnonymous || isSpectator) && !alreadyOnboarded && !hasAdminEmail) {
          final migratedRole = await SessionService.checkAndMigrateExistingUser();
          if (migratedRole != null && mounted && !_hasNavigated) {
            setState(() {
              _homeWidget = migratedRole == 'police' ? const PoliceHomeScreen() : const CitizenHomeScreen();
              _isLoading = false;
              _hasNavigated = true;
            });
          } else if (mounted && !_hasNavigated) {
            setState(() {
              _homeWidget = const WelcomeScreen();
              _isLoading = false;
              _hasNavigated = true;
            });
          }
          return;
        }

        final role = await _resolveUserRole(user.uid);
        if (hasAdminEmail || alreadyOnboarded) {
          await prefs.setBool('user_onboarding_completed', true);
        }
        if (mounted && !_hasNavigated) {
          setState(() {
            _homeWidget = role == 'police' ? const PoliceHomeScreen() : const CitizenHomeScreen();
            _isLoading = false;
            _hasNavigated = true;
          });
          AppLogger.debug('MyApp', '✅ [AUTH] Redirigiendo automáticamente a ${role == "police" ? "PoliceHomeScreen" : "CitizenHomeScreen"}');
        }
      }
    } catch (e) {
      AppLogger.error('MyApp', '❌ [AUTH] Error manejando cambio de estado: $e');
      if (mounted && !_hasNavigated) {
        setState(() {
          _homeWidget = const WelcomeScreen();
          _isLoading = false;
          _hasNavigated = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingAuth = false;
        });
      }
    }
  }

  Future<void> _checkAuthState() async {
    if (_hasNavigated || _isCheckingAuth) return;
    
    setState(() {
      _isCheckingAuth = true;
    });
    // Tiempo de transición de ultra alto rendimiento (120ms)
    // Permite al framework pintar el primer frame sin bloqueos ni parpadeos
    final minSplashDuration = Future.delayed(const Duration(milliseconds: 120));

    try {
      // 1. Migración inteligente de usuarios existentes y restauración de sesión
      final migratedRole = await SessionService.checkAndMigrateExistingUser();
      if (migratedRole != null) {
        await minSplashDuration;
        if (mounted && !_hasNavigated) {
          setState(() {
            _homeWidget = migratedRole == 'police' ? const PoliceHomeScreen() : const CitizenHomeScreen();
            _isLoading = false;
            _hasNavigated = true;
          });
          AppLogger.debug('MyApp', '✅ [AUTH] Usuario migrado/autenticado directo a: ${_homeWidget.runtimeType}');
        }
        return;
      }

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null && !currentUser.isAnonymous) {
        final role = await _resolveUserRole(currentUser.uid);
        await minSplashDuration;
        if (mounted && !_hasNavigated) {
          setState(() {
            _homeWidget = role == 'police' ? const PoliceHomeScreen() : const CitizenHomeScreen();
            _isLoading = false;
            _hasNavigated = true;
          });
          AppLogger.debug('MyApp', '✅ [AUTH] Sesión persistente restaurada para ${currentUser.uid} (rol: $role)');
        }
        return;
      }

      await minSplashDuration;
      if (mounted && !_hasNavigated) {
        setState(() {
          _homeWidget = const WelcomeScreen();
          _isLoading = false;
          _hasNavigated = true;
        });
      }
    } catch (e) {
      AppLogger.error('MyApp', '❌ [AUTH] Error verificando estado de autenticación: $e');
      await minSplashDuration;
      if (mounted && !_hasNavigated) {
        setState(() {
          _homeWidget = const WelcomeScreen();
          _isLoading = false;
          _hasNavigated = true;
        });
      }
    } finally {
      if (mounted && !_hasNavigated) {
        setState(() {
          _isLoading = false;
          _hasNavigated = true;
          _isCheckingAuth = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoading && _hasNavigated && !_markedUiReady) {
      _markedUiReady = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        markAuthUiReadyForNotifications();
      });
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _isLoading
          ? const SplashScreen(key: ValueKey('splash_screen'))
          : KeyedSubtree(
              key: const ValueKey('home_widget'),
              child: _homeWidget,
            ),
    );
  }
}

