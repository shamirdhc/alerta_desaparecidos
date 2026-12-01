import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../common/styles/styles.dart';

import 'pwa_install/pwa_install_stub.dart'
    if (dart.library.js_interop) 'pwa_install/pwa_install_web.dart';

class PwaInstallService {
  static const String _prefDismissedKey = 'pwa_auto_prompt_dismissed_at';

  /// URL oficial de descarga del APK nativo firmado para Android (GCS público directo de alta velocidad)
  static const String officialApkUrl =
      'https://storage.googleapis.com/alerta-desaparecidos-pnp.firebasestorage.app/apks/alerta_desaparecidos_oficial.apk';

  /// Descarga directamente el paquete de instalación APK en Android
  static Future<void> downloadApk() async {
    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.parse('$officialApkUrl?t=$ts');
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('⚠️ [PWA] Error iniciando descarga de APK: $e');
    }
  }

  /// Retorna true si la plataforma actual es Web
  static bool get isWebPlatform => kIsWeb;

  /// Retorna true si la aplicación ya está corriendo instalada (Standalone / PWA instalada)
  static bool get isAppInstalled {
    if (!kIsWeb) return true;
    return platformIsPWAInstalled();
  }

  /// Retorna true si el navegador tiene listo el evento nativo `beforeinstallprompt`
  static bool get canPromptInstall {
    if (!kIsWeb) return false;
    return platformCanPromptPWAInstall();
  }

  /// Retorna true si el usuario está en Safari iOS (iPhone / iPad)
  static bool get isIOS {
    if (!kIsWeb) return false;
    return platformIsIOSDevice();
  }

  /// Retorna true si se debe mostrar la opción de instalar
  static bool get isInstallOptionAvailable => kIsWeb && !isAppInstalled;

  /// Verifica y muestra el banner emergente automático si estamos en Web y no está instalada
  static Future<void> checkAndShowAutoInstallPrompt(
    BuildContext context, {
    Duration delay = const Duration(seconds: 3),
  }) async {
    // UX de Emergencia: Deshabilitado el prompt emergente automático al inicio
    // para nunca bloquear u oscurecer las alertas ciudadanas críticas.
    return;
  }

  /// Despliega el banner emergente automático e interactivo
  static void showAutoInstallBanner(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.obsidianNavy.withValues(alpha: 0.55),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, AppSpacing.lg),
            child: Container(
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                borderRadius: AppRadii.modalRadius,
                border: Border.all(
                  color: AppColors.goldSoftBorder,
                  width: AppBorders.hairline,
                ),
                boxShadow: AppShadows.hero(isDark: isDark),
              ),
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Barra de arrastre superior
                  Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: sem.textMuted.withValues(alpha: 0.4),
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Badge institucional
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: sem.actionSoftBg,
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: AppColors.goldSoftBorder,
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          color: sem.brandNavy,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'PLATAFORMA CIUDADANA • INSTALACIÓN EN 1 TOQUE',
                          style: TextStyle(
                            color: sem.brandNavy,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Ícono de la app y títulos
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.goldSoftBorder, width: 1.5),
                          boxShadow: AppShadows.card(isDark: false),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icons/icon_police.png',
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.shield_rounded,
                              color: AppColors.goldLight,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿Instalar Alerta Desaparecidos?',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: sem.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Úsala a pantalla completa desde tu pantalla de inicio, sin barra del navegador y con alertas inmediatas.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: sem.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 3 Beneficios rápidos en horizontal
                  Row(
                    children: [
                      _buildQuickBenefit(sem, Icons.flash_on_rounded, 'Sin descargas'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildQuickBenefit(sem, Icons.fullscreen_rounded, 'Pantalla completa'),
                      const SizedBox(width: AppSpacing.xs),
                      _buildQuickBenefit(sem, Icons.notifications_active_rounded, 'Alertas en vivo'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Opción 1: Botón de instalación PWA Web (1 Toque)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await promptOrGuideInstall(context);
                      },
                      icon: const Icon(Icons.install_mobile_rounded, size: 20),
                      label: const Text(
                        'Instalar App Web (1 Toque)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                      style: AppButtonStyles.primaryButtonStyle,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Opción 2: Botón de descarga de APK directo (SOLO para Android - nunca en iOS)
                  if (!isIOS) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          downloadApk();
                        },
                        icon: Icon(
                          Icons.android_rounded,
                          color: sem.foundEmerald,
                          size: 20,
                        ),
                        label: Text(
                          'Descargar APK para Android (Garantizado)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: sem.foundEmerald,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: sem.foundEmerald, width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.heroRadius,
                          ),
                          backgroundColor: sem.foundEmerald.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Nota informativa Android
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                      child: Text(
                        'Si tu teléfono (Xiaomi, Redmi, Samsung) no muestra el ícono tras presionar instalar, la opción "Descargar APK" instalará la app nativa de inmediato en tu celular.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: sem.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ] else ...[
                    // En iOS (iPhone / iPad), mostrar nota institucional adaptada a Safari
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.heroRadius,
                        border: Border.all(color: sem.borderHairline),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.apple, color: sem.actionPrimary, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'En iPhone y iPad se agrega directamente a tu pantalla de inicio desde Safari con 1 toque.',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.3,
                                color: sem.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],

                  // Botón descartar
                  TextButton(
                    onPressed: () async {
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt(_prefDismissedKey, DateTime.now().millisecondsSinceEpoch);
                      } catch (_) {}
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(
                      'Ahora no',
                      style: TextStyle(
                        color: sem.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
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

  static Widget _buildQuickBenefit(
    AppSemanticTheme sem,
    IconData icon,
    String text,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: 6),
        decoration: BoxDecoration(
          color: sem.surfaceSubtle,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(color: sem.borderHairline),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: sem.actionPrimary),
            const SizedBox(height: 3),
            Text(
              text,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: sem.textSecondary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  /// Dispara la instalación nativa o despliega la guía paso a paso
  static Future<void> promptOrGuideInstall(BuildContext context) async {
    final sem = context.semantic;
    if (!kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Ya te encuentras en la aplicación instalada.'),
          backgroundColor: sem.foundEmerald,
        ),
      );
      return;
    }

    if (isAppInstalled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white),
              SizedBox(width: 10),
              Expanded(child: Text('¡La aplicación ya está instalada en tu dispositivo!')),
            ],
          ),
          backgroundColor: sem.foundEmerald,
        ),
      );
      return;
    }

    // Si el navegador soporta el diálogo oficial directo (Android/Chrome/Edge)
    if (canPromptInstall) {
      final success = await platformTriggerPWAInstallPrompt();
      if (success && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Solicitud de instalación enviada a tu dispositivo.',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Text(
                  isIOS
                      ? 'Confirma la instalación para tener el ícono en tu iPhone / iPad.'
                      : 'El ícono aparecerá en tu teléfono en breve. Si no aparece, puedes descargar el APK directo.',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ],
            ),
            action: isIOS
                ? null
                : SnackBarAction(
                    label: 'Bajar APK',
                    textColor: AppColors.goldLight,
                    onPressed: downloadApk,
                  ),
            backgroundColor: AppColors.sidebarTop,
          ),
        );
        return;
      }
    }

    // Si no está disponible el diálogo nativo directo o es iOS, mostrar guía interactiva
    if (context.mounted) {
      showInstallGuideModal(context);
    }
  }

  /// Muestra una guía modal visual adaptada al dispositivo (iOS Safari, Android o Computadora)
  static void showInstallGuideModal(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;
    final isIosDevice = isIOS;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.modal),
            ),
            border: Border.all(color: AppColors.goldSoftBorder),
            boxShadow: AppShadows.hero(isDark: isDark),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra de arrastre superior
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: sem.textMuted.withValues(alpha: 0.4),
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Cabecera con ícono de la app
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.goldSoftBorder, width: 1.5),
                      boxShadow: AppShadows.card(isDark: false),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/icons/icon_police.png',
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.shield_rounded,
                          color: AppColors.goldLight,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Instalar Aplicativo',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: sem.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Alerta Desaparecidos Perú',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: sem.brandNavy,
                          ),
                        ),
                        Text(
                          'Versión Web Progresiva (PWA)',
                          style: TextStyle(
                            fontSize: 12,
                            color: sem.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Beneficios rápidos
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: AppRadii.heroRadius,
                  border: Border.all(color: sem.borderHairline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildFeatureItem(sem, Icons.touch_app_rounded, 'Sin descargas'),
                    _buildFeatureDivider(sem),
                    _buildFeatureItem(sem, Icons.fullscreen_rounded, 'Pantalla completa'),
                    _buildFeatureDivider(sem),
                    _buildFeatureItem(sem, Icons.bolt_rounded, 'Ultra rápido'),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Instrucciones específicas por sistema
              if (isIosDevice) ...[
                _buildStepItem(
                  sem: sem,
                  step: '1',
                  title: 'Toca el botón Compartir',
                  subtitle: 'En la barra inferior de Safari, pulsa el ícono de compartir (un recuadro con flecha hacia arriba).',
                  icon: Icons.ios_share_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildStepItem(
                  sem: sem,
                  step: '2',
                  title: 'Selecciona "Agregar a pantalla de inicio"',
                  subtitle: 'Desplázate hacia abajo en el menú y selecciona "Agregar a pantalla de inicio" (o "Add to Home Screen").',
                  icon: Icons.add_box_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildStepItem(
                  sem: sem,
                  step: '3',
                  title: 'Confirma pulsando "Agregar"',
                  subtitle: 'Arriba a la derecha, pulsa "Agregar". El ícono aparecerá en tu iPhone/iPad.',
                  icon: Icons.check_circle_outline_rounded,
                ),
              ] else ...[
                _buildStepItem(
                  sem: sem,
                  step: '1',
                  title: 'Abre el menú del navegador',
                  subtitle: 'Toca los tres puntos en la parte superior derecha de tu navegador Chrome / Edge.',
                  icon: Icons.more_vert_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildStepItem(
                  sem: sem,
                  step: '2',
                  title: 'Selecciona "Instalar aplicación"',
                  subtitle: 'Elige la opción "Instalar aplicación" o "Agregar a la pantalla principal".',
                  icon: Icons.download_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildStepItem(
                  sem: sem,
                  step: '3',
                  title: 'Listo para usar',
                  subtitle: 'Se creará el acceso directo en tu pantalla principal.',
                  icon: Icons.verified_rounded,
                ),
              ],

              // Tarjeta de Descarga Directa APK para Android (100% garantizado)
              if (!isIosDevice) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: sem.foundEmerald.withValues(alpha: 0.08),
                    borderRadius: AppRadii.heroRadius,
                    border: Border.all(
                      color: sem.foundEmerald.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.android_rounded,
                            color: sem.foundEmerald,
                            size: 22,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              '¿No aparece el ícono? Descarga el APK Directo',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: sem.foundEmerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'En celulares Xiaomi, Redmi, POCO o Samsung, el sistema a veces bloquea los accesos web. El instalador APK se colocará de inmediato en tu cajón de aplicaciones.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: sem.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            downloadApk();
                          },
                          icon: const Icon(Icons.download_rounded, color: Colors.white, size: 18),
                          label: const Text(
                            'Descargar APK para Android',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: sem.foundEmerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: AppRadii.tileRadius),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.xl),

              // Botón de acción principal
              if (canPromptInstall)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await promptOrGuideInstall(context);
                    },
                    icon: const Icon(Icons.install_mobile_rounded, size: 20),
                    label: const Text(
                      'Instalar Ahora',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: AppButtonStyles.primaryButtonStyle,
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                    child: Text(
                      'Entendido',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: sem.textPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static Widget _buildFeatureItem(
    AppSemanticTheme sem,
    IconData icon,
    String text,
  ) {
    return Column(
      children: [
        Icon(icon, size: 20, color: sem.actionPrimary),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: sem.textSecondary,
          ),
        ),
      ],
    );
  }

  static Widget _buildFeatureDivider(AppSemanticTheme sem) {
    return Container(
      width: 1,
      height: 24,
      color: sem.borderHairline,
    );
  }

  static Widget _buildStepItem({
    required AppSemanticTheme sem,
    required String step,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: sem.actionSoftBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: sem.actionPrimary,
              width: AppBorders.focus,
            ),
          ),
          child: Center(
            child: Text(
              step,
              style: TextStyle(
                color: sem.actionPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(icon, size: 16, color: sem.actionPrimary),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: sem.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
