import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../common/styles/styles.dart';
import 'fcm_notification_service.dart';
import 'gps_location_service.dart';
import 'session_service.dart';
import '../presentation/citizen/screens/citizen_home_screen.dart';
import '../presentation/screens/welcome_screen.dart';

/// Servicio oficial para el "Modo Explorador" (Visitante / Sin Persistencia de Sesión).
/// Permite que cualquier ciudadano explore la plataforma (casos de desaparecidos,
/// personas ubicadas, comisarías, directorio CEM, guías y números de emergencia)
/// de manera inmediata sin necesidad de registrar datos en el formulario.
/// 
/// CONTRATO DE PERSISTENCIA:
/// No guarda sesión permanente; cada vez que el usuario cierre y reabra la aplicación,
/// el sistema le volverá a presentar la pantalla de bienvenida / formulario de registro.
class SpectatorModeService {
  static bool _isSpectator = false;
  static bool get isSpectator => _isSpectator;

  static final ValueNotifier<bool> spectatorNotifier = ValueNotifier<bool>(false);

  /// Inicializa el estado persistido de modo espectador
  static Future<bool> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isSpectator = prefs.getBool('is_spectator_mode') ?? false;
      spectatorNotifier.value = _isSpectator;
      return _isSpectator;
    } catch (_) {
      _isSpectator = false;
      spectatorNotifier.value = false;
      return false;
    }
  }

  /// Ingresa al Modo Explorador y navega a CitizenHomeScreen SIN persistir sesión
  static Future<void> enterSpectatorMode(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_spectator_mode', true);
      // REQUERIMIENTO DEL USUARIO: Sin persistencia de sesión.
      // Al reiniciar o recargar la app, el usuario volverá al formulario de registro.
      await prefs.remove('user_onboarding_completed');
      await prefs.setBool('user_onboarding_completed', false);
      await prefs.setString('userRole', 'citizen');
      await prefs.setString('user_role', 'citizen');
      await prefs.setBool('is_superadmin', false);
      await prefs.remove('is_superadmin');
      await prefs.setString('user_name', 'Modo Explorador');

      // Autenticación anónima silenciosa si no hay sesión para habilitar lecturas en Firestore
      try {
        if (FirebaseAuth.instance.currentUser == null) {
          await FirebaseAuth.instance.signInAnonymously().timeout(const Duration(seconds: 4));
        }
      } catch (_) {}

      // Intentar obtener ubicación GPS de forma no bloqueante para alcance local si está disponible
      String dept = 'TODOS';
      String prov = '';
      try {
        final loc = await GpsLocationService.getCurrentLocation(requestPermission: false);
        if (loc != null &&
            loc.departamento.isNotEmpty &&
            loc.departamento != 'TODOS' &&
            loc.departamento != 'TODAS') {
          dept = loc.departamento;
          prov = loc.provincia;
        }
      } catch (_) {}

      await prefs.setString('user_departamento', dept);
      await prefs.setString('user_provincia', prov);

      // Guardar sesión en memoria de SessionService SIN marcar onboarding completado
      final currentUid = FirebaseAuth.instance.currentUser?.uid ?? 'explorer_${DateTime.now().millisecondsSinceEpoch}';
      await SessionService.saveUserSession(
        userRole: 'citizen',
        userId: currentUid,
        phoneNumber: '',
        userName: 'Modo Explorador',
        departamento: dept,
        provincia: prov,
        markOnboardingCompleted: false, // NO persistir onboarding
      );
      FCMNotificationService().syncCurrentSessionAndPreferences();

      _isSpectator = true;
      spectatorNotifier.value = true;

      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const CitizenHomeScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('⚠️ [SPECTATOR] Error al entrar en modo explorador: $e');
    }
  }

  /// Sale del Modo Explorador y regresa a la Pantalla de Bienvenida
  static Future<void> exitSpectatorMode(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('is_spectator_mode');
      await prefs.remove('user_onboarding_completed');
      await SessionService.clearUserSession();

      _isSpectator = false;
      spectatorNotifier.value = false;

      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('⚠️ [SPECTATOR] Error al salir de modo explorador: $e');
    }
  }

  /// Dirige al usuario a registrar sus datos en la pantalla de bienvenida
  static void promptLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
    );
  }

  /// Muestra modal institucional moderno explicando la limitación del explorador
  static void showLimitationModal(
    BuildContext context, {
    String? title,
    String? message,
    String? actionTitle,
    String? description,
    String actionLabel = 'Registrar mis datos (1 minuto)',
  }) {
    final effectiveTitle = actionTitle ?? title ?? 'Identificación Requerida';
    final effectiveMessage = description ??
        message ??
        'Para aportar pistas o colaborar con información sobre personas desaparecidas, es necesario identificarse con su cuenta Google para garantizar la veracidad del reporte.';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, 28),
        decoration: const BoxDecoration(
          color: AppColors.sidebarTop,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          border: Border(
            top: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra superior de arrastre
              Container(
                width: 44,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.goldSoftBorder,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),

              // Ícono insignia con halo de seguridad
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.loginGoldButtonGradient,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.obsidianNavy,
                  size: 34,
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Badge institucional
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const Text(
                  'MODO EXPLORADOR • FUNCIÓN PROTEGIDA',
                  style: TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Título
              Text(
                effectiveTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),

              const SizedBox(height: 10),

              // Mensaje explicativo
              Text(
                effectiveMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.sidebarItemFg,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // Botón 1: Iniciar Sesión con Google
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    promptLogin(context);
                  },
                  icon: const Icon(Icons.login_rounded, size: 20),
                  label: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: AppButtonStyles.goldButtonStyle,
                ),
              ),

              const SizedBox(height: 10),

              // Botón 2: Llamar gratis a Línea 114 PNP (alternativa directa inmediata)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final Uri url = Uri(scheme: 'tel', path: '114');
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url);
                    }
                  },
                  icon: const Icon(
                    Icons.phone_in_talk,
                    size: 18,
                    color: AppColors.successColor,
                  ),
                  label: const Text(
                    'Llamar gratis a Línea 114 PNP',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.goldLight,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: AppColors.successColor.withValues(alpha: 0.45),
                      width: AppBorders.hairline,
                    ),
                    backgroundColor: AppColors.successColor.withValues(alpha: 0.14),
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.heroRadius,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.xs),

              // Botón 3: Cancelar / Seguir explorando
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Seguir explorando',
                  style: TextStyle(
                    color: AppColors.sidebarMutedFg,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
