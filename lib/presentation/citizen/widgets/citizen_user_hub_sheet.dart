import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../common/localization/app_strings.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../services/account_deletion_service.dart';
import '../../../services/language_service.dart';
import '../../../services/notification_history_service.dart';
import '../../../services/notification_preferences_service.dart';
import '../../../services/theme_service.dart';
import '../../../services/ugc_safety_service.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../common_widgets/adaptive_command_scaffold.dart';
import '../../common_widgets/notification_preferences_sheet.dart';
import '../../common_widgets/sintrap_textured_card.dart';
import 'citizen_alert_history_sheet.dart';

/// Hub ejecutivo de usuario que agrupa Perfil, SOS 114, Tema/Idioma,
/// Instalación de App/APK, Actualizaciones OTA, Privacidad y Diagnóstico en un solo acceso,
/// evitando congestión horizontal en la barra superior.
class CitizenUserHubSheet extends StatelessWidget {
  final String userName;
  final String userLocation;
  final String userInitials;
  final bool isLoadingUserData;
  final bool isSpectator;
  final bool showInstallPwa;
  final bool isIOS;
  final bool showDownloadApk;
  final bool showCheckUpdates;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSos;
  final VoidCallback onOpenQuickSettings;
  final VoidCallback onInstallPwa;
  final VoidCallback onDownloadApk;
  final VoidCallback onCheckUpdates;
  final VoidCallback onOpenDiagnostics;
  final VoidCallback onLogoutOrLogin;

  const CitizenUserHubSheet({
    super.key,
    required this.userName,
    required this.userLocation,
    required this.userInitials,
    required this.isLoadingUserData,
    required this.isSpectator,
    required this.showInstallPwa,
    required this.isIOS,
    required this.showDownloadApk,
    this.showCheckUpdates = true,
    required this.onOpenProfile,
    required this.onOpenSos,
    required this.onOpenQuickSettings,
    required this.onInstallPwa,
    required this.onDownloadApk,
    required this.onCheckUpdates,
    required this.onOpenDiagnostics,
    required this.onLogoutOrLogin,
  });

  static Future<void> show(
    BuildContext context, {
    required String userName,
    required String userLocation,
    required String userInitials,
    required bool isLoadingUserData,
    required bool isSpectator,
    required bool showInstallPwa,
    required bool isIOS,
    required bool showDownloadApk,
    bool showCheckUpdates = true,
    required VoidCallback onOpenProfile,
    required VoidCallback onOpenSos,
    required VoidCallback onOpenQuickSettings,
    required VoidCallback onInstallPwa,
    required VoidCallback onDownloadApk,
    required VoidCallback onCheckUpdates,
    required VoidCallback onOpenDiagnostics,
    required VoidCallback onLogoutOrLogin,
  }) {
    HapticFeedback.selectionClick();
    final isDesktop = AdaptiveCommandScaffold.isDesktopViewport(context);

    Widget buildSheet(BuildContext sheetCtx) => CitizenUserHubSheet(
          userName: userName,
          userLocation: userLocation,
          userInitials: userInitials,
          isLoadingUserData: isLoadingUserData,
          isSpectator: isSpectator,
          showInstallPwa: showInstallPwa,
          isIOS: isIOS,
          showDownloadApk: showDownloadApk,
          showCheckUpdates: showCheckUpdates,
          onOpenProfile: () {
            Navigator.pop(sheetCtx);
            onOpenProfile();
          },
          onOpenSos: () {
            Navigator.pop(sheetCtx);
            onOpenSos();
          },
          onOpenQuickSettings: () {
            Navigator.pop(sheetCtx);
            onOpenQuickSettings();
          },
          onInstallPwa: () {
            Navigator.pop(sheetCtx);
            onInstallPwa();
          },
          onDownloadApk: () {
            Navigator.pop(sheetCtx);
            onDownloadApk();
          },
          onCheckUpdates: () {
            Navigator.pop(sheetCtx);
            onCheckUpdates();
          },
          onOpenDiagnostics: () {
            Navigator.pop(sheetCtx);
            onOpenDiagnostics();
          },
          onLogoutOrLogin: () {
            Navigator.pop(sheetCtx);
            onLogoutOrLogin();
          },
        );

    if (isDesktop) {
      return showDialog<void>(
        context: context,
        barrierColor: Colors.black38,
        builder: (dialogCtx) => Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 70, right: 24, left: 24),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: buildSheet(dialogCtx),
              ),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => buildSheet(modalCtx),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final langService = Provider.of<LanguageService>(context);
    final themeLabel = isDark
        ? (strings.isQuechua ? 'Tuta rikchay' : 'Modo Oscuro')
        : (strings.isQuechua ? 'Punchaw rikchay' : 'Modo Claro');
    final langLabel = langService.isQuechua ? 'Runasimi' : 'Español';

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: sem.surfaceCard,
          borderRadius: AppRadii.modalRadius,
          border: Border.all(
            color: AppColors.goldSoftBorder,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.hero(isDark: isDark),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs + 4,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: sem.borderHairline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              SintrapTexturedCard(
                tone: SintrapCardTone.navySolid,
                showCrownStripe: false,
                borderRadius: AppRadii.cardRadius,
                padding: const EdgeInsets.all(AppSpacing.sm + 2),
                onTap: onOpenProfile,
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.obsidianNavy,
                        border: Border.all(
                          color: AppColors.goldLight,
                          width: 1.6,
                        ),
                      ),
                      child: isLoadingUserData && userInitials.isEmpty
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.goldLight,
                                ),
                              ),
                            )
                          : (userInitials.isNotEmpty
                              ? Text(
                                  userInitials,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    color: AppColors.goldLight,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  color: AppColors.goldLight,
                                  size: 22,
                                )),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            userLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentColor.withValues(alpha: 0.18),
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: AppColors.goldLight.withValues(alpha: 0.65),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isSpectator ? 'Ingresar' : 'Mi Perfil',
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.goldLight,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _buildHubActionTile(
                context,
                icon: Icons.emergency_rounded,
                accentColor: sem.emergencyCrimson,
                highlightBg: sem.emergencyCrimson.withValues(alpha: 0.09),
                highlightBorder: sem.emergencyCrimson.withValues(alpha: 0.35),
                title: 'Central de Auxilio SOS 114',
                subtitle: 'Emergencias 24/7, Línea 105 y Comisarías',
                badgeText: 'SOS',
                onTap: onOpenSos,
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Container(
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: sem.borderHairline,
                    width: AppBorders.hairline,
                  ),
                ),
                child: Column(
                  children: [
                    _buildGroupedMenuRow(
                      context,
                      icon: Icons.tune_rounded,
                      iconColor: sem.brandNavy,
                      title: 'Tema e Idioma',
                      subtitle: '$themeLabel · $langLabel',
                      trailing: InkWell(
                        borderRadius: AppRadii.pillRadius,
                        onTap: () => themeProvider.toggleTheme(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: sem.surfaceCard,
                            borderRadius: AppRadii.pillRadius,
                            border: Border.all(
                              color: sem.borderHairline,
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                size: 14,
                                color: sem.goldAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isDark ? 'Claro' : 'Oscuro',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      onTap: onOpenQuickSettings,
                    ),
                    Divider(height: 1, color: sem.borderHairline),
                    ListenableBuilder(
                      listenable: NotificationPreferencesService.instance,
                      builder: (ctx, _) {
                        final notifPrefs = NotificationPreferencesService.instance;
                        final active = notifPrefs.notificationsEnabled &&
                            notifPrefs.scope != AlertScope.muted;
                        return _buildGroupedMenuRow(
                          context,
                          icon: active
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_off_outlined,
                          iconColor: active ? sem.goldAccent : sem.textMuted,
                          title: strings.isQuechua
                              ? 'Willakuykuna Kamachiy'
                              : 'Alertas y Notificaciones',
                          subtitle: active
                              ? notifPrefs.scope.displayLabel(isQuechua: strings.isQuechua)
                              : 'Pausadas en este dispositivo',
                          onTap: () {
                            Navigator.pop(context);
                            NotificationPreferencesSheet.show(context);
                          },
                        );
                      },
                    ),
                    Divider(height: 1, color: sem.borderHairline),
                    ValueListenableBuilder<List<NotificationHistoryItem>>(
                      valueListenable: NotificationHistoryService().historyNotifier,
                      builder: (ctx, items, _) {
                        final unreadAlerts = items
                            .where((i) => i.type != 'comment' && !i.isRead)
                            .length;
                        return _buildGroupedMenuRow(
                          context,
                          icon: Icons.history_rounded,
                          iconColor: unreadAlerts > 0
                              ? sem.emergencyCrimson
                              : sem.goldAccent,
                          title: strings.isQuechua
                              ? 'Qayna Willakuykuna'
                              : 'Historial de Alertas recientes',
                          subtitle: unreadAlerts > 0
                              ? '$unreadAlerts aviso(s) nuevo(s) · tocar para ver fichas'
                              : 'Revisa alertas recibidas y abre fichas directas',
                          badgeText: unreadAlerts > 0 ? '$unreadAlerts' : null,
                          onTap: () {
                            Navigator.pop(context);
                            CitizenAlertHistorySheet.show(context);
                          },
                        );
                      },
                    ),
                    if (showInstallPwa) ...[
                      Divider(height: 1, color: sem.borderHairline),
                      _buildGroupedMenuRow(
                        context,
                        icon: isIOS
                            ? Icons.ios_share_rounded
                            : Icons.install_mobile_rounded,
                        iconColor: sem.goldAccent,
                        title: isIOS
                            ? 'Instalar en iPhone / iPad'
                            : (strings.isQuechua
                                ? 'Aplicativota churay'
                                : 'Instalar App Web (PWA)'),
                        subtitle: 'Acceso directo sin perder espacio',
                        badgeText: isIOS ? 'iOS' : 'PWA',
                        onTap: onInstallPwa,
                      ),
                    ],
                    if (showDownloadApk) ...[
                      Divider(height: 1, color: sem.borderHairline),
                      _buildGroupedMenuRow(
                        context,
                        icon: Icons.android_rounded,
                        iconColor: sem.foundEmerald,
                        title: strings.isQuechua
                            ? 'APK nisqata uraykachiy'
                            : 'Descargar APK Android Directo',
                        subtitle: 'Paquete nativo con auto-actualización',
                        badgeText: 'APK',
                        onTap: onDownloadApk,
                      ),
                    ],
                    if (showCheckUpdates) ...[
                      Divider(height: 1, color: sem.borderHairline),
                      _buildGroupedMenuRow(
                        context,
                        icon: Icons.system_update_rounded,
                        iconColor: sem.actionPrimary,
                        title: strings.checkUpdatesAction,
                        subtitle: 'Verificar nueva versión directa',
                        onTap: onCheckUpdates,
                      ),
                    ],
                    Divider(height: 1, color: sem.borderHairline),
                    _buildGroupedMenuRow(
                      context,
                      icon: Icons.analytics_outlined,
                      iconColor: sem.textSecondary,
                      title: strings.systemHealthAction,
                      subtitle: 'Estado de red, caché y sincronización',
                      onTap: onOpenDiagnostics,
                    ),
                    if (UgcSafetyService.instance.blockedCount > 0) ...[
                      Divider(height: 1, color: sem.borderHairline),
                      _buildGroupedMenuRow(
                        context,
                        icon: Icons.lock_open_rounded,
                        iconColor: sem.goldAccent,
                        title: 'Usuarios bloqueados (${UgcSafetyService.instance.blockedCount})',
                        subtitle: 'Toca para restablecer usuarios ocultos',
                        onTap: () async {
                          await UgcSafetyService.instance.unblockAllUsers();
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Lista de usuarios bloqueados restablecida.')),
                            );
                          }
                        },
                      ),
                    ],
                    Divider(height: 1, color: sem.borderHairline),
                    _buildGroupedMenuRow(
                      context,
                      icon: Icons.privacy_tip_outlined,
                      iconColor: sem.actionPrimary,
                      title: 'Privacidad y Términos de Uso',
                      subtitle: 'Política de datos, normas y seguridad',
                      onTap: () => launchUrl(
                        Uri.parse('https://pnpalerta.web.app/privacidad.html'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    if (!isSpectator) ...[
                      Divider(height: 1, color: sem.borderHairline),
                      _buildGroupedMenuRow(
                        context,
                        icon: Icons.delete_outline_rounded,
                        iconColor: sem.emergencyCrimson,
                        title: 'Eliminar mi cuenta y datos',
                        subtitle: 'Borrado permanente de perfil y registros',
                        onTap: () => AccountDeletionService.confirmAndDeleteAccount(context),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              _buildHubActionTile(
                context,
                icon: isSpectator
                    ? Icons.login_rounded
                    : Icons.logout_rounded,
                accentColor:
                    isSpectator ? sem.brandNavy : sem.emergencyCrimson,
                highlightBg: sem.surfaceSubtle,
                highlightBorder: sem.borderHairline,
                title: isSpectator
                    ? 'Iniciar Sesión / Registrarme'
                    : strings.menuLogout,
                subtitle: isSpectator
                    ? 'Sincroniza alertas y familia segura'
                    : 'Salir de tu cuenta en este dispositivo',
                onTap: onLogoutOrLogin,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHubActionTile(
    BuildContext context, {
    required IconData icon,
    required Color accentColor,
    required Color highlightBg,
    required Color highlightBorder,
    required String title,
    required String subtitle,
    String? badgeText,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    return Material(
      color: highlightBg,
      borderRadius: AppRadii.cardRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: highlightBorder,
              width: AppBorders.hairline,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: AppRadii.tileRadius,
                ),
                child: Icon(icon, color: accentColor, size: 19),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: sem.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: sem.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeText != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: AppRadii.pillRadius,
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ] else
                Icon(
                  Icons.chevron_right_rounded,
                  color: sem.textMuted,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedMenuRow(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? badgeText,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.tileRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.sm - 1,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: AppRadii.tileRadius,
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sem.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sem.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (trailing != null)
              trailing
            else if (badgeText != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(
                    color: iconColor.withValues(alpha: 0.45),
                    width: AppBorders.hairline,
                  ),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                color: sem.textMuted,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}
