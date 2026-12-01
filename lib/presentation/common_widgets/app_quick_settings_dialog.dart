import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/performance/adaptive_performance_service.dart';
import '../../services/theme_service.dart';
import '../../services/language_service.dart';
import '../../services/notification_preferences_service.dart';
import 'glass_container.dart';
import 'notification_preferences_sheet.dart';
import 'scale_on_tap.dart';

/// Modal ejecutivo para configurar Tema (Claro/Oscuro/Sistema) e Idioma (ES/QU).
class AppQuickSettingsDialog extends StatelessWidget {
  const AppQuickSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const AppQuickSettingsDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeProvider = Provider.of<ThemeProvider>(context);
    final langService = Provider.of<LanguageService>(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: sem.surfaceCard.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.elevated(isDark: isDark),
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AdaptiveBackdropFilter(
          sigmaX: 16,
          sigmaY: 16,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sem.borderHairline,
                        borderRadius: AppRadii.pillRadius,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          gradient: AppColors.policeHeroGradient,
                          borderRadius: AppRadii.tileRadius,
                          border: Border.all(
                            color: sem.goldAccent.withValues(alpha: 0.45),
                            width: AppBorders.hairline,
                          ),
                          boxShadow: AppShadows.sidebarActivePill(),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          color: sem.goldAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              langService.isQuechua ? 'Allichaykuna' : 'Ajustes Rápidos',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: sem.textPrimary,
                              ),
                            ),
                            Text(
                              langService.isQuechua
                                  ? 'Kawsay rikch\'ay simitapas akllay'
                                  : 'Apariencia visual e idioma',
                              style: TextStyle(
                                fontSize: 12,
                                color: sem.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: sem.textSecondary,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    langService.isQuechua ? 'Rikch\'ay (Tema)' : 'APARIENCIA VISUAL',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: sem.eyebrowGold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: _buildThemeOption(
                          context: context,
                          title: langService.isQuechua ? 'K’anchay' : 'Claro',
                          icon: Icons.light_mode_rounded,
                          isSelected: themeProvider.themeMode == ThemeMode.light,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            themeProvider.setThemeMode(ThemeMode.light);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _buildThemeOption(
                          context: context,
                          title: langService.isQuechua ? 'Tutayay' : 'Oscuro',
                          icon: Icons.dark_mode_rounded,
                          isSelected: themeProvider.themeMode == ThemeMode.dark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            themeProvider.setThemeMode(ThemeMode.dark);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _buildThemeOption(
                          context: context,
                          title: langService.isQuechua ? 'Kikillan' : 'Sistema',
                          icon: Icons.brightness_auto_rounded,
                          isSelected: themeProvider.themeMode == ThemeMode.system,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            themeProvider.setThemeMode(ThemeMode.system);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    langService.isQuechua ? 'Simi (Idioma)' : 'IDIOMA DE LA PLATAFORMA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: sem.eyebrowGold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: _buildLanguageOption(
                          context: context,
                          flag: '🇵🇪',
                          title: 'Español',
                          subtitle: 'Castellano (Perú)',
                          isSelected: !langService.isQuechua,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            langService.setLanguage(AppLanguage.es);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildLanguageOption(
                          context: context,
                          flag: '🌾',
                          title: 'Runasimi',
                          subtitle: 'Quechua Chanka / Cusco',
                          isSelected: langService.isQuechua,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            langService.setLanguage(AppLanguage.qu);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _buildNotificationPreferenceTile(context, sem, langService.isQuechua),
                  const SizedBox(height: 18),
                  _buildPerformanceSection(context, sem, langService.isQuechua),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationPreferenceTile(
    BuildContext context,
    AppSemanticTheme sem,
    bool isQuechua,
  ) {
    return ListenableBuilder(
      listenable: NotificationPreferencesService.instance,
      builder: (context, _) {
        final prefs = NotificationPreferencesService.instance;
        final enabled = prefs.notificationsEnabled && prefs.scope != AlertScope.muted;
        final summary = enabled
            ? prefs.scope.displayLabel(isQuechua: isQuechua)
            : (isQuechua ? 'Ch\'inyachisqa' : 'Pausadas en este dispositivo');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isQuechua ? 'WILLAKUYKUNA' : 'ALERTAS Y NOTIFICACIONES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: sem.eyebrowGold,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ScaleOnTap(
              onTap: () {
                Navigator.pop(context);
                NotificationPreferencesSheet.show(context);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(
                    color: enabled ? sem.goldAccent.withValues(alpha: 0.45) : sem.borderHairline,
                    width: AppBorders.hairline,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      enabled ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                      size: 20,
                      color: enabled ? sem.goldAccent : sem.textMuted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isQuechua ? 'Willakuy akllanakuna' : 'Configurar alertas push',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: sem.textPrimary,
                            ),
                          ),
                          Text(
                            summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: sem.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: sem.textMuted),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPerformanceSection(
    BuildContext context,
    AppSemanticTheme sem,
    bool isQuechua,
  ) {
    return ListenableBuilder(
      listenable: AdaptivePerformanceService.instance,
      builder: (context, _) {
        final perfService = AdaptivePerformanceService.instance;
        final cfg = perfService.config;
        final snap = perfService.snapshot;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isQuechua ? 'KALLPA PURICHIY' : 'RENDIMIENTO GRÁFICO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: sem.eyebrowGold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: sem.actionSoftBg,
                    borderRadius: AppRadii.badgeRadius,
                    border: Border.all(
                      color: sem.goldAccent.withValues(alpha: 0.45),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Text(
                    cfg.shortBadge,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: sem.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Equipo detectado: ${snap.hardwareSummaryLine}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: sem.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: _buildPerfChip(
                    context: context,
                    title: 'Auto',
                    icon: Icons.auto_awesome_rounded,
                    isSelected:
                        perfService.overrideMode == PerformanceOverrideMode.auto,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      perfService.setOverrideMode(PerformanceOverrideMode.auto);
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildPerfChip(
                    context: context,
                    title: 'Máxima',
                    icon: Icons.bolt_rounded,
                    isSelected: perfService.overrideMode ==
                        PerformanceOverrideMode.highQuality,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      perfService.setOverrideMode(
                        PerformanceOverrideMode.highQuality,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildPerfChip(
                    context: context,
                    title: 'Medio',
                    icon: Icons.speed_rounded,
                    isSelected: perfService.overrideMode ==
                        PerformanceOverrideMode.balanced,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      perfService.setOverrideMode(
                        PerformanceOverrideMode.balanced,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildPerfChip(
                    context: context,
                    title: 'Ligero',
                    icon: Icons.eco_rounded,
                    isSelected:
                        perfService.overrideMode == PerformanceOverrideMode.lite,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      perfService.setOverrideMode(PerformanceOverrideMode.lite);
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildPerfChip({
    required BuildContext context,
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark ? sem.bottomNavActivePill : sem.brandNavy;
    final selectedFg = sem.bottomNavActiveFg;

    return ScaleOnTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : sem.surfaceSubtle,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: isSelected
                ? sem.goldAccent.withValues(alpha: 0.7)
                : sem.borderHairline,
            width: isSelected ? 1.4 : AppBorders.hairline,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? selectedFg : sem.textSecondary,
            ),
            const SizedBox(height: 3),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? selectedFg : sem.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required BuildContext context,
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark ? sem.bottomNavActivePill : sem.brandNavy;
    final selectedFg = sem.bottomNavActiveFg;

    return ScaleOnTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        curve: AppDurations.easeStandard,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : sem.surfaceSubtle,
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: isSelected
                ? sem.goldAccent.withValues(alpha: 0.7)
                : sem.borderHairline,
            width: isSelected ? 1.4 : AppBorders.hairline,
          ),
          boxShadow: isSelected ? AppShadows.sidebarActivePill() : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected ? selectedFg : sem.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? selectedFg : sem.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption({
    required BuildContext context,
    required String flag,
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark ? sem.bottomNavActivePill : sem.brandNavy;
    final selectedFg = sem.bottomNavActiveFg;

    return ScaleOnTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        curve: AppDurations.easeStandard,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : sem.surfaceSubtle,
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: isSelected
                ? sem.goldAccent.withValues(alpha: 0.7)
                : sem.borderHairline,
            width: isSelected ? 1.4 : AppBorders.hairline,
          ),
          boxShadow: isSelected ? AppShadows.sidebarActivePill() : null,
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                      color: isSelected ? selectedFg : sem.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10,
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.78)
                          : sem.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                color: sem.goldAccent,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}

