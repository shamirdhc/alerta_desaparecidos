import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_tokens.dart';
import '../../services/theme_service.dart';
import 'scale_on_tap.dart';

/// Widget de botón único para alternar entre Modo Claro y Oscuro.
/// Sigue la estética SINTRAP-PNP (Navy + Latón Dorado en claro / oscuro).
class ThemeSunMoonToggle extends StatelessWidget {
  final bool compact;

  const ThemeSunMoonToggle({
    super.key,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        final isDarkNow = Theme.of(context).brightness == Brightness.dark;
        final accent = isDarkNow ? sem.goldAccent : sem.brandNavy;

        return Tooltip(
          message: isDarkNow
              ? 'Cambiar a Modo Claro (Día)'
              : 'Cambiar a Modo Oscuro (Noche)',
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: ScaleOnTap(
              onTap: () => themeProvider.toggleTheme(context),
              child: AnimatedContainer(
                duration: AppDurations.medium,
                curve: AppDurations.easeStandard,
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isDarkNow
                        ? [sem.surfaceCard, sem.canvasBg]
                        : [sem.surfaceCard, sem.surfaceSubtle],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: isDarkNow
                        ? sem.goldAccent.withValues(alpha: 0.75)
                        : sem.borderHairline,
                    width: AppBorders.hairline + 0.3,
                  ),
                  boxShadow: AppShadows.card(isDark: isDarkNow),
                ),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: AppDurations.medium,
                    transitionBuilder: (Widget child, Animation<double> animation) {
                      return RotationTransition(
                        turns: animation,
                        child: ScaleTransition(
                          scale: animation,
                          child: child,
                        ),
                      );
                    },
                    child: isDarkNow
                        ? Icon(
                            Icons.light_mode_rounded,
                            key: const ValueKey('sun_icon'),
                            size: 20,
                            color: sem.goldAccent,
                          )
                        : Icon(
                            Icons.dark_mode_rounded,
                            key: const ValueKey('moon_icon'),
                            size: 20,
                            color: accent,
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
