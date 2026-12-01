import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/localization/app_strings.dart';
import '../../../../common/styles/app_colors.dart';
import '../../../../common/styles/app_theme.dart';
import '../../../../common/styles/app_tokens.dart';
import '../../../../services/spectator_mode_service.dart';

/// Banner accesible mostrado en lugar de la caja de comentarios cuando
/// el ciudadano navega en Modo Espectador sin sesión autenticada.
class CaseSpectatorBanner extends StatelessWidget {
  const CaseSpectatorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      container: true,
      label: strings.isQuechua
          ? 'Yanapaq qhawaypi kashanki. Qillqayta atinaykipaq yaykuy utaq 114-man qayay.'
          : 'Estás en Modo Espectador. Inicia sesión para aportar pistas o llama gratis a la Línea 114.',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: AppColors.policeHeroGradient,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: sem.goldAccent.withValues(alpha: 0.45),
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.hero(isDark: isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: sem.goldAccent.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: sem.goldAccent.withValues(alpha: 0.4),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Icon(
                    Icons.visibility_rounded,
                    color: sem.goldAccent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.isQuechua
                            ? '¿Kay runamanta pistayki kanchu?'
                            : '¿Tienes pistas o información de este caso?',
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.isQuechua
                            ? 'Qhawaq hinallapi kashanki. Yaykuy pistata qunaykipaq utaq 114-man qayay.'
                            : 'Estás en Modo Espectador. Inicia sesión para aportar pistas o llama gratis a la Línea 114.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => SpectatorModeService.promptLogin(context),
                    icon: const Icon(Icons.login_rounded, size: 16),
                    label: Text(
                      strings.isQuechua
                          ? 'Google-wan yaykuy'
                          : 'Acceder con Google',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: AppButtonStyles.goldButtonStyle.copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri.parse('tel:114');
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri);
                    }
                  },
                  icon: Icon(
                    Icons.phone_in_talk_rounded,
                    size: 16,
                    color: sem.foundEmerald,
                  ),
                  label: Text(
                    'Línea 114',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: sem.foundEmerald,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: sem.foundEmerald.withValues(alpha: 0.75),
                      width: AppBorders.hairline,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonRadius,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
