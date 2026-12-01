import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_tokens.dart';
import '../../services/language_service.dart';
import 'scale_on_tap.dart';

class LanguageSelectorToggle extends StatelessWidget {
  const LanguageSelectorToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return Consumer<LanguageService>(
      builder: (context, langService, _) {
        final isQuechua = langService.isQuechua;
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Tooltip(
          message: isQuechua
              ? 'Kutiy Castellano simiman (Cambiar a Español)'
              : 'Cambiar a Runasimi (Quechua)',
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxs,
              vertical: AppSpacing.xs,
            ),
            child: ScaleOnTap(
              onTap: () {
                HapticFeedback.lightImpact();
                langService.toggleLanguage();
              },
              child: Container(
                height: 38,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: AppRadii.pillRadius,
                  color: sem.surfaceSubtle,
                  border: Border.all(
                    color: isDark
                        ? sem.goldAccent.withValues(alpha: 0.45)
                        : sem.borderHairline,
                    width: AppBorders.hairline,
                  ),
                  boxShadow: AppShadows.card(isDark: isDark),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPill(
                      sem: sem,
                      label: 'ES',
                      flag: '🇵🇪',
                      isSelected: !isQuechua,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 2),
                    _buildPill(
                      sem: sem,
                      label: 'QU',
                      flag: '🌾',
                      isSelected: isQuechua,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPill({
    required AppSemanticTheme sem,
    required String label,
    required String flag,
    required bool isSelected,
    required bool isDark,
  }) {
    final activeColor = sem.bottomNavActivePill;
    final activeFg = sem.bottomNavActiveFg;
    return AnimatedContainer(
      duration: AppDurations.normal,
      curve: AppDurations.easeStandard,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillRadius,
        color: isSelected ? activeColor : Colors.transparent,
        border: isSelected
            ? Border.all(
                color: sem.goldAccent.withValues(alpha: 0.45),
                width: AppBorders.hairline,
              )
            : null,
        boxShadow: isSelected ? AppShadows.sidebarActivePill() : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(flag, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isSelected ? activeFg : sem.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
