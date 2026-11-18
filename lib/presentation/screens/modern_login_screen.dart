import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../services/session_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/logout_service.dart';
import '../../common/styles/app_colors.dart';
import 'package:provider/provider.dart';
import '../../services/language_service.dart';
import '../police/screens/police_home_screen.dart';
import '../common/widgets/branded_loading_dialog.dart';
import 'welcome_screen.dart';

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
      final bool isSuperAdmin = userEmail == 'shamirdhc2022@gmail.com';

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
            'admin': true,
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
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFFEF4444).withOpacity(0.4),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.55),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: const Color(0xFFEF4444).withOpacity(0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 0),
                  ),
                ],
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
                      color: const Color(0xFFEF4444).withOpacity(0.12),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withOpacity(0.4),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.gpp_bad_rounded,
                        color: Color(0xFFEF4444),
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Cuenta No Reconocida',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.12),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.mail_outline_rounded, size: 16, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            accountIdentifier,
                            style: const TextStyle(
                              color: Color(0xFFE2E8F0),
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
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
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
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleGoBack();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF080D1A),
        body: Stack(
          children: [
            // Fondo con degradado táctico institucional
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: AppColors.policeHeroGradient,
              ),
            ),

            // Esferas de luz ambiental (Efecto Glassmorphism Luminous)
            Positioned(
              top: -60,
              right: -50,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00E5FF).withOpacity(0.12),
                ),
              ),
            ),
            Positioned(
              bottom: 120,
              left: -70,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentColor.withOpacity(0.08),
                ),
              ),
            ),

            // Filtro blur para el fondo ambiental
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 45, sigmaY: 45),
                child: const SizedBox.expand(),
              ),
            ),

            // Contenido principal
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Botón Volver Atrás prominente
                            Align(
                              alignment: Alignment.centerLeft,
                              child: InkWell(
                                onTap: _handleGoBack,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.18),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const [
                                      Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: Colors.white),
                                      SizedBox(width: 8),
                                      Text(
                                        'Volver al Formulario',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 18),

                            // Header institucional
                            _buildHeader(context),

                            const SizedBox(height: 20),

                            // Selector visual bilingüe: Español (por defecto) o Runasimi
                            _buildLanguageSelector(context),

                            const SizedBox(height: 16),

                            // Tarjeta Principal Glassmorphic: Solo Google Sign-In Institucional
                            _buildGoogleLoginCard(context),

                            const SizedBox(height: 28),

                            // Footer oficial
                            _buildFooter(),

                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withOpacity(0.22),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLanguageOption(
            label: 'Español',
            flag: '🇵🇪',
            isSelected: !isQuechua,
            activeColor: const Color(0xFF0284C7),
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
            activeColor: const Color(0xFF10B981),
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
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: isSelected ? activeColor : Colors.transparent,
          border: isSelected
              ? Border.all(color: Colors.white.withOpacity(0.35), width: 1.2)
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withOpacity(0.45),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(flag, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.25),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.admin_panel_settings_rounded, size: 16, color: Color(0xFF38BDF8)),
              SizedBox(width: 8),
              Text(
                'PANEL ADMINISTRATIVO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        Hero(
          tag: 'app_logo',
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF38BDF8).withOpacity(0.40),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Image.asset(
              'assets/icons/icon_police.png',
              height: 52,
            ),
          ),
        ),

        const SizedBox(height: 14),

        const Text(
          'ACCESO DE GESTIÓN',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Coordinación de Alertas y Búsqueda de Personas',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withOpacity(0.75),
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  /// Tarjeta Glassmorphic Exclusiva para Acceso Seguro Google Institucional
  Widget _buildGoogleLoginCard(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF13233A).withOpacity(0.88),
                const Color(0xFF0A1424).withOpacity(0.95),
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: const Color(0xFF38BDF8).withOpacity(0.25),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 36,
                spreadRadius: 0,
                offset: const Offset(0, 16),
              ),
              BoxShadow(
                color: const Color(0xFF00E5FF).withOpacity(0.08),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 0),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Badge de seguridad institucional
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withOpacity(0.45),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.shield_rounded,
                      color: Color(0xFF38BDF8),
                      size: 14,
                    ),
                    SizedBox(width: 7),
                    Text(
                      'USO EXCLUSIVO ADMINISTRADOR',
                      style: TextStyle(
                        color: Color(0xFF38BDF8),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              const Text(
                'Identificación de Administrador',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Inicia sesión con tu cuenta de correo Google autorizada como administrador. El sistema reconocerá automáticamente tus permisos de gestión.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withOpacity(0.75),
                  height: 1.45,
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withOpacity(0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: Color(0xFFEF4444), size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Botón Principal Google
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.32),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('btn_google_signin'),
                    onPressed: _isLoading ? null : _signInWithGoogle,
                    icon: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0F172A)),
                            ),
                          )
                        : const FaIcon(
                            FontAwesomeIcons.google,
                            color: Color(0xFFEA4335),
                            size: 20,
                          ),
                    label: Text(
                      _isLoading
                          ? 'Verificando con Google...'
                          : 'Ingresar con Google',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        letterSpacing: 0.2,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // Pie de seguridad
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 13,
                    color: Colors.white.withOpacity(0.50),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Acceso seguro cifrado TLS 1.3 • Auditoría de Accesos',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withOpacity(0.50),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Column(
      children: [
        Text(
          'Plataforma de Búsqueda y Localización de Personas',
          style: TextStyle(
            color: Colors.white.withOpacity(0.85),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          'Red Ciudadana Colaborativa • Perú',
          style: TextStyle(
            color: Colors.white.withOpacity(0.60),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
