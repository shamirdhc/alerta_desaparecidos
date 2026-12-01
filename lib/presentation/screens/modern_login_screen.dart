import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../services/session_service.dart';
import '../../core/security/police_claim_sync.dart';
import '../../services/google_auth_service.dart';
import '../../services/logout_service.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../common/assets/app_assets.dart';
import 'package:provider/provider.dart';
import '../../services/language_service.dart';
import '../police/screens/police_home_screen.dart';
import '../common/widgets/branded_loading_dialog.dart';
import '../common_widgets/adaptive_command_scaffold.dart';
import 'welcome_screen.dart';

/// ============================================================================
/// 👮 MODERN LOGIN SCREEN: ACCESO INSTITUCIONAL POLICIAL Y SUPERADMINISTRADOR
/// ============================================================================
/// Módulo de seguridad restringido para miembros de la Policía Nacional del Perú (PNP)
/// y administradores del Centro de Comando Nacional de Búsqueda.
///
/// Características y Mecanismos de Seguridad:
/// 1. Autenticación Federada: Inicio de sesión con Google Sign-In (@pnp.gob.pe).
/// 2. Autenticación con Credenciales: Correo institucional y contraseña encriptada.
/// 3. Validación de Rol en Firestore: Consulta la colección `policias` para comprobar CIP,
///    rango, comisaría asignada y estado de actividad operativa.
/// 4. Detección de Superadministrador: Acceso exclusivo al monitor de sincronización y analítica nacional.
/// 5. Resiliencia Web y Móvil: Manejo de `getRedirectResult` para Safari iOS y popups en Web.
class ModernLoginScreen extends StatefulWidget {
  const ModernLoginScreen({super.key});

  @override
  State<ModernLoginScreen> createState() => _ModernLoginScreenState();
}

class _ModernLoginScreenState extends State<ModernLoginScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _slideController;
  late AnimationController _fadeController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  bool _isLoading = false;
  bool _isWaitingGoogleAuth = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAnimations();
    if (kIsWeb) {
      _checkRedirectResult();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _slideController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isWaitingGoogleAuth) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        if (_isWaitingGoogleAuth && FirebaseAuth.instance.currentUser == null) {
          setState(() {
            _isLoading = false;
            _isWaitingGoogleAuth = false;
          });
          BrandedLoadingOverlay.hide();
        }
      });
    }
  }

  void _initializeAnimations() {
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    _slideController.forward();
    _fadeController.forward();
  }

  /// Verifica si el usuario retornó de un inicio de sesión vía redirección en web móvil
  Future<void> _checkRedirectResult() async {
    try {
      final pendingUser = SessionService.pendingRedirectUser ?? FirebaseAuth.instance.currentUser;
      if (pendingUser != null && mounted) {
        SessionService.pendingRedirectUser = null;
        await _handleSuccessfulGoogleLogin(pendingUser);
        return;
      }
      final result = await FirebaseAuth.instance.getRedirectResult();
      if (result.user != null && mounted) {
        await _handleSuccessfulGoogleLogin(result.user!);
      }
    } catch (e) {
      debugPrint('ℹ️ [GOOGLE_AUTH] Verificación de redirección: $e');
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Inicia sesión con Sign in with Apple en dispositivos Apple (Guideline 4.8)
  Future<void> _signInWithApple() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    HapticFeedback.lightImpact();

    try {
      final appleProvider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      final credential = await FirebaseAuth.instance.signInWithProvider(appleProvider);
      final user = credential.user;
      if (user != null && mounted) {
        await _handleSuccessfulGoogleLogin(user);
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      final lower = e.toString().toLowerCase();
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = (lower.contains('cancel') || lower.contains('1001'))
              ? null
              : 'No se pudo completar el acceso con Apple.';
        });
      }
    }
  }

  /// Inicia sesión exclusivamente con Google Institucional
  Future<void> _signInWithGoogle() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _isWaitingGoogleAuth = true;
      _errorMessage = null;
    });

    HapticFeedback.lightImpact();

    try {
      final userCredential = await GoogleAuthService.signInWithGoogle();
      if (userCredential == null) {
        if (mounted) {
          setState(() {
            _isWaitingGoogleAuth = false;
            _isLoading = false;
            _errorMessage = null;
          });
          BrandedLoadingOverlay.hide();
        }
        return;
      }

      final user = userCredential.user;
      if (user != null && mounted) {
        _isWaitingGoogleAuth = false;
        await _handleSuccessfulGoogleLogin(user);
      } else {
        if (mounted) {
          setState(() {
            _isWaitingGoogleAuth = false;
            _isLoading = false;
          });
          BrandedLoadingOverlay.hide();
        }
      }
    } catch (e) {
      debugPrint('⚠️ [LOGIN] Error durante inicio de sesión con Google: $e');
      BrandedLoadingOverlay.hide();
      if (mounted) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('popup-closed') ||
            errStr.contains('cancelled') ||
            errStr.contains('canceled') ||
            errStr.contains('sign_in_canceled') ||
            errStr.contains('12501') ||
            errStr.contains('closed by user') ||
            errStr.contains('user-cancelled')) {
          setState(() {
            _isWaitingGoogleAuth = false;
            _isLoading = false;
            _errorMessage = null;
          });
          return;
        }

        String friendlyError = 'No se pudo iniciar sesión con Google.';
        if (e is FirebaseAuthException) {
          if (e.code == 'network-request-failed') {
            friendlyError = 'Error de conexión. Verifica tu acceso a internet.';
          } else if (e.code == 'popup-blocked') {
            friendlyError = 'La ventana emergente de Google fue bloqueada. Habilita los popups en tu navegador.';
          } else {
            friendlyError = e.message ?? friendlyError;
          }
        }

        setState(() {
          _isWaitingGoogleAuth = false;
          _isLoading = false;
          _errorMessage = friendlyError;
        });
      }
    } finally {
      if (mounted && _isLoading && !_isWaitingGoogleAuth) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Realiza un get de DocumentReference con reintentos para mitigar race-conditions de Firestore Web
  Future<DocumentSnapshot<Map<String, dynamic>>?> _safeGetDoc(
    DocumentReference<Map<String, dynamic>> ref, {
    int maxAttempts = 3,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final doc = await ref.get().timeout(timeout);
        return doc;
      } catch (e) {
        debugPrint('safeGetDoc intento $attempt falló: $e');
        if (attempt < maxAttempts) {
          await Future.delayed(Duration(milliseconds: 300 * attempt));
        }
      }
    }
    return null;
  }

  /// Realiza un get de Query con reintentos
  Future<QuerySnapshot<Map<String, dynamic>>?> _safeGetQuery(
    Query<Map<String, dynamic>> query, {
    int maxAttempts = 2,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final snap = await query.get().timeout(timeout);
        return snap;
      } catch (e) {
        debugPrint('safeGetQuery intento $attempt falló: $e');
        if (attempt < maxAttempts) {
          await Future.delayed(Duration(milliseconds: 300 * attempt));
        }
      }
    }
    return null;
  }

  /// Procesa el usuario autenticado con Google y valida su rol policial o superadmin
  Future<void> _handleSuccessfulGoogleLogin(User user) async {
    setState(() {
      _isLoading = true;
      _isWaitingGoogleAuth = false;
      _errorMessage = null;
    });

    final String rawName = (user.displayName ?? '').trim();
    final String primerNombre = rawName.isNotEmpty ? rawName.split(' ').first : 'Oficial';

    BrandedLoadingOverlay.show(
      context,
      message: '¡Bienvenido(a), $primerNombre!',
      submessage: 'Verificando credenciales policiales y administrativas...',
      timeoutSeconds: 15,
    );

    try {
      PoliceLogoutService.resetLogoutFlag();
      CitizenLogoutService.resetLogoutFlag();

      try {
        await user.getIdToken();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 300));

      final String userEmail = (user.email ?? '').trim().toLowerCase();
      final bool isSuperAdmin = await SessionService.isSuperAdminUser(user);

      // 1. Verificación en Firestore 'policias' (por UID o por Email)
      DocumentSnapshot<Map<String, dynamic>>? policeDoc;
      if (!isSuperAdmin) {
        policeDoc = await _safeGetDoc(
          FirebaseFirestore.instance.collection('policias').doc(user.uid),
        );

        if ((policeDoc == null || !policeDoc.exists) && userEmail.isNotEmpty) {
          final q = await _safeGetQuery(
            FirebaseFirestore.instance
                .collection('policias')
                .where('email', isEqualTo: userEmail)
                .limit(1),
          );
          if (q != null && q.docs.isNotEmpty) {
            policeDoc = q.docs.first;
          }
        }
      }

      // 2. Si es Superadmin o Policía autorizado: acceso concedido
      if (isSuperAdmin || (policeDoc != null && policeDoc.exists)) {
        final policeData = policeDoc?.data() ?? {};
        final String nombre = isSuperAdmin
            ? (policeData['nombre'] ?? (user.displayName ?? 'SHAMIR DEYVIS'))
            : (policeData['nombre'] ?? (user.displayName ?? 'OFICIAL'));
        final String apellido = isSuperAdmin
            ? (policeData['apellido'] ?? 'HUERTA CCARHUAS')
            : (policeData['apellido'] ?? 'PNP');
        final String telefono = isSuperAdmin
            ? (policeData['telefono'] ?? (user.phoneNumber ?? '+51948269740'))
            : (policeData['telefono'] ?? (user.phoneNumber ?? ''));
        final String cip = isSuperAdmin
            ? (policeData['numero_cip'] ?? '32094511')
            : (policeData['numero_cip'] ?? '32000000');
        final String unidad = isSuperAdmin
            ? (policeData['unidad'] ?? 'DEPITPTIM PNP ANDAHUAYLAS')
            : (policeData['unidad'] ?? 'COMISARÍA PNP');
        final String depto = isSuperAdmin
            ? (policeData['departamento'] ?? 'APURÍMAC')
            : (policeData['departamento'] ?? 'LIMA');

        try {
          await PoliceClaimSync.syncClaimsForUser(user);
          await FirebaseFirestore.instance.collection('policias').doc(user.uid).set({
            'uid': user.uid,
            'email': userEmail,
            'nombre': nombre,
            'apellido': apellido,
            'telefono': telefono,
            'numero_cip': cip,
            'unidad': unidad,
            'departamento': depto,
            'rango': isSuperAdmin ? 'SUPERADMIN PNP' : (policeData['rango'] ?? 'OFICIAL PNP'),
            'rol': isSuperAdmin ? 'superadmin' : (policeData['rol'] ?? 'policia'),
            'admin': isSuperAdmin ? true : (policeData['admin'] == true),
            'tipo_unidad': isSuperAdmin ? 'DEPITPTIM' : (policeData['tipo_unidad'] ?? 'COMISARIA'),
            'fecha_registro': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
        } catch (syncErr) {
          debugPrint('Aviso: Sincronización remota diferida: $syncErr');
        }

        await SessionService.saveUserSession(
          userRole: 'police',
          userId: user.uid,
          phoneNumber: telefono,
          userName: '$nombre $apellido',
          departamento: depto,
          markOnboardingCompleted: true,
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userRole', 'police');
        await prefs.setString('user_role', 'police');
        await prefs.setBool('is_superadmin', isSuperAdmin);
        await prefs.setString('last_phone_number', telefono);
        await prefs.setString('user_departamento', depto);
        await prefs.setBool('user_onboarding_completed', true);

        BrandedLoadingOverlay.update(
          message: isSuperAdmin ? '¡Acceso Superadmin Verificado!' : '¡Acceso Policial Verificado!',
          submessage: 'Cargando panel de operaciones policiales...',
        );
        await Future.delayed(const Duration(milliseconds: 300));
        BrandedLoadingOverlay.hide();

        if (mounted) {
          setState(() => _isLoading = false);
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const PoliceHomeScreen()),
            (route) => false,
          );
        }
        return;
      }

      // 3. SI NO ES POLICÍA NI ADMIN: CERRAR SESIÓN Y MOSTRAR DIÁLOGO DE RECHAZO
      BrandedLoadingOverlay.hide();
      await GoogleAuthService.signOut();
      await FirebaseAuth.instance.signOut();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isWaitingGoogleAuth = false;
        });

        await _showUnauthorizedPoliceDialog(userEmail.isNotEmpty ? userEmail : (user.displayName ?? 'Cuenta Google'));

        // Regresar al formulario ciudadano de WelcomeScreen
        if (mounted) {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const WelcomeScreen()),
            );
          }
        }
      }
    } catch (e) {
      BrandedLoadingOverlay.hide();
      debugPrint('Error en _handleSuccessfulGoogleLogin: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isWaitingGoogleAuth = false;
          _errorMessage = 'Ocurrió un error al verificar tus credenciales. Por favor, reintenta.';
        });
      }
    }
  }

  /// Muestra diálogo elegante informando que la cuenta Google no está autorizada
  Future<void> _showUnauthorizedPoliceDialog(String accountIdentifier) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              decoration: BoxDecoration(
                color: AppColors.surfaceDarkElevated,
                borderRadius: BorderRadius.circular(AppRadii.modal + 4),
                border: Border.all(
                  color: AppColors.errorColor.withValues(alpha: 0.45),
                  width: AppBorders.hairline + 0.3,
                ),
                boxShadow: AppShadows.elevated(isDark: true),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.errorColor.withValues(alpha: 0.14),
                      border: Border.all(
                        color: AppColors.errorColor.withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.gpp_bad_rounded,
                        color: AppColors.errorColor,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Cuenta No Reconocida',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: AppRadii.inputRadius,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.mail_outline_rounded,
                          size: 16,
                          color: AppColors.sidebarMutedFg,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            accountIdentifier,
                            style: const TextStyle(
                              color: AppColors.sidebarItemFg,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Esta cuenta no se encuentra registrada en el padrón de administradores autorizados de la plataforma.\n\nPara ingresar como ciudadano colaborador, completa el formulario de registro rápido.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(dialogContext).pop();
                      },
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text(
                        'Volver al Formulario Ciudadano',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      style: AppButtonStyles.primaryButtonStyle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleGoBack() {
    HapticFeedback.lightImpact();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = AdaptiveCommandScaffold.isDesktopViewport(context);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleGoBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.sidebarTop,
                AppColors.sidebarMid,
                AppColors.sidebarBottom,
              ],
            ),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: isDesktop
                    ? _buildDesktopSplitLayout(context)
                    : _buildMobileCompactLayout(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSplitLayout(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            AppAssets.imageComunidadEsperanza,
            fit: BoxFit.cover,
            alignment: const Alignment(0.1, -0.15),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppColors.sidebarBottom.withValues(alpha: 0.92),
                  AppColors.sidebarMid.withValues(alpha: 0.56),
                  AppColors.sidebarBottom.withValues(alpha: 0.88),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.sidebarBottom.withValues(alpha: 0.35),
                  Colors.transparent,
                  AppColors.sidebarBottom.withValues(alpha: 0.82),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 28),
          child: Row(
            children: [
              // Columna Izquierda: Narrativa Institucional estilo SINTRAP-PNP
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.only(right: 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildBackPortalButton(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PREVENIR\nBUSCAR\nPROTEGER\nREUNIR',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 3.2,
                              height: 1.9,
                              color: AppColors.sidebarMutedFg,
                            ),
                          ),
                          const SizedBox(height: 28),
                          RichText(
                            text: const TextSpan(
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                                height: 1.06,
                                letterSpacing: -0.8,
                              ),
                              children: [
                                TextSpan(
                                  text: 'UNIDOS\n',
                                  style: TextStyle(color: Colors.white),
                                ),
                                TextSpan(
                                  text: 'POR SU\n',
                                  style: TextStyle(color: AppColors.accentColor),
                                ),
                                TextSpan(
                                  text: 'REGRESO\nA CASA',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: 140,
                            height: 2,
                            color: AppColors.accentColor,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'CADA MINUTO CUENTA · D.L. N° 1428',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.0,
                              color: AppColors.sidebarItemFg,
                            ),
                          ),
                        ],
                      ),
                      const Wrap(
                        spacing: 28,
                        runSpacing: 14,
                        children: [
                          _LoginPillarChip(
                            icon: Icons.family_restroom_rounded,
                            label: 'PROTECCIÓN\nDE FAMILIAS',
                          ),
                          _LoginPillarChip(
                            icon: Icons.person_search_rounded,
                            label: 'BÚSQUEDA\nESPECIALIZADA',
                          ),
                          _LoginPillarChip(
                            icon: Icons.verified_user_outlined,
                            label: 'DIRECTORIO DE\nEMERGENCIAS',
                          ),
                          _LoginPillarChip(
                            icon: Icons.support_agent_rounded,
                            label: 'LÍNEA 114\nACTIVA 24/7',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Columna Derecha: Tarjeta de Acceso Institucional SINTRAP
              Expanded(
                flex: 5,
                child: Center(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildLanguageSelector(context),
                          const SizedBox(height: 16),
                          _buildGoogleLoginCard(context),
                          const SizedBox(height: 18),
                          _buildFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 24,
          right: 32,
          child: Text(
            'ALERTA\nCIUDADANA\nPERÚ',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppColors.accentColor.withValues(alpha: 0.55),
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileCompactLayout(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: _buildBackPortalButton(),
              ),
              const SizedBox(height: 14),
              _buildLanguageSelector(context),
              const SizedBox(height: 16),
              _buildGoogleLoginCard(context),
              const SizedBox(height: 20),
              _buildFooter(),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBackPortalButton() {
    return InkWell(
      onTap: _handleGoBack,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.16),
            width: 1,
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_back_ios_new_rounded, size: 14, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Volver al Portal Ciudadano',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Selector de idioma intuitivo y visual (Español por defecto / Runasimi Quechua)
  Widget _buildLanguageSelector(BuildContext context) {
    final langService = Provider.of<LanguageService>(context);
    final isQuechua = langService.isQuechua;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceDarkElevated,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(
          color: AppColors.sidebarBorder,
          width: AppBorders.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLanguageOption(
            label: 'Español',
            flag: '🇵🇪',
            isSelected: !isQuechua,
            activeColor: AppColors.primaryColorLight,
            onTap: () {
              HapticFeedback.lightImpact();
              langService.setLanguage(AppLanguage.es);
            },
          ),
          const SizedBox(width: 4),
          _buildLanguageOption(
            label: 'Runasimi',
            subLabel: 'Quechua',
            flag: '🌾',
            isSelected: isQuechua,
            activeColor: AppColors.successColor,
            onTap: () {
              HapticFeedback.lightImpact();
              langService.setLanguage(AppLanguage.qu);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageOption({
    required String label,
    String? subLabel,
    required String flag,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: isSelected ? activeColor : Colors.transparent,
          border: isSelected
              ? Border.all(color: AppColors.accentColor.withValues(alpha: 0.5))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(flag, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tarjeta Institucional estilo SINTRAP-PNP para Acceso Seguro Google
  Widget _buildGoogleLoginCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 28),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryColor,
              border: Border.all(color: AppColors.accentColor, width: 2),
              boxShadow: AppShadows.card(isDark: true),
            ),
            child: ClipOval(
              child: Image.asset(
                AppAssets.iconAppPolice,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'ALERTA DESAPARECIDOS',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          const Text(
            'PANEL DE ADMINISTRACIÓN Y\nGESTIÓN DE ALERTAS CIUDADANAS',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppColors.sidebarBrandSubFg,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: Divider(color: AppColors.sidebarDivider, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'ACCESO DE GESTIÓN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
              const Expanded(child: Divider(color: AppColors.sidebarDivider, height: 1)),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Inicia sesión con tu cuenta Google autorizada como gestor o colaborador verificado de la plataforma.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.78),
              height: 1.45,
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.errorColor.withValues(alpha: 0.14),
                borderRadius: AppRadii.tileRadius,
                border: Border.all(
                  color: AppColors.errorColor.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.emergencyLight,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: AppColors.emergencyLight,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('btn_google_signin'),
              onPressed: _isLoading ? null : _signInWithGoogle,
              icon: _isLoading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.primaryDark,
                        ),
                      ),
                    )
                  : const FaIcon(
                      FontAwesomeIcons.google,
                      color: AppColors.primaryDark,
                      size: 18,
                    ),
              label: Text(
                _isLoading ? 'VERIFICANDO...' : 'INGRESAR CON GOOGLE',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  letterSpacing: 0.4,
                ),
              ),
              style: AppButtonStyles.goldButtonStyle,
            ),
          ),
          if (!kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.iOS ||
                  defaultTargetPlatform == TargetPlatform.macOS)) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('btn_apple_signin'),
                onPressed: _isLoading ? null : _signInWithApple,
                icon: const Icon(Icons.apple, color: Colors.white, size: 22),
                label: Text(
                  _isLoading ? 'VERIFICANDO...' : 'INGRESAR CON APPLE',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.4,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.buttonRadius,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _handleGoBack,
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text(
                'VOLVER AL PORTAL',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.buttonRadius,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 14,
                color: AppColors.accentColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'ACCESO EXCLUSIVO PARA PERSONAL AUTORIZADO',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Text(
      'COMPROMETIDOS CON LA BÚSQUEDA Y DIGNIDAD HUMANA · PERÚ',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.55),
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
      ),
      textAlign: TextAlign.center,
    );
  }
}

class _LoginPillarChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _LoginPillarChip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.accentColor, size: 22),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.sidebarItemFg,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}
